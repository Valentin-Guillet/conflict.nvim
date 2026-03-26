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
  textobjects = {
    a_conflict = "ax",  -- full conflict block including all markers
    i_conflict = "ix",  -- inner conflict: everything between <<<<<<< and >>>>>>> (exclusive)
    a_section  = "a=",  -- one section with its leading marker (and trailing for theirs)
    i_section  = "i=",  -- one section without any markers
  },
}

---Merge user config over the defaults.
---@param user_config table?
---@return table
function M.resolve(user_config)
  return vim.tbl_deep_extend("force", M.defaults, user_config or {})
end

return M
