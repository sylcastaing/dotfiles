-- Show the formatter's printWidth as a thin vertical line (see print_width_line below) (oxfmt first, then prettier, same order as formatting.lua)
local formatter_configs = {
  { "oxfmt.config.ts", "oxfmt.config.mts" },
  { ".oxfmtrc.json", ".oxfmtrc.jsonc" },
  { ".prettierrc", ".prettierrc.json", ".prettierrc.js", "prettier.config.js", "prettier.config.mjs" },
}
local print_width_cache = {}

local function resolve_print_width(config, cb)
  if print_width_cache[config] ~= nil then
    return cb(print_width_cache[config] or nil)
  end
  local function done(width)
    print_width_cache[config] = width or false
    cb(width)
  end
  if config:match("oxfmt%.config%.m?ts$") then
    vim.system({
      "node",
      "--input-type=module",
      "-e",
      "const m = await import(process.argv[1]); console.log(m.default.printWidth ?? '')",
      config,
    }, { text = true }, function(res)
      vim.schedule(function()
        done(res.code == 0 and tonumber(vim.trim(res.stdout)) or nil)
      end)
    end)
    return
  end
  local ok, lines = pcall(vim.fn.readfile, config)
  local text = ok and table.concat(lines, "\n") or ""
  done(tonumber(text:match("printWidth[\"']?%s*:%s*(%d+)")))
end

local print_width_group = vim.api.nvim_create_augroup("print_width_colorcolumn", { clear = true })

-- Window variables outlive the buffer: reset before the autocmd below sets the width of the new one
vim.api.nvim_create_autocmd({ "BufWinEnter", "BufEnter" }, {
  group = print_width_group,
  callback = function()
    vim.w.print_width = nil
  end,
})

vim.api.nvim_create_autocmd({ "BufWinEnter", "BufEnter" }, {
  group = print_width_group,
  pattern = { "*.ts", "*.tsx", "*.js", "*.jsx", "*.json", "*.jsonc" },
  callback = function(ev)
    local win = vim.api.nvim_get_current_win()
    local dir = vim.fs.dirname(vim.api.nvim_buf_get_name(ev.buf))
    for _, names in ipairs(formatter_configs) do
      local config = vim.fs.find(names, { path = dir, upward = true })[1]
      if config then
        resolve_print_width(config, function(width)
          if width and vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == ev.buf then
            vim.w[win].print_width = width
            vim.cmd.redraw()
          end
        end)
        return
      end
    end
  end,
})

-- Thin 1/8-cell line right after the printWidth column, drawn only on lines that do not reach it
local print_width_ns = vim.api.nvim_create_namespace("print_width_line")
vim.api.nvim_set_decoration_provider(print_width_ns, {
  on_win = function(_, win)
    return vim.w[win].print_width ~= nil
  end,
  on_line = function(_, win, buf, row)
    local width = vim.w[win].print_width
    local line = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or ""
    -- Inline virtual text (LSP inlay hints) widens the rendered line and the overlay would hide characters
    local rendered = vim.fn.strdisplaywidth(line)
    local marks = vim.api.nvim_buf_get_extmarks(buf, -1, { row, 0 }, { row, -1 }, { details = true })
    for _, mark in ipairs(marks) do
      local details = mark[4]
      if details.virt_text and details.virt_text_pos == "inline" then
        for _, chunk in ipairs(details.virt_text) do
          rendered = rendered + vim.fn.strdisplaywidth(chunk[1])
        end
      end
    end
    if rendered > width then
      return
    end
    vim.api.nvim_buf_set_extmark(buf, print_width_ns, row, 0, {
      virt_text = { { "\u{258F}", "PrintWidthLine" } },
      virt_text_win_col = width,
      hl_mode = "combine",
      ephemeral = true,
    })
  end,
})

-- Line color: Normal background nudged 12% toward the foreground, whatever the colorscheme
local function set_print_width_hl()
  local normal = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  if not (normal.bg and normal.fg) then
    return
  end
  local function mix(a, b, t)
    local function channel(shift)
      local ca = bit.band(bit.rshift(a, shift), 0xff)
      local cb = bit.band(bit.rshift(b, shift), 0xff)
      return math.floor(ca + (cb - ca) * t + 0.5)
    end
    return bit.lshift(channel(16), 16) + bit.lshift(channel(8), 8) + channel(0)
  end
  vim.api.nvim_set_hl(0, "PrintWidthLine", { fg = mix(normal.bg, normal.fg, 0.12) })
end

vim.api.nvim_create_autocmd({ "ColorScheme", "VimEnter" }, {
  group = vim.api.nvim_create_augroup("print_width_hl", { clear = true }),
  callback = set_print_width_hl,
})
-- This module can load after both events above (nvim started without a file)
set_print_width_hl()
