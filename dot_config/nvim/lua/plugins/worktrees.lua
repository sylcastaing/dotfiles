return {
  {
    "folke/snacks.nvim",
    keys = {
      {
        "<leader>gw",
        function()
          require("worktrees").pick()
        end,
        desc = "Worktrees",
      },
      {
        "<leader>gW",
        function()
          require("worktrees").create()
        end,
        desc = "Create Worktree",
      },
    },
    init = function()
      vim.api.nvim_create_user_command("Worktree", function(cmd)
        local worktrees = require("worktrees")
        if cmd.args == "create" then
          worktrees.create()
        else
          worktrees.pick()
        end
      end, {
        nargs = "?",
        complete = function()
          return { "switch", "create" }
        end,
        desc = "Switch, create or remove git worktrees",
      })
    end,
  },
}
