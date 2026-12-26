return {
  {
    "folke/snacks.nvim",
    opts = {
      -- The theme Snacks generates would override the catppuccin theme of ~/.config/lazygit/config.yml
      lazygit = { configure = false },
      picker = {
        sources = {
          -- ignored = true keeps .env and other gitignored dotfiles; exclude drops the noisy dirs
          files = { hidden = true, ignored = true, exclude = { "dist", "node_modules", ".turbo", ".next", "coverage" } },
          grep = { hidden = true, ignored = true, exclude = { "dist", "node_modules", ".turbo", ".next", "coverage" } },
          explorer = { hidden = true, ignored = true },
        },
      },
    },
  },
}
