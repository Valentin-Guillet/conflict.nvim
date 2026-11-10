local M = {}

M.defaults = {
  -- When true, display "Conflict N of M" after each navigation.
  -- nil means: derive from 'shortmess' at setup() time (true when 'S' is absent).
  navigation_message = nil,
  mappings = {
    next_start  = "]x",
    prev_start  = "[x",
    next_end    = "]X",
    prev_end    = "[X",
    next_marker = "]=",
    prev_marker = "[=",
    qf          = "<leader>gcq",  -- populate quickfix with all repo conflicts
  },
  textobjects = {
    a_conflict = "ax",  -- full conflict block including all markers
    i_conflict = "ix",  -- inner conflict: everything between <<<<<<< and >>>>>>> (exclusive)
    a_section  = "a=",  -- one section with its leading marker (and trailing for theirs)
    i_section  = "i=",  -- one section without any markers
  },
  -- Resolve mappings: each value may be a string or a list of strings.
  resolve = {
    ours   = { "<leader>gco", "<leader>gc<" },
    base   = { "<leader>gcb", "<leader>gc|" },
    theirs = { "<leader>gct", "<leader>gc>" },
    both   = { "<leader>gca", "<leader>gc+" },
    cursor = { "<leader>gc.", "<leader>gcc" },
    ours_all   = "<leader>gcO",  -- whole file: keep ours for every conflict
    base_all   = "<leader>gcB",  -- whole file: keep base for every conflict
    theirs_all = "<leader>gcT",  -- whole file: keep theirs for every conflict
  },
  -- Two-way diff mappings (open a new diff tab for conflict resolution).
  diff = {
    ours_left_single   = "<leader>gcs",  -- single conflict: left = ours,   right = theirs
    ours_left_whole    = "<leader>gcS",  -- whole file:      left = ours,   right = theirs
    theirs_left_single = "<leader>gcr",  -- single conflict: left = theirs, right = ours
    theirs_left_whole  = "<leader>gcR",  -- whole file:      left = theirs, right = ours
    toggle_base        = "<leader>b",    -- (inside diff tab) toggle base reference split
    close_if_last      = true,           -- quit Neovim when the diff tab is the last remaining tab
  },
}

---Merge user config over the defaults.
---`navigation_message` is resolved from 'shortmess' when not explicitly set.
---@param user_config table?
---@return table
function M.resolve(user_config)
  user_config = user_config or {}
  local resolved = vim.tbl_deep_extend("force", M.defaults, user_config)
  if resolved.navigation_message == nil then
    -- Show messages by default unless the user has opted out via 'S' in shortmess.
    resolved.navigation_message = not vim.o.shortmess:find("S", 1, true)
  end
  return resolved
end

return M
