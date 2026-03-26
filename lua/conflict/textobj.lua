local M = {}

-- ─── buffer scanning ──────────────────────────────────────────────────────────

---Parse a conflict block whose `<<<<<<<` is at `start_line`.
---Returns {start, base, sep, stop} (1-indexed) or nil when the block is malformed.
---@param lines string[]   all buffer lines (1-indexed)
---@param start_line integer
---@return table|nil
local function parse_conflict(lines, start_line)
  local base_line, sep_line, stop_line
  for l = start_line + 1, #lines do
    local text = lines[l]
    if     text:match("^|||||||") and not sep_line  then base_line = l
    elseif text:match("^=======") and not stop_line then sep_line  = l
    elseif text:match("^>>>>>>>")                   then stop_line = l ; break
    elseif text:match("^<<<<<<<")                   then return nil  -- nested / malformed
    end
  end
  if not sep_line or not stop_line then return nil end
  return { start = start_line, base = base_line, sep = sep_line, stop = stop_line }
end

---Return the conflict that contains `cursor_line`, or nil.
---@param cursor_line integer
---@return table|nil
local function get_conflict_at(cursor_line)
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)

  -- Walk backward from cursor to find the nearest <<<<<<<.
  local start_line
  for l = cursor_line, 1, -1 do
    if lines[l]:match("^<<<<<<<") then
      start_line = l
      break
    end
  end
  if not start_line then return nil end

  local c = parse_conflict(lines, start_line)
  -- Cursor must actually be inside [start, stop]; reject if it has gone past.
  if not c or cursor_line > c.stop then return nil end
  return c
end

---Return the first complete conflict whose `<<<<<<<` is strictly after `after_line`.
---@param after_line integer
---@return table|nil
local function get_conflict_after(after_line)
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  for l = after_line + 1, #lines do
    if lines[l]:match("^<<<<<<<") then
      local c = parse_conflict(lines, l)
      if c then return c end
    end
  end
  return nil
end

-- ─── section helpers ──────────────────────────────────────────────────────────

---Which of the three sections is `cursor_line` in?
---Returns "ours", "base", or "theirs".
---@param conflict table
---@param cursor_line integer
---@return string
local function section_at(conflict, cursor_line)
  -- "ours" is everything from <<<<<<< up to (but not including) ||||||| or =======
  local ours_end = (conflict.base or conflict.sep) - 1
  if cursor_line <= ours_end then return "ours" end
  if conflict.base and cursor_line < conflict.sep then return "base" end
  return "theirs"
end

---Line range for `a=`: includes the leading marker line; "theirs" also includes `>>>>>>>`.
---@param conflict table
---@param section string
---@return integer, integer  start_line, end_line (both inclusive)
local function a_range(conflict, section)
  if section == "ours" then return conflict.start, (conflict.base or conflict.sep) - 1 end
  if section == "base" then return conflict.base,  conflict.sep - 1 end
  return conflict.sep, conflict.stop  -- theirs
end

---Line range for `i=`: content only, no markers. Returns nil, nil when the section is empty.
---@param conflict table
---@param section string
---@return integer|nil, integer|nil
local function i_range(conflict, section)
  local s, e
  if section == "ours" then
    s, e = conflict.start + 1, (conflict.base or conflict.sep) - 1
  elseif section == "base" then
    s, e = conflict.base + 1, conflict.sep - 1
  else
    s, e = conflict.sep  + 1, conflict.stop - 1
  end
  if s > e then return nil, nil end
  return s, e
end

---Return the {conflict, section} pair immediately following the given one.
---Crosses conflict boundaries when moving past "theirs".
---@param conflict table
---@param section string
---@return table|nil, string|nil
local function next_section(conflict, section)
  if section == "ours" then
    return conflict, conflict.base and "base" or "theirs"
  elseif section == "base" then
    return conflict, "theirs"
  else
    local nc = get_conflict_after(conflict.stop)
    return nc, nc and "ours" or nil
  end
end

-- ─── visual selection ─────────────────────────────────────────────────────────

---Select lines [s, e] in Visual-Line mode.
---Works correctly from both operator-pending (`o`) and visual (`x`) mappings.
---@param s integer
---@param e integer
local function select_linewise(s, e)
  -- In x-mode we are already in visual mode; exit it first so that entering
  -- `V` below always sets a fresh anchor at `s`.
  local mode = vim.api.nvim_get_mode().mode
  if mode == "v" or mode == "V" or mode == "\22" then
    local esc = vim.api.nvim_replace_termcodes("<Esc>", true, false, true)
    vim.api.nvim_feedkeys(esc, "nx", false)
  end
  vim.api.nvim_win_set_cursor(0, { s, 0 })
  vim.cmd("normal! V")
  vim.api.nvim_win_set_cursor(0, { e, 0 })
end

-- ─── public text-object functions ────────────────────────────────────────────

---`ax` – select [count] full conflicts, including all four marker lines.
---@param count integer
function M.ax(count)
  local cursor = vim.api.nvim_win_get_cursor(0)[1]
  local c = get_conflict_at(cursor) or get_conflict_after(cursor - 1)
  if not c then return end

  local s = c.start
  local e = c.stop
  for _ = 2, count do
    local nc = get_conflict_after(e)
    if not nc then break end
    e = nc.stop
  end

  select_linewise(s, e)
end

---`ix` – select [count] inner conflicts: everything between `<<<<<<<` and `>>>>>>>`,
---excluding those two outer markers but including `|||||||` and `=======`.
---@param count integer
function M.ix(count)
  local cursor = vim.api.nvim_win_get_cursor(0)[1]
  local c = get_conflict_at(cursor) or get_conflict_after(cursor - 1)
  if not c then return end

  local s = c.start + 1
  local e = c.stop  - 1
  if s > e then return end  -- degenerate empty conflict

  for _ = 2, count do
    local nc = get_conflict_after(c.stop)
    if not nc then break end
    e = nc.stop - 1
    c = nc
  end

  select_linewise(s, e)
end

---`a=` – select [count] conflict sections with their leading marker.
---For "theirs" sections the trailing `>>>>>>>` marker is also included.
---@param count integer
function M.a_section(count)
  local cursor = vim.api.nvim_win_get_cursor(0)[1]
  local c = get_conflict_at(cursor)
  if not c then return end

  local sec   = section_at(c, cursor)
  local s, e  = a_range(c, sec)

  for _ = 2, count do
    c, sec = next_section(c, sec)
    if not c then break end
    local _, ne = a_range(c, sec)
    e = ne
  end

  select_linewise(s, e)
end

---`i=` – select [count] inner conflict sections, without any marker lines.
---@param count integer
function M.i_section(count)
  local cursor = vim.api.nvim_win_get_cursor(0)[1]
  local c = get_conflict_at(cursor)
  if not c then return end

  local sec  = section_at(c, cursor)
  local s, e = i_range(c, sec)
  if not s then return end  -- cursor on a marker bounding an empty section

  for _ = 2, count do
    c, sec = next_section(c, sec)
    if not c then break end
    local _, ne = i_range(c, sec)
    if ne then e = ne end
  end

  select_linewise(s, e)
end

return M
