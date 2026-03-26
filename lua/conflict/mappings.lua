local nav     = require("conflict.nav")
local textobj = require("conflict.textobj")

local M = {}

-- ─── navigation (Normal mode) ─────────────────────────────────────────────────

local function set_nav(bufnr, maps)
  local opts = { buffer = bufnr, silent = true }
  local function nmap(lhs, fn, desc)
    vim.keymap.set("n", lhs, function() fn(vim.v.count1) end,
      vim.tbl_extend("force", opts, { desc = desc }))
  end
  nmap(maps.next_start,  nav.next_start,  "Next conflict start")
  nmap(maps.prev_start,  nav.prev_start,  "Previous conflict start")
  nmap(maps.next_end,    nav.next_end,    "Next conflict end")
  nmap(maps.prev_end,    nav.prev_end,    "Previous conflict end")
  nmap(maps.next_marker, nav.next_marker, "Next conflict marker")
  nmap(maps.prev_marker, nav.prev_marker, "Previous conflict marker")
  -- Set b:match_words so matchit / vim-matchup cycle through conflict markers.
  vim.api.nvim_buf_set_var(bufnr, "match_words", "^<<<<<<<:^|||||||:^=======:^>>>>>>>")
end

local function del_nav(bufnr, maps)
  for _, lhs in ipairs({
    maps.next_start, maps.prev_start,
    maps.next_end,   maps.prev_end,
    maps.next_marker, maps.prev_marker,
  }) do
    pcall(vim.keymap.del, "n", lhs, { buffer = bufnr })
  end
  pcall(vim.api.nvim_buf_del_var, bufnr, "match_words")
end

-- ─── text objects (operator-pending + visual) ────────────────────────────────

local function set_textobjs(bufnr, to)
  local opts = { buffer = bufnr, silent = true }
  local function omap(lhs, fn, desc)
    vim.keymap.set({ "o", "x" }, lhs, function() fn(vim.v.count1) end,
      vim.tbl_extend("force", opts, { desc = desc }))
  end
  omap(to.a_conflict, textobj.ax,        "A conflict")
  omap(to.i_conflict, textobj.ix,        "Inner conflict")
  omap(to.a_section,  textobj.a_section, "A conflict section")
  omap(to.i_section,  textobj.i_section, "Inner conflict section")
end

local function del_textobjs(bufnr, to)
  for _, lhs in ipairs({ to.a_conflict, to.i_conflict, to.a_section, to.i_section }) do
    pcall(vim.keymap.del, { "o", "x" }, lhs, { buffer = bufnr })
  end
end

-- ─── public API ───────────────────────────────────────────────────────────────

---Install all buffer-local conflict keymaps (navigation + text objects).
---@param bufnr integer
---@param cfg table  resolved config from conflict.config
function M.set(bufnr, cfg)
  set_nav(bufnr, cfg.mappings)
  set_textobjs(bufnr, cfg.textobjects)
end

---Remove all buffer-local conflict keymaps.
---@param bufnr integer
---@param cfg table  resolved config from conflict.config
function M.del(bufnr, cfg)
  del_nav(bufnr, cfg.mappings)
  del_textobjs(bufnr, cfg.textobjects)
end

return M
