local function shell_name()
  return vim.fn.fnamemodify(vim.o.shell, ":t")
end

-- Catppuccin colors, with a fallback on the current highlight groups for other colorschemes
local function palette()
  local ok, palettes = pcall(require, "catppuccin.palettes")
  if ok and vim.g.colors_name and vim.g.colors_name:find("catppuccin") then
    return palettes.get_palette()
  end
  local function fg(name)
    return vim.api.nvim_get_hl(0, { name = name, link = false }).fg
  end
  local function bg(name)
    return vim.api.nvim_get_hl(0, { name = name, link = false }).bg
  end
  return {
    mauve = fg("Statement"),
    crust = bg("NormalFloat"),
    text = fg("Normal"),
    surface0 = bg("CursorLine"),
    surface1 = bg("Visual"),
    overlay1 = fg("Comment"),
  }
end

-- Tabs drawn as flat pills like the tmux bar and sketchybar: no accent, the selected one only turns brighter
local function set_winbar_highlights()
  local c = palette()
  -- One background for the terminal body and the winbar, so they always match
  local bar = c.mantle or vim.api.nvim_get_hl(0, { name = "NormalFloat", link = false }).bg
  local function set(name, opts)
    vim.api.nvim_set_hl(0, name, opts)
  end
  set("ToggleTermBg", { fg = c.text, bg = bar })
  set("TermTabActive", { fg = c.text, bg = c.surface1, bold = true })
  set("TermTab", { fg = c.overlay1, bg = c.surface0 })
end

local function render_winbar(current_id)
  local parts = { " " }
  for _, term in ipairs(require("toggleterm.terminal").get_all()) do
    local suffix = term.id == current_id and "Active" or ""
    table.insert(
      parts,
      ("%%%d@v:lua.___toggleterm_winbar_click@%%#TermTab%s# %d %s %%#ToggleTermBg#%%X "):format(
        term.id,
        suffix,
        term.id,
        term.display_name or shell_name()
      )
    )
  end
  return table.concat(parts)
end

return {
  {
    "akinsho/toggleterm.nvim",
    version = "*",
    -- Keymaps live in config/keymaps.lua: LazyVim's own <c-/>, <leader>ft and <leader>fT would override them here
    cmd = { "ToggleTerm", "TermSelect", "ToggleTermSetName" },
    opts = {
      direction = "horizontal",
      size = 15,
      shade_terminals = false,
      highlights = {
        Normal = { link = "ToggleTermBg" },
        NormalNC = { link = "ToggleTermBg" },
        SignColumn = { link = "ToggleTermBg" },
        EndOfBuffer = { link = "ToggleTermBg" },
        WinBar = { link = "ToggleTermBg" },
        WinBarNC = { link = "ToggleTermBg" },
      },
      winbar = {
        enabled = true,
      },
      -- One terminal visible at a time: the winbar tabs switch between them
      on_open = function(term)
        for _, other in ipairs(require("toggleterm.terminal").get_all(true)) do
          if other.id ~= term.id and other:is_open() then
            other:close()
          end
        end
        for option, value in pairs({ statuscolumn = " ", number = false, relativenumber = false, signcolumn = "no", cursorline = false }) do
          vim.api.nvim_set_option_value(option, value, { win = term.window })
        end
      end,
    },
    config = function(_, opts)
      set_winbar_highlights()
      require("toggleterm").setup(opts)
      require("toggleterm.ui").winbar = render_winbar
      set_winbar_highlights()
      vim.api.nvim_create_autocmd("ColorScheme", {
        group = vim.api.nvim_create_augroup("toggleterm_winbar_hl", { clear = true }),
        callback = set_winbar_highlights,
      })
    end,
  },
}
