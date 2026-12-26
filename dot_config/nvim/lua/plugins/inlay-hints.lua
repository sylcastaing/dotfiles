-- WebStorm-like inlay hints: only parameter names on literal arguments, no inferred types
local ts_inlay_hints = {
  enumMemberValues = { enabled = true },
  functionLikeReturnTypes = { enabled = false },
  parameterNames = { enabled = "literals", suppressWhenArgumentMatchesName = true },
  parameterTypes = { enabled = false },
  propertyDeclarationTypes = { enabled = false },
  variableTypes = { enabled = false },
}

return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        vtsls = {
          settings = {
            typescript = { inlayHints = ts_inlay_hints },
            javascript = { inlayHints = ts_inlay_hints },
          },
        },
      },
    },
  },
  {
    "catppuccin/nvim",
    opts = {
      integrations = {
        native_lsp = { inlay_hints = { background = false } },
      },
      custom_highlights = function(colors)
        return {
          LspInlayHint = { fg = colors.overlay0, bg = colors.none, style = { "italic" } },
        }
      end,
    },
  },
}
