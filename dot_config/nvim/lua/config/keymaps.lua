-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

local terminals = require("terminals")

local function prompt_terminal_name()
  vim.ui.input({ prompt = "Terminal name: " }, function(name)
    if name and name ~= "" then
      terminals.rename(name)
    end
  end)
end

local function toggle_terminal()
  terminals.toggle(vim.v.count)
end

vim.api.nvim_create_user_command("TermName", function(opts)
  terminals.rename(opts.args)
end, { nargs = 1, desc = "Rename the current terminal" })
vim.api.nvim_create_user_command("Terms", terminals.pick_buffer, { desc = "List terminals" })

vim.keymap.set("n", "<leader>rn", prompt_terminal_name, { desc = "Rename terminal" })

-- toggleterm replaces the Snacks terminal
vim.keymap.set({ "n", "t" }, "<c-/>", toggle_terminal, { desc = "Terminal" })
vim.keymap.set({ "n", "t" }, "<c-_>", toggle_terminal, { desc = "which_key_ignore" })
vim.keymap.set("n", "<leader>ft", terminals.pick, { desc = "Terminals" })
vim.keymap.set("n", "<leader>fT", terminals.new, { desc = "New terminal" })
