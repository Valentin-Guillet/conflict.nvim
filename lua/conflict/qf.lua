local M = {}

---Populate the quickfix list with every conflict start marker found in the
---current git repository, then open the quickfix window.
function M.populate()
  -- Resolve the repository root so that we can build absolute paths.
  local root = vim.trim(vim.fn.system("git rev-parse --show-toplevel"))
  if vim.v.shell_error ~= 0 then
    vim.notify("conflict.nvim: not in a git repository", vim.log.levels.WARN)
    return
  end

  -- `git grep` exits 0 on matches, 1 when no matches, >1 on error.
  -- --full-name always prints paths relative to the repo root.
  local lines = vim.fn.systemlist(
    "git -C " .. vim.fn.shellescape(root) .. " grep -n --full-name '^<<<<<<<'"
  )
  local exit = vim.v.shell_error

  if exit > 1 then
    vim.notify("conflict.nvim: git grep failed", vim.log.levels.ERROR)
    return
  end

  if #lines == 0 then
    vim.notify("conflict.nvim: no conflicts found in repository", vim.log.levels.INFO)
    vim.fn.setqflist({}, "r", { title = "Git Conflicts", items = {} })
    return
  end

  local items = {}
  for _, line in ipairs(lines) do
    local file, lnum, text = line:match("^(.-):(%d+):(.*)$")
    if file then
      table.insert(items, {
        filename = root .. "/" .. file,
        lnum     = tonumber(lnum),
        col      = 1,
        text     = vim.trim(text),
      })
    end
  end

  vim.fn.setqflist({}, "r", { title = "Git Conflicts", items = items })
  vim.cmd("copen")
end

return M
