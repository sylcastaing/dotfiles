local M = {}

-- Rename the current terminal: toggleterm terminals get a winbar name, others a new buffer name
function M.rename(name)
  if vim.bo.filetype == "toggleterm" then
    vim.cmd("ToggleTermSetName " .. name)
    return
  end
  local buf = vim.api.nvim_get_current_buf()
  for _, term in ipairs(Snacks.terminal.list()) do
    if term.buf == buf then
      term:set_title(name)
      return
    end
  end
  vim.cmd.file(vim.fn.fnameescape(name))
end

-- Pick among all terminal buffers, including unlisted ones that <leader>, hides
function M.pick_buffer()
  local snacks_terms = {}
  for _, term in ipairs(Snacks.terminal.list()) do
    snacks_terms[term.buf] = term
  end
  local items = {}
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.bo[buf].buftype == "terminal" then
      table.insert(items, buf)
    end
  end
  if #items == 0 then
    vim.notify("No terminal", vim.log.levels.INFO)
    return
  end
  vim.ui.select(items, {
    prompt = "Terminals",
    format_item = function(buf)
      return ("%d  %s"):format(buf, vim.api.nvim_buf_get_name(buf))
    end,
  }, function(buf)
    if not buf then
      return
    end
    if snacks_terms[buf] then
      snacks_terms[buf]:focus()
    else
      vim.api.nvim_set_current_buf(buf)
    end
  end)
end

-- A new terminal opened from a floating window (picker, lazygit...) fails with "Invalid terminal direction"
function M.leave_float()
  if vim.api.nvim_win_get_config(0).relative == "" then
    return
  end
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.api.nvim_win_get_config(win).relative == "" then
      vim.api.nvim_set_current_win(win)
      return
    end
  end
end

function M.toggle(id)
  M.leave_float()
  require("toggleterm").toggle(id, nil, "git_dir", "horizontal")
end

function M.new()
  local max_id = 0
  for _, term in ipairs(require("toggleterm.terminal").get_all(true)) do
    max_id = math.max(max_id, term.id)
  end
  M.toggle(max_id + 1)
end

function M.pick()
  local items = {}
  for _, term in ipairs(require("toggleterm.terminal").get_all(true)) do
    table.insert(items, {
      text = ("%d  %s  %s"):format(term.id, term.display_name or term.name or "", term.dir or ""),
      term = term,
    })
  end
  if #items == 0 then
    vim.notify("No terminal", vim.log.levels.INFO)
    return
  end
  Snacks.picker.pick({
    title = "Terminals",
    finder = function()
      return items
    end,
    format = "text",
    layout = { preset = "select" },
    confirm = function(picker, item)
      picker:close()
      if not item then
        return
      end
      vim.schedule(function()
        if item.term:is_open() then
          vim.api.nvim_set_current_win(item.term.window)
        else
          M.leave_float()
          item.term:open(nil, "horizontal")
        end
      end)
    end,
  })
end

return M
