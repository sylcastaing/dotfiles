local Util = require("lazyvim.util")

return {
  "nvim-telescope/telescope.nvim",
  opts = {
    defaults = {
      pickers = {
        find_files = {
          hidden = true,
        },
      },
    },
  },
}
