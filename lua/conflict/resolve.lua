local util = require("conflict.util")

local M = {}

-- ─── content extraction ───────────────────────────────────────────────────────

---Return the buffer lines that should replace the conflict block for the given choice.
---Returns nil when the choice is "base" but no base section exists.
---@param conflict table
---@param lines string[]  all buffer lines (1-indexed)
---@param choice string   "ours" | "base" | "theirs" | "both"
---@return string[]|nil
local function resolve_lines(conflict, lines, choice)
  local function slice(s, e)
    if s > e then return {} end
    return vim.list_slice(lines, s, e)
  end

  if choice == "ours" then
    return slice(conflict.start + 1, (conflict.base or conflict.sep) - 1)

  elseif choice == "base" then
    if not conflict.base then return nil end
    return slice(conflict.base + 1, conflict.sep - 1)

  elseif choice == "theirs" then
    return slice(conflict.sep + 1, conflict.stop - 1)

  elseif choice == "both" then
    local result = slice(conflict.start + 1, (conflict.base or conflict.sep) - 1)
    vim.list_extend(result, slice(conflict.sep + 1, conflict.stop - 1))
    return result
  end
end

-- ─── application ─────────────────────────────────────────────────────────────

---Replace the conflict block with `content` and move the cursor to the first
---line of the replacement (or to where the block was if content is empty).
---@param bufnr integer
---@param conflict table
---@param content string[]
local function apply(bufnr, conflict, content)
  -- nvim_buf_set_lines: 0-indexed start (inclusive), 0-indexed end (exclusive).
  -- conflict.start and .stop are 1-indexed → start-1 and stop map correctly.
  vim.api.nvim_buf_set_lines(bufnr, conflict.start - 1, conflict.stop, false, content)
  local new_line = math.min(conflict.start, vim.api.nvim_buf_line_count(bufnr))
  vim.api.nvim_win_set_cursor(0, { new_line, 0 })
end

-- ─── public API ──────────────────────────────────────────────────────────────

---Resolve the conflict containing the cursor by keeping only the chosen section.
---Removes all conflict markers.
---@param choice string  "ours" | "base" | "theirs" | "both"
function M.choose(choice)
  local cursor = vim.api.nvim_win_get_cursor(0)[1]
  local conflict = util.get_conflict_at(cursor)
  if not conflict then return end

  local bufnr = vim.api.nvim_get_current_buf()
  local lines  = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  local content = resolve_lines(conflict, lines, choice)

  if content == nil then
    vim.notify("No base section in this conflict", vim.log.levels.WARN)
    return
  end

  apply(bufnr, conflict, content)
end

---Resolve every conflict in the buffer with the given choice.
---Conflicts lacking a base section are left untouched when choice is "base".
---@param choice string  "ours" | "base" | "theirs" | "both"
function M.choose_all(choice)
  local bufnr = vim.api.nvim_get_current_buf()
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  local conflicts = {}
  local l = 1
  while l <= #lines do
    local c = lines[l]:match("^<<<<<<<") and util.parse_conflict(lines, l)
    if c then
      table.insert(conflicts, c)
      l = c.stop + 1
    else
      l = l + 1
    end
  end
  if #conflicts == 0 then return end

  local first, skipped = nil, 0
  -- Bottom-up so earlier line numbers stay valid while editing.
  for i = #conflicts, 1, -1 do
    local c = conflicts[i]
    local content = resolve_lines(c, lines, choice)
    if content then
      vim.api.nvim_buf_set_lines(bufnr, c.start - 1, c.stop, false, content)
      first = c.start
    else
      skipped = skipped + 1
    end
  end

  if first then
    vim.api.nvim_win_set_cursor(0, { math.min(first, vim.api.nvim_buf_line_count(bufnr)), 0 })
  end
  if skipped > 0 then
    vim.notify(("No base section in %d conflict(s): left unresolved"):format(skipped), vim.log.levels.WARN)
  end
end

---Resolve the conflict containing the cursor by keeping the section the cursor
---is currently in.  Uses the same section logic as the `i=` text object.
function M.choose_cursor()
  local cursor = vim.api.nvim_win_get_cursor(0)[1]
  local conflict = util.get_conflict_at(cursor)
  if not conflict then return end
  M.choose(util.section_at(conflict, cursor))
end

return M
