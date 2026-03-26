local markers = require("conflict.markers")

local M = {}

---Move the cursor to the [count]-th match of *pattern*.
---Wraps around the buffer and stops early when no match exists.
---@param pattern string vim search pattern
---@param backward boolean
---@param count integer
local function goto_pattern(pattern, backward, count)
  local flags = backward and "bw" or "w"
  for _ = 1, count do
    if vim.fn.search(pattern, flags) == 0 then
      break
    end
  end
end

function M.next_start(count)  goto_pattern(markers.START, false, count) end
function M.prev_start(count)  goto_pattern(markers.START, true,  count) end
function M.next_end(count)    goto_pattern(markers.STOP,  false, count) end
function M.prev_end(count)    goto_pattern(markers.STOP,  true,  count) end
function M.next_marker(count) goto_pattern(markers.ANY,   false, count) end
function M.prev_marker(count) goto_pattern(markers.ANY,   true,  count) end

return M
