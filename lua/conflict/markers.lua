local M = {}

-- Standard git conflict marker patterns (7-character sequences).
-- BASE is produced by diff3-style conflicts (`merge.conflictstyle=diff3`).
M.START = "^<<<<<<<"
M.BASE  = "^|||||||"
M.SEP   = "^======="
M.STOP  = "^>>>>>>>"

-- Combined pattern using \v (very magic) for readability.
-- \| in very-magic mode is a literal pipe; | is alternation.
M.ANY = [[\v^%(\<{7}|\|{7}|\={7}|\>{7})]]

---Returns true when *bufnr* contains at least one conflict start marker.
---@param bufnr integer
---@return boolean
function M.buf_has_conflicts(bufnr)
  return vim.api.nvim_buf_call(bufnr, function()
    return vim.fn.search(M.START, "nw") ~= 0
  end)
end

return M
