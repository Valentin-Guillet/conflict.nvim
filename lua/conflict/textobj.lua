local util = require("conflict.util")

local M = {}

-- ─── section helpers ──────────────────────────────────────────────────────────---Line range for `a=`: includes the leading marker line; "theirs" also includes `>>>>>>>`.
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
    local nc = util.get_conflict_after(conflict.stop)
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
  local c = util.get_conflict_at(cursor) or util.get_conflict_after(cursor - 1)
  if not c then return end

  local s = c.start
  local e = c.stop
  for _ = 2, count do
    local nc = util.get_conflict_after(e)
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
  local c = util.get_conflict_at(cursor) or util.get_conflict_after(cursor - 1)
  if not c then return end

  local s = c.start + 1
  local e = c.stop  - 1
  if s > e then return end  -- degenerate empty conflict

  for _ = 2, count do
    local nc = util.get_conflict_after(c.stop)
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
  local c = util.get_conflict_at(cursor)
  if not c then return end

  local sec   = util.section_at(c, cursor)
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
  local c = util.get_conflict_at(cursor)
  if not c then return end

  local sec  = util.section_at(c, cursor)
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
