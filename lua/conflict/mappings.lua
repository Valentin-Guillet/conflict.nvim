local nav     = require("conflict.nav")
local textobj = require("conflict.textobj")
local resolve = require("conflict.resolve")
local diff_mod = require("conflict.diff")

local M = {}

-- ─── dot-repeat support ───────────────────────────────────────────────────────
-- `_resolve_repeat` holds the last resolve action so that the operatorfunc
-- handler below can replay it when the user presses `.`.
local _resolve_repeat = nil

-- Registered as a global so it can be referenced via `v:lua` in operatorfunc.
_G._conflict_nvim_resolve_repeat = function(_motion_type)
  if _resolve_repeat then _resolve_repeat() end
end

---Wrap `fn` so that invoking it sets up `g@l`-based dot-repeat.
local function repeatable(fn)
  return function()
    _resolve_repeat = fn
    vim.o.operatorfunc = "v:lua._conflict_nvim_resolve_repeat"
    vim.api.nvim_feedkeys("g@l", "n", false)
  end
end

-- ─── navigation (Normal mode) ─────────────────────────────────────────────────

---Return the 1-based index of the conflict the cursor is currently at or inside,
---and the total number of conflicts in the buffer.
---"Current" is determined by the nearest `<<<<<<<` at or above the cursor.
---@return integer current, integer total
local function conflict_position()
  local lines       = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local cursor_line = vim.api.nvim_win_get_cursor(0)[1]
  local total, current = 0, 0
  for l, text in ipairs(lines) do
    if text:match("^<<<<<<<") then
      total = total + 1
      if l <= cursor_line then current = total end
    end
  end
  return current, total
end

local function set_nav(bufnr, maps, show_msg)
  local opts = { buffer = bufnr, silent = true }
  local function nmap(lhs, fn, desc, msg)
    vim.keymap.set("n", lhs, function()
      fn(vim.v.count1)
      if msg and show_msg then
        local cur, tot = conflict_position()
        if tot > 0 then
          vim.api.nvim_echo(
            { { ("Conflict %d of %d"):format(cur, tot), "None" } },
            false, {}
          )
        end
      end
    end, vim.tbl_extend("force", opts, { desc = desc }))
  end
  nmap(maps.next_start,  nav.next_start,  "Next conflict start",   true)
  nmap(maps.prev_start,  nav.prev_start,  "Previous conflict start", true)
  nmap(maps.next_end,    nav.next_end,    "Next conflict end",     true)
  nmap(maps.prev_end,    nav.prev_end,    "Previous conflict end", true)
  nmap(maps.next_marker, nav.next_marker, "Next conflict marker",  false)
  nmap(maps.prev_marker, nav.prev_marker, "Previous conflict marker", false)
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

-- ─── resolve (Normal mode) ───────────────────────────────────────────────────

---Normalise a resolve lhs value to a list (string → {string}, table → table).
local function lhs_list(v)
  return type(v) == "table" and v or { v }
end

local function set_resolve(bufnr, res)
  local opts = { buffer = bufnr, silent = true }
  local function rmap(lhs_or_list, fn, desc)
    for _, lhs in ipairs(lhs_list(lhs_or_list)) do
      vim.keymap.set("n", lhs, fn, vim.tbl_extend("force", opts, { desc = desc }))
    end
  end
  rmap(res.ours,   repeatable(function() resolve.choose("ours")   end), "Resolve: keep ours")
  rmap(res.base,   repeatable(function() resolve.choose("base")   end), "Resolve: keep base")
  rmap(res.theirs, repeatable(function() resolve.choose("theirs") end), "Resolve: keep theirs")
  rmap(res.both,   repeatable(function() resolve.choose("both")   end), "Resolve: keep both")
  rmap(res.ours_all,   function() resolve.choose_all("ours")   end, "Resolve all: keep ours")
  rmap(res.base_all,   function() resolve.choose_all("base")   end, "Resolve all: keep base")
  rmap(res.theirs_all, function() resolve.choose_all("theirs") end, "Resolve all: keep theirs")
  rmap(res.cursor, repeatable(function() resolve.choose_cursor()  end), "Resolve: keep section under cursor")
end

local function del_resolve(bufnr, res)
  for _, v in ipairs({ res.ours, res.base, res.theirs, res.both, res.cursor, res.ours_all, res.base_all, res.theirs_all }) do
    for _, lhs in ipairs(lhs_list(v)) do
      pcall(vim.keymap.del, "n", lhs, { buffer = bufnr })
    end
  end
end

-- ─── two-way diff (Normal mode) ──────────────────────────────────────────────

local function set_diff_maps(bufnr, d)
  local opts = { buffer = bufnr, silent = true }
  local function dmap(lhs, mode, left, desc)
    if not lhs then return end
    vim.keymap.set("n", lhs, function()
      diff_mod.open(mode, left, d.toggle_base, d.close_if_last)
    end, vim.tbl_extend("force", opts, { desc = desc }))
  end
  dmap(d.ours_left_single,   "single", "ours",   "Diff: solve conflict (ours | theirs)")
  dmap(d.ours_left_whole,    "whole",  "ours",   "Diff: solve file (ours | theirs)")
  dmap(d.theirs_left_single, "single", "theirs", "Diff: solve conflict (theirs | ours)")
  dmap(d.theirs_left_whole,  "whole",  "theirs", "Diff: solve file (theirs | ours)")
end

local function del_diff_maps(bufnr, d)
  for _, lhs in ipairs({
    d.ours_left_single, d.ours_left_whole,
    d.theirs_left_single, d.theirs_left_whole,
  }) do
    if lhs then pcall(vim.keymap.del, "n", lhs, { buffer = bufnr }) end
  end
end

-- ─── which-key integration ───────────────────────────────────────────────────

---Register `<leader>gc` as a "conflict" group in which-key v3+ (if installed).
local function setup_whichkey()
  local ok, wk = pcall(require, "which-key")
  if not ok then return end
  wk.add({ { "<leader>gc", group = "conflict" } })
end

-- ─── public API ───────────────────────────────────────────────────────────────

function M.setup_whichkey()
  setup_whichkey()
end

---Install all buffer-local conflict keymaps (navigation + text objects).
---@param bufnr integer
---@param cfg table  resolved config from conflict.config
function M.set(bufnr, cfg)
  set_nav(bufnr, cfg.mappings, cfg.navigation_message)
  set_textobjs(bufnr, cfg.textobjects)
  set_resolve(bufnr, cfg.resolve)
  set_diff_maps(bufnr, cfg.diff)
end

---Remove all buffer-local conflict keymaps.
---@param bufnr integer
---@param cfg table  resolved config from conflict.config
function M.del(bufnr, cfg)
  del_nav(bufnr, cfg.mappings)
  del_textobjs(bufnr, cfg.textobjects)
  del_resolve(bufnr, cfg.resolve)
  del_diff_maps(bufnr, cfg.diff)
end

return M
