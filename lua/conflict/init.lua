local config   = require("conflict.config")
local markers  = require("conflict.markers")
local mappings = require("conflict.mappings")

local M = {}

---Set up conflict.nvim.
---
---@param user_config table? Optional config table. Omitted keys fall back to
---                          the defaults shown below.
---
--- Default config:
--- ```lua
--- {
---   -- Show "Conflict N of M" in the cmdline after each navigation.
---   -- Defaults to true when 'S' is absent from 'shortmess'.
---   navigation_message = not vim.o.shortmess:find("S", 1, true),
---   mappings = {
---     next_start  = "]x",   -- [count] next conflict start  (<<<<<<< HEAD)
---     prev_start  = "[x",   -- [count] previous conflict start
---     next_end    = "]X",   -- [count] next conflict end    (>>>>>>> branch)
---     prev_end    = "[X",   -- [count] previous conflict end
---     next_marker = "]=",   -- [count] next conflict marker  (any of the four)
---     prev_marker = "[=",   -- [count] previous conflict marker
---     qf          = "<leader>gcq", -- populate quickfix with all repo conflicts
---   },
---   textobjects = {
---     a_conflict = "ax",    -- [count] full conflict blocks (markers included)
---     i_conflict = "ix",    -- [count] inner conflict blocks (between <<<<<<< and >>>>>>>, exclusive)
---     a_section  = "a=",    -- [count] sections with leading marker (+ trailing for theirs)
---     i_section  = "i=",    -- [count] inner sections without markers
---   },
---   resolve = {
---     ours   = { "<leader>gco", "<leader>gc<" },
---     base   = { "<leader>gcb", "<leader>gc|" },
---     theirs = { "<leader>gct", "<leader>gc>" },
---     both   = { "<leader>gca", "<leader>gc+" },
---     cursor = { "<leader>gc.", "<leader>gcc" },
---     ours_all   = "<leader>gcO",  -- whole file
---     base_all   = "<leader>gcB",
---     theirs_all = "<leader>gcT",
---   },
---   diff = {
---     ours_left_single   = "<leader>gcs",  -- single conflict: left = ours,   right = theirs
---     ours_left_whole    = "<leader>gcS",  -- whole file:      left = ours,   right = theirs
---     theirs_left_single = "<leader>gcr",  -- single conflict: left = theirs, right = ours
---     theirs_left_whole  = "<leader>gcR",  -- whole file:      left = theirs, right = ours
---     toggle_base        = "<leader>b",    -- (inside diff tab) toggle base reference split
---     close_if_last      = true,           -- quit Neovim when the diff tab is the last remaining tab
---   },
--- }
--- ```
function M.setup(user_config)
  local cfg = config.resolve(user_config)

  -- Global mapping: populate quickfix with all conflicts in the repository.
  if cfg.mappings.qf then
    vim.keymap.set("n", cfg.mappings.qf, function()
      require("conflict.qf").populate()
    end, { desc = "Conflicts: populate quickfix list" })
  end

  -- Register <leader>gc as a which-key group globally (covers gcq and the
  -- buffer-local gc* resolve mappings).
  mappings.setup_whichkey()

  vim.api.nvim_create_augroup("conflict_nvim", { clear = true })

  vim.api.nvim_create_autocmd({ "BufRead", "BufWritePost" }, {
    group = "conflict_nvim",
    callback = function(args)
      local bufnr = args.buf
      if markers.buf_has_conflicts(bufnr) then
        mappings.set(bufnr, cfg)
      else
        mappings.del(bufnr, cfg)
      end
    end,
  })
end

return M
