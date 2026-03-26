local nav = require("conflict.nav")

local M = {}

---Set buffer-local conflict navigation keymaps.
---@param bufnr integer
---@param maps table  keymaps section from the resolved config
function M.set(bufnr, maps)
  local opts = { buffer = bufnr, silent = true }

  local function map(lhs, fn, desc)
    vim.keymap.set("n", lhs, function()
      fn(vim.v.count1)
    end, vim.tbl_extend("force", opts, { desc = desc }))
  end

  map(maps.next_start,  nav.next_start,  "Next conflict start")
  map(maps.prev_start,  nav.prev_start,  "Previous conflict start")
  map(maps.next_end,    nav.next_end,    "Next conflict end")
  map(maps.prev_end,    nav.prev_end,    "Previous conflict end")
  map(maps.next_marker, nav.next_marker, "Next conflict marker")
  map(maps.prev_marker, nav.prev_marker, "Previous conflict marker")
end

---Remove buffer-local conflict navigation keymaps.
---@param bufnr integer
---@param maps table  keymaps section from the resolved config
function M.del(bufnr, maps)
  for _, lhs in ipairs({
    maps.next_start, maps.prev_start,
    maps.next_end,   maps.prev_end,
    maps.next_marker, maps.prev_marker,
  }) do
    pcall(vim.keymap.del, "n", lhs, { buffer = bufnr })
  end
end

return M
