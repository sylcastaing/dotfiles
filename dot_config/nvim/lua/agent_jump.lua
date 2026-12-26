-- Called by sketchybar's agent-status over `nvim --server`: shows the terminal running an agent.
-- `pids` are the agent process and its ancestors; the terminal's job is one of them.
local M = {}

local function find_buffer(pids)
  local wanted = {}
  for _, pid in ipairs(pids) do
    wanted[pid] = true
  end
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.bo[buf].buftype == "terminal" and wanted[vim.b[buf].terminal_job_pid] then
      return buf
    end
  end
end

local function show(buf)
  local win = vim.fn.win_findbuf(buf)[1]
  if win then
    vim.fn.win_gotoid(win)
  else
    local ok, terminal = pcall(require, "toggleterm.terminal")
    local term = ok and terminal.find(function(t)
      return t.bufnr == buf
    end)
    if term then
      term:open()
      if term.window and vim.api.nvim_win_is_valid(term.window) then
        vim.api.nvim_set_current_win(term.window)
      end
    else
      vim.cmd("botright sbuffer " .. buf)
    end
  end
  vim.cmd("startinsert")
end

function M.focus(pids)
  local buf = find_buffer(pids)
  if not buf then
    return 0
  end
  -- Leave the RPC call before touching windows.
  vim.schedule(function()
    show(buf)
  end)
  return 1
end

return M
