-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here

vim.opt.listchars = 'space:·,tab:->"'
vim.opt.statuscolumn = "%s %{v:lnum} %{v:relnum} "

-- Prettier only in projects with a Prettier config (see plugins/formatting.lua for oxfmt)
vim.g.lazyvim_prettier_needs_config = true
