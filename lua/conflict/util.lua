---Shared buffer-scanning utilities used by textobj and resolve modules.
local M = {}

-- ─── conflict block parsing ───────────────────────────────────────────────────

---Parse a conflict block whose `<<<<<<<` is at `start_line`.
---Returns {start, base, sep, stop} (1-indexed line numbers) or nil when
---the block is malformed or incomplete.
---@param lines string[]  all buffer lines, 1-indexed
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

-- Also exposed publicly so callers with a pre-fetched lines table can use it
-- directly without going through the nvim API.
M.parse_conflict = parse_conflict
---Return the conflict that contains `cursor_line`, or nil.
---@param cursor_line integer
---@return table|nil
function M.get_conflict_at(cursor_line)
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local start_line
  for l = cursor_line, 1, -1 do
    if lines[l]:match("^<<<<<<<") then
      start_line = l
      break
    end
  end
  if not start_line then return nil end
  local c = parse_conflict(lines, start_line)
  if not c or cursor_line > c.stop then return nil end
  return c
end

---Return the first complete conflict whose `<<<<<<<` is strictly after `after_line`.
---@param after_line integer
---@return table|nil
function M.get_conflict_after(after_line)
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  for l = after_line + 1, #lines do
    if lines[l]:match("^<<<<<<<") then
      local c = parse_conflict(lines, l)
      if c then return c end
    end
  end
  return nil
end

-- ─── section classification ───────────────────────────────────────────────────

---Which of the three sections is `cursor_line` in?
---Returns "ours", "base", or "theirs".
---
---Marker lines are assigned to the section they open (or close for `>>>>>>>`):
---  `<<<<<<<` → "ours",  `|||||||` → "base",  `=======`/`>>>>>>>` → "theirs"
---@param conflict table
---@param cursor_line integer
---@return string
function M.section_at(conflict, cursor_line)
  local ours_end = (conflict.base or conflict.sep) - 1
  if cursor_line <= ours_end then return "ours" end
  if conflict.base and cursor_line < conflict.sep then return "base" end
  return "theirs"
end

return M
