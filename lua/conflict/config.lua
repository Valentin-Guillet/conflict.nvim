local M = {}

M.defaults = {
  mappings = {
    next_start  = "]x",
    prev_start  = "[x",
    next_end    = "]X",
    prev_end    = "[X",
    next_marker = "]=",
    prev_marker = "[=",
  },
}

---Merge user config over the defaults.
---@param user_config table?
---@return table
function M.resolve(user_config)
  return vim.tbl_deep_extend("force", M.defaults, user_config or {})
end

return M
