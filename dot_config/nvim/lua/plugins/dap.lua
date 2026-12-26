return {
  {
    "mfussenegger/nvim-dap",
    optional = true,
    opts = function()
      local dap = require("dap")

      -- launch.json uses "node-terminal"; js-debug handles it but no adapter is declared by the typescript extra
      if not dap.adapters["node-terminal"] then
        dap.adapters["node-terminal"] = {
          type = "server",
          host = "localhost",
          port = "${port}",
          executable = {
            command = "js-debug-adapter",
            args = { "${port}" },
          },
        }
      end

      local js_filetypes = { "typescript", "javascript", "typescriptreact", "javascriptreact" }
      require("dap.ext.vscode").type_to_filetypes["node-terminal"] = js_filetypes
    end,
  },
}
