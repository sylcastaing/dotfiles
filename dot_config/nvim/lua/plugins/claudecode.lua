-- Provider for claudecode.nvim backed by toggleterm, so Claude is one more tab of the toggleterm winbar.
-- Always opens at the bottom with the default toggleterm size, like the other terminals.
local term = nil

local function alive()
  return term ~= nil and term.bufnr ~= nil and vim.api.nvim_buf_is_valid(term.bufnr)
end

local provider
provider = {
  setup = function() end,

  open = function(cmd_string, env_table, effective_config, focus)
    require("terminals").leave_float()
    local origin = vim.api.nvim_get_current_win()
    if not alive() then
      term = require("toggleterm.terminal").Terminal:new({
        id = 0, -- first tab of the winbar; numbered toggles (<c-/>, 1<c-/>...) never reach it
        cmd = cmd_string,
        env = env_table,
        dir = effective_config.cwd,
        display_name = "claude",
        direction = "horizontal",
        close_on_exit = true,
        on_exit = function()
          term = nil
        end,
      })
    end
    if not term:is_open() then
      term:open(nil, "horizontal")
    end
    if focus == false and vim.api.nvim_win_is_valid(origin) then
      vim.api.nvim_set_current_win(origin)
    elseif term.window and vim.api.nvim_win_is_valid(term.window) then
      vim.api.nvim_set_current_win(term.window)
      vim.cmd("startinsert")
    end
  end,

  close = function()
    if term then
      term:shutdown()
      term = nil
    end
  end,

  simple_toggle = function(cmd_string, env_table, effective_config)
    if alive() and term:is_open() then
      term:close()
    else
      provider.open(cmd_string, env_table, effective_config, true)
    end
  end,

  focus_toggle = function(cmd_string, env_table, effective_config)
    if alive() and term:is_open() then
      if term:is_focused() then
        term:close()
      else
        vim.api.nvim_set_current_win(term.window)
        vim.cmd("startinsert")
      end
    else
      provider.open(cmd_string, env_table, effective_config, true)
    end
  end,

  get_active_bufnr = function()
    return alive() and term.bufnr or nil
  end,

  is_available = function()
    return pcall(require, "toggleterm")
  end,
}

return {
  "coder/claudecode.nvim",
  opts = {
    terminal = {
      provider = provider,
    },
  },
}
