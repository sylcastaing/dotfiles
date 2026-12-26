-- WebStorm-like autosave: save on focus loss / buffer switch, and after a short idle delay following a change.
-- Debounced so format-on-save (LazyVim autoformat) does not fire on every keystroke.
local autosave_group = vim.api.nvim_create_augroup("autosave", { clear = true })
local autosave_delay_ms = 1000
local autosave_timers = {}

local function autosave_buf(buf)
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  local bo = vim.bo[buf]
  if bo.buftype ~= "" or not bo.modifiable or bo.readonly or not bo.modified then
    return
  end
  if vim.api.nvim_buf_get_name(buf) == "" then
    return
  end
  vim.api.nvim_buf_call(buf, function()
    vim.cmd("silent! update")
  end)
end

vim.api.nvim_create_autocmd({ "FocusLost", "BufLeave" }, {
  group = autosave_group,
  callback = function(args)
    autosave_buf(args.buf)
  end,
})

vim.api.nvim_create_autocmd({ "InsertLeave", "TextChanged" }, {
  group = autosave_group,
  callback = function(args)
    local buf = args.buf
    local timer = autosave_timers[buf]
    if timer then
      timer:stop()
    else
      timer = assert(vim.uv.new_timer())
      autosave_timers[buf] = timer
    end
    timer:start(
      autosave_delay_ms,
      0,
      vim.schedule_wrap(function()
        -- Skip while typing: InsertLeave/TextChanged will re-arm the timer.
        if vim.api.nvim_get_mode().mode:sub(1, 1) ~= "i" then
          autosave_buf(buf)
        end
      end)
    )
  end,
})
