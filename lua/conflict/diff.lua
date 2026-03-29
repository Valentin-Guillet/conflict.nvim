local util = require("conflict.util")

local M = {}

-- Per-tab state, indexed by tabpage handle.
-- Entries are cleaned up in the TabClosed autocmd registered below.
local diff_tabs = {}

-- ─── file-version producer ────────────────────────────────────────────────────

---Return a copy of `orig_lines` with conflicts resolved to `choice`.
---
---  * If `target` is given, only that conflict is resolved; every other
---    conflict block is copied verbatim (so it produces no diff hunk in the
---    two-way view).
---  * If `target` is nil, every conflict in the file is resolved.
---
---Returns nil when `choice` is "base" and a conflict has no `|||||||` section.
---@param orig_lines string[]
---@param choice     "ours"|"theirs"|"base"
---@param target     table|nil  conflict table {start,base,sep,stop}
---@return string[]|nil
local function make_version(orig_lines, choice, target)
  local result = {}
  local i = 1
  while i <= #orig_lines do
    if orig_lines[i]:match("^<<<<<<<") then
      local c = util.parse_conflict(orig_lines, i)
      if c then
        local resolve_this = (target == nil) or (target.start == c.start)
        if resolve_this then
          local s, e
          if choice == "ours" then
            s, e = c.start + 1, (c.base or c.sep) - 1
          elseif choice == "base" then
            if not c.base then return nil end
            s, e = c.base + 1, c.sep - 1
          else -- theirs
            s, e = c.sep + 1, c.stop - 1
          end
          for l = s, e do table.insert(result, orig_lines[l]) end
          i = c.stop + 1
        else
          -- Keep this conflict unchanged so it produces no diff hunk.
          for l = i, c.stop do table.insert(result, orig_lines[l]) end
          i = c.stop + 1
        end
      else
        -- Malformed marker; keep as-is.
        table.insert(result, orig_lines[i])
        i = i + 1
      end
    else
      table.insert(result, orig_lines[i])
      i = i + 1
    end
  end
  return result
end

-- ─── scratch buffer helpers ───────────────────────────────────────────────────

local function make_scratch(name, lines, ft, buftype)
  local bufnr = vim.api.nvim_create_buf(true, true)
  vim.bo[bufnr].buftype   = buftype or "nofile"
  vim.bo[bufnr].bufhidden = "wipe"
  vim.bo[bufnr].swapfile  = false
  vim.bo[bufnr].filetype  = ft
  -- Disable undo while filling the initial content so that repeated `u`
  -- can never undo past this point and leave the buffer empty.
  vim.bo[bufnr].undolevels = -1
  vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
  vim.bo[bufnr].undolevels = vim.o.undolevels
  vim.bo[bufnr].modified  = false
  pcall(vim.api.nvim_buf_set_name, bufnr, name)
  return bufnr
end

---Attach a BufWriteCmd to `bufnr` that pushes its lines directly into
---`orig_bufnr`, leaving the original file untouched on disk.
---The original buffer becomes modified (unsaved) — the user saves it
---normally with `:w` when they are done.  This preserves the undo tree
---of the original buffer and never writes stale content to disk.
local function attach_write_cmd(bufnr, orig_bufnr)
  vim.api.nvim_create_autocmd("BufWriteCmd", {
    buffer = bufnr,
    callback = function()
      if not vim.api.nvim_buf_is_valid(orig_bufnr) then
        vim.notify("conflict.nvim: original buffer no longer exists", vim.log.levels.ERROR)
        return
      end
      local content = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
      vim.api.nvim_buf_set_lines(orig_bufnr, 0, -1, false, content)
      vim.bo[bufnr].modified = false
      vim.notify(
        "Applied to " .. vim.fn.fnamemodify(vim.api.nvim_buf_get_name(orig_bufnr), ":~:."),
        vim.log.levels.INFO
      )
    end,
  })
end

-- ─── base toggle ─────────────────────────────────────────────────────────────

local function toggle_base()
  local tab   = vim.api.nvim_get_current_tabpage()
  local state = diff_tabs[tab]
  if not state then return end

  if not state.base_lines then
    vim.notify(
      "conflict.nvim: no base section available (not a diff3 conflict)",
      vim.log.levels.INFO
    )
    return
  end

  -- If the base window is already open, close it.
  if state.base_bufnr and vim.api.nvim_buf_is_valid(state.base_bufnr) then
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
      if vim.api.nvim_win_get_buf(win) == state.base_bufnr then
        vim.api.nvim_win_close(win, true)
      end
    end
    pcall(vim.api.nvim_buf_delete, state.base_bufnr, { force = true })
    state.base_bufnr = nil
    return
  end

  -- Open base in a new vertical split to the right of the rightmost window.
  local cur_win   = vim.api.nvim_get_current_win()
  local fname     = vim.fn.fnamemodify(state.original_file, ":t")
  local base_bufnr = make_scratch("[base] " .. fname, state.base_lines, state.ft)
  vim.bo[base_bufnr].modifiable = false

  local wins        = vim.api.nvim_tabpage_list_wins(tab)
  local rightmost   = wins[1]
  for _, win in ipairs(wins) do
    if vim.api.nvim_win_get_position(win)[2]
       > vim.api.nvim_win_get_position(rightmost)[2]
    then
      rightmost = win
    end
  end
  vim.api.nvim_set_current_win(rightmost)
  vim.cmd("vsplit")
  vim.api.nvim_win_set_buf(0, base_bufnr)
  vim.cmd("diffthis")  -- sync scrolling with left/right; base is read-only so dp/do on it are harmless

  -- q and <leader>b close the base split (like a help buffer).
  for _, key in ipairs({ "q", "<leader>b" }) do
    vim.keymap.set("n", key, "<cmd>close<cr>", {
      buffer  = base_bufnr,
      silent  = true,
      nowait  = true,
      desc    = "Diff: close base reference split",
    })
  end

  -- Restore focus to the window that was active before opening base.
  vim.api.nvim_set_current_win(cur_win)

  state.base_bufnr = base_bufnr
end

-- ─── tab-close cleanup ────────────────────────────────────────────────────────

-- Registered once when this module is first loaded.
vim.api.nvim_create_autocmd("TabClosed", {
  callback = function(args)
    local tab = tonumber(args.match)
    if diff_tabs[tab] then
      local state = diff_tabs[tab]
      diff_tabs[tab] = nil
      -- Scratch buffers with bufhidden=wipe are already cleaned up by Neovim;
      -- only the base buffer (created later) might still be valid.
      if state.base_bufnr and vim.api.nvim_buf_is_valid(state.base_bufnr) then
        pcall(vim.api.nvim_buf_delete, state.base_bufnr, { force = true })
      end
    end

    -- If every remaining tabpage is a diff tab (no normal editing tabs left),
    -- quit Neovim.  Use qa! because the only open buffers are scratch buffers.
    vim.schedule(function()
      local remaining = vim.api.nvim_list_tabpages()
      if #remaining == 0 then return end
      for _, t in ipairs(remaining) do
        local state = diff_tabs[t]
        if not state then return end           -- found a normal tab; do nothing
        if not state.close_if_last then return end  -- opt-out
      end
      pcall(vim.cmd, "qa!")
    end)
  end,
})

-- ─── public API ──────────────────────────────────────────────────────────────

---Open a two-way diff tab for resolving conflicts.
---
---Layout:  [left_choice] | [right_choice]
---`:w` on the left buffer writes back to the original file.
---`toggle_base_key` (if set) toggles a read-only base reference split.
---`close_if_last` (default true) quits Neovim when the diff tab is the
---last remaining tabpage.
---
---@param mode            "single"|"whole"
---@param left_choice     "ours"|"theirs"
---@param toggle_base_key string|nil
---@param close_if_last   boolean|nil
function M.open(mode, left_choice, toggle_base_key, close_if_last)
  if close_if_last == nil then close_if_last = true end
  local orig_bufnr    = vim.api.nvim_get_current_buf()
  local original_file = vim.api.nvim_buf_get_name(orig_bufnr)

  if original_file == "" then
    vim.notify("conflict.nvim: buffer has no file name", vim.log.levels.WARN)
    return
  end

  local ft         = vim.bo[orig_bufnr].filetype
  local orig_lines = vim.api.nvim_buf_get_lines(orig_bufnr, 0, -1, false)
  local cursor_line = vim.api.nvim_win_get_cursor(0)[1]

  -- Resolve target conflict for single mode.
  local target = nil
  if mode == "single" then
    target = util.get_conflict_at(cursor_line)
    if not target then
      vim.notify("conflict.nvim: cursor is not inside a conflict", vim.log.levels.WARN)
      return
    end
  end

  local right_choice = (left_choice == "ours") and "theirs" or "ours"
  local left_lines   = make_version(orig_lines, left_choice,  target)
  local right_lines  = make_version(orig_lines, right_choice, target)
  local base_lines   = make_version(orig_lines, "base",       target)
  -- base_lines is nil when no base section exists — toggle_base will notify.

  local fname       = vim.fn.fnamemodify(original_file, ":t")
  -- Left buffer uses "acwrite" so :w triggers BufWriteCmd instead of E382.
  -- Right and base buffers stay as "nofile" (no write path needed).
  local left_bufnr  = make_scratch("[" .. left_choice  .. "] " .. fname, left_lines,  ft, "acwrite")
  local right_bufnr = make_scratch("[" .. right_choice .. "] " .. fname, right_lines, ft)

  attach_write_cmd(left_bufnr, orig_bufnr)

  -- Open a new tab.  Remove the empty buffer tabnew inserts.
  vim.cmd("tabnew")
  local temp_buf = vim.api.nvim_get_current_buf()
  local left_win = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_buf(left_win, left_bufnr)
  if vim.api.nvim_buf_is_valid(temp_buf) and temp_buf ~= left_bufnr then
    pcall(vim.api.nvim_buf_delete, temp_buf, { force = true })
  end
  vim.cmd("diffthis")

  vim.cmd("vsplit")
  local right_win = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_buf(right_win, right_bufnr)
  vim.cmd("diffthis")

  local tab = vim.api.nvim_get_current_tabpage()

  diff_tabs[tab] = {
    original_file = original_file,
    base_lines    = base_lines,
    base_bufnr    = nil,
    left_bufnr    = left_bufnr,
    right_bufnr   = right_bufnr,
    ft            = ft,
    close_if_last = close_if_last,
  }

  -- Close the whole tab when either scratch buffer is closed.
  -- vim.schedule defers execution until after the wipeout completes.
  for _, bufnr in ipairs({ left_bufnr, right_bufnr }) do
    vim.api.nvim_create_autocmd("BufWipeout", {
      buffer = bufnr,
      callback = function()
        vim.schedule(function()
          local state = diff_tabs[tab]
          if not state then return end  -- already cleaned up
          for _, b in ipairs({ state.left_bufnr, state.right_bufnr, state.base_bufnr }) do
            if b and vim.api.nvim_buf_is_valid(b) then
              pcall(vim.api.nvim_buf_delete, b, { force = true })
            end
          end
          -- Neovim closes the tab automatically once all its windows are gone.
          -- TabClosed will handle the diff_tabs cleanup.
        end)
      end,
    })
  end

  vim.api.nvim_create_autocmd("QuitPre", {
    buffer = right_bufnr,
    nested = true,  -- NEEDED, otherwise the BufWriteCmd of left don't fire

    -- Must use `command` instead of `callback` to interrupt the event
    -- cf. https://github.com/neovim/neovim/issues/38538
    command = string.format("try | bdelete %d | catch | throw 'Cancelled' | endtry", left_bufnr)
  })

  -- Set up toggle-base keymap on both scratch buffers (if a key is configured).
  if toggle_base_key then
    for _, bufnr in ipairs({ left_bufnr, right_bufnr }) do
      vim.keymap.set("n", toggle_base_key, toggle_base, {
        buffer  = bufnr,
        silent  = true,
        nowait  = true,
        desc    = "Diff: toggle base reference split",
      })
    end
  end

  -- Override do/dp on both diff buffers to always target each other, so that
  -- opening the base buffer (a third diff window) does not make the commands
  -- ambiguous or route changes through the base.
  local function diffget(from) vim.cmd("diffget " .. from) end
  local function diffput(to)   vim.cmd("diffput "  .. to)  end
  vim.keymap.set("n", "do", function() diffget(right_bufnr) end, { buffer = left_bufnr,  desc = "Diff: get from right" })
  vim.keymap.set("n", "dp", function() diffput(right_bufnr) end, { buffer = left_bufnr,  desc = "Diff: put to right"  })
  vim.keymap.set("n", "do", function() diffget(left_bufnr)  end, { buffer = right_bufnr, desc = "Diff: get from left" })
  vim.keymap.set("n", "dp", function() diffput(left_bufnr)  end, { buffer = right_bufnr, desc = "Diff: put to left"   })

  -- Position both windows at the start of the resolved conflict.
  local cursor_row = target
    and math.min(target.start, math.min(#left_lines, #right_lines))
    or  1
  vim.api.nvim_win_set_cursor(right_win, { cursor_row, 0 })
  vim.api.nvim_win_set_cursor(left_win,  { cursor_row, 0 })

  -- Focus the left window.
  vim.api.nvim_set_current_win(left_win)
end

return M
