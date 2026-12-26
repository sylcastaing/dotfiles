---@class worktrees.Worktree
---@field path string
---@field branch? string
---@field head? string
---@field main boolean
---@field bare boolean
---@field prunable boolean

---@class worktrees.Config
---@field base string Default start point of a new branch
---@field copy string[] Lua patterns matched against the basename of the gitignored files and folders copied into a new worktree

local M = {}

---@type worktrees.Config
M.config = {
  base = "origin/main",
  copy = { "^%.env", "^node_modules$" },
}

---@param opts? worktrees.Config|{}
function M.setup(opts)
  M.config = vim.tbl_deep_extend("force", M.config, opts or {})
end

local function notify(msg, level)
  vim.notify(msg, level or vim.log.levels.INFO, { title = "Worktrees" })
end

---@param args string[]
---@param cwd? string
---@return boolean ok, string output
local function git(args, cwd)
  local res = vim.system(vim.list_extend({ "git" }, args), { cwd = cwd or vim.fn.getcwd(), text = true }):wait()
  local out = vim.trim(res.code == 0 and res.stdout or (res.stderr ~= "" and res.stderr or res.stdout or ""))
  return res.code == 0, out
end

---@param args string[]
---@param cwd? string
---@param cb fun(ok: boolean, output: string)
local function git_async(args, cwd, cb)
  vim.system(vim.list_extend({ "git" }, args), { cwd = cwd or vim.fn.getcwd(), text = true }, function(res)
    local out = vim.trim(res.code == 0 and res.stdout or (res.stderr ~= "" and res.stderr or res.stdout or ""))
    vim.schedule(function()
      cb(res.code == 0, out)
    end)
  end)
end

local spinner = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }

---@class worktrees.Progress
---@field update fun(msg: string)
---@field stop fun(msg: string, level?: integer)

--- A notification with a spinner, kept until `stop` replaces it with the final message.
---@param msg string
---@return worktrees.Progress
local function progress(msg)
  local id = "worktrees." .. vim.uv.hrtime()
  local frame = 0
  local timer = assert(vim.uv.new_timer())
  local function render()
    frame = frame % #spinner + 1
    vim.notify(msg, vim.log.levels.INFO, { id = id, title = "Worktrees", icon = spinner[frame], timeout = false })
  end
  render()
  timer:start(80, 80, vim.schedule_wrap(render))
  return {
    update = function(new)
      msg = new
      render()
    end,
    stop = function(final, level)
      timer:stop()
      timer:close()
      vim.notify(final, level or vim.log.levels.INFO, { id = id, title = "Worktrees" })
    end,
  }
end

---@param msg string
---@param yes fun()
---@param no? fun()
local function confirm(msg, yes, no)
  vim.ui.select({ "Yes", "No" }, { prompt = msg }, function(choice)
    if choice == "Yes" then
      yes()
    elseif no then
      no()
    end
  end)
end

---@param path string
---@param root string
local function is_inside(path, root)
  return path == root or vim.startswith(path, root .. "/")
end

--- `foo/BarBaz_qux.v2` -> `foo-bar-baz-qux-v2`
---@param str string
---@return string
function M.kebab(str)
  local ret = str:gsub("(%l)(%u)", "%1-%2"):lower():gsub("[^%w]+", "-"):gsub("^%-+", ""):gsub("%-+$", "")
  return ret
end

---@param cwd? string
---@return worktrees.Worktree[]
function M.list(cwd)
  local ok, out = git({ "worktree", "list", "--porcelain" }, cwd)
  if not ok then
    return {}
  end
  local ret = {} ---@type worktrees.Worktree[]
  local wt ---@type worktrees.Worktree?
  for _, line in ipairs(vim.split(out, "\n")) do
    local key, value = line:match("^(%S+)%s?(.*)$")
    if key == "worktree" then
      wt = { path = value, main = #ret == 0, bare = false, prunable = false }
      ret[#ret + 1] = wt
    elseif wt and key == "branch" then
      wt.branch = value:gsub("^refs/heads/", "")
    elseif wt and key == "HEAD" then
      wt.head = value:sub(1, 7)
    elseif wt and key == "bare" then
      wt.bare = true
    elseif wt and key == "prunable" then
      wt.prunable = true
    end
  end
  return ret
end

---@param cwd? string
---@return string?
function M.root(cwd)
  local ok, out = git({ "rev-parse", "--show-toplevel" }, cwd)
  return ok and out or nil
end

--- `../{main worktree}-{branch}`, both in kebab case. Built from the main worktree so that a worktree created
--- from a linked one does not stack the names.
---@param branch string
---@param cwd? string
---@return string?
function M.default_path(branch, cwd)
  local main = M.list(cwd)[1]
  if not main then
    return nil
  end
  return vim.fs.joinpath(vim.fs.dirname(main.path), M.kebab(vim.fs.basename(main.path)) .. "-" .. M.kebab(branch))
end

---@param branch string
---@param cwd? string
---@return "local"|"remote"|"new"
function M.branch_kind(branch, cwd)
  if git({ "show-ref", "--verify", "--quiet", "refs/heads/" .. branch }, cwd) then
    return "local"
  elseif git({ "show-ref", "--verify", "--quiet", "refs/remotes/origin/" .. branch }, cwd) then
    return "remote"
  end
  return "new"
end

---@param opts { branch: string, path: string, base?: string, cwd?: string }
---@param cb fun(ok: boolean, output: string)
function M.add(opts, cb)
  if vim.uv.fs_stat(opts.path) then
    return cb(false, opts.path .. " already exists")
  end
  local kind = M.branch_kind(opts.branch, opts.cwd)
  local args = { "worktree", "add" }
  if kind == "local" then
    vim.list_extend(args, { opts.path, opts.branch })
  elseif kind == "remote" then
    vim.list_extend(args, { "--track", "-b", opts.branch, opts.path, "origin/" .. opts.branch })
  else
    -- --no-track: otherwise the new branch would track the base (origin/main) and `git push` would target it
    vim.list_extend(args, { "--no-track", "-b", opts.branch, opts.path, opts.base or M.config.base })
  end
  git_async(args, opts.cwd, cb)
end

---@param src string
---@param dest string
---@param cb fun(ok: boolean)
local function cp(src, dest, cb)
  local cmd = jit.os == "OSX" and { "cp", "-c", "-R" } or { "cp", "-R", "--reflink=auto" }
  vim.system(vim.list_extend(cmd, { src, dest }), {}, function(res)
    cb(res.code == 0)
  end)
end

--- Copy-on-write clone, so a node_modules copy costs no disk space. On macOS, clonefile(2) clones a whole folder
--- in one call (about 1s for 2GB of node_modules, against 26s for `cp -c -R` which clones file by file). It runs
--- in a libuv thread to keep the UI responsive, and falls back to `cp` across volumes.
---@param src string
---@param dest string
---@param cb fun(ok: boolean)
local function clone(src, dest, cb)
  if jit.os ~= "OSX" then
    return cp(src, dest, cb)
  end
  local work = vim.uv.new_work(function(from, to)
    local ffi = require("ffi")
    pcall(ffi.cdef, "int clonefile(const char *src, const char *dst, uint32_t flags);")
    -- The luv annotations miss that the work callback passes its return values to the after callback
    ---@diagnostic disable-next-line: redundant-return-value
    return ffi.C.clonefile(from, to, 0) == 0
  end, function(ok)
    if ok then
      cb(true)
    else
      cp(src, dest, cb)
    end
  end)
  work:queue(src, dest)
end

--- Copies from the main worktree the gitignored files and folders matching `config.copy` (`.env*` and
--- `node_modules` by default), including nested ones such as `apps/api/node_modules`.
---@param path string
---@param cwd? string
---@param cb fun(copied: string[], failed: string[])
function M.copy_ignored(path, cwd, cb)
  local main = M.list(cwd)[1]
  -- --directory collapses ignored folders into one entry, so node_modules is not listed file by file
  local ok, out = git({ "ls-files", "--others", "--ignored", "--exclude-standard", "--directory" }, main and main.path)
  local entries = {} ---@type string[]
  for _, entry in ipairs(ok and main and vim.split(out, "\n", { trimempty = true }) or {}) do
    entry = entry:gsub("/$", "")
    local name = vim.fs.basename(entry)
    local match = vim.iter(M.config.copy):any(function(pattern) ---@param pattern string
      return name:match(pattern) ~= nil
    end)
    if match and not vim.uv.fs_stat(vim.fs.joinpath(path, entry)) then
      entries[#entries + 1] = entry
    end
  end
  local copied, failed, pending = {}, {}, #entries ---@type string[], string[], integer
  if pending == 0 then
    return cb(copied, failed)
  end
  for _, entry in ipairs(entries) do
    local dest = vim.fs.joinpath(path, entry)
    vim.fn.mkdir(vim.fs.dirname(dest), "p")
    clone(vim.fs.joinpath(main.path, entry), dest, function(done)
      table.insert(done and copied or failed, entry)
      pending = pending - 1
      if pending == 0 then
        vim.schedule(function()
          table.sort(copied)
          table.sort(failed)
          cb(copied, failed)
        end)
      end
    end)
  end
end

---@param root string
---@return integer[]
local function file_bufs(root)
  return vim.tbl_filter(function(buf)
    return vim.bo[buf].buflisted
      and vim.bo[buf].buftype == ""
      and is_inside(vim.fs.normalize(vim.api.nvim_buf_get_name(buf)), root)
  end, vim.api.nvim_list_bufs())
end

---@param path string
---@return boolean switched
function M.switch(path)
  local root = M.root()
  if root == path then
    return true
  end
  if root then
    local bufs = file_bufs(root)
    local modified = vim.tbl_filter(function(buf)
      return vim.bo[buf].modified
    end, bufs)
    if #modified > 0 then
      notify(#modified .. " unsaved buffer(s) in " .. vim.fn.fnamemodify(root, ":~"), vim.log.levels.WARN)
      return false
    end
    local persistence = package.loaded["persistence"]
    if persistence and #bufs > 0 then
      persistence.save()
    end
    Snacks.bufdelete.delete({
      filter = function(buf)
        return vim.tbl_contains(bufs, buf)
      end,
    })
    for _, client in ipairs(vim.lsp.get_clients()) do
      if client.root_dir and is_inside(client.root_dir, root) then
        client:stop()
      end
    end
  end
  vim.cmd.cd(vim.fn.fnameescape(path))
  if package.loaded["persistence"] then
    package.loaded["persistence"].load()
  end
  notify("Switched to " .. vim.fn.fnamemodify(path, ":~"))
  return true
end

--- persistence names a session after the cwd, plus `%%{branch}` when its `branch` option is set.
---@param path string
local function delete_sessions(path)
  local ok, config = pcall(require, "persistence.config")
  if not ok then
    return
  end
  local name = config.options.dir .. path:gsub("[\\/:]+", "%%")
  local files = vim.fn.glob(vim.fn.escape(name, "[]*?") .. "%%*.vim", true, true)
  files[#files + 1] = name .. ".vim"
  for _, file in ipairs(files) do
    vim.uv.fs_unlink(file)
  end
end

---@param wt worktrees.Worktree
---@param force boolean
---@param cb fun(ok: boolean, output: string)
function M.delete(wt, force, cb)
  local main = M.list(wt.path)[1]
  local args = { "worktree", "remove", wt.path }
  if force then
    table.insert(args, 3, "--force")
  end
  git_async(args, main and main.path, function(ok, out)
    if ok then
      delete_sessions(wt.path)
    end
    cb(ok, out)
  end)
end

---@param wt worktrees.Worktree
---@param cwd string
---@param done fun()
local function delete_branch(wt, cwd, done)
  if not wt.branch then
    return done()
  end
  confirm("Delete branch " .. wt.branch .. "?", function()
    if git({ "branch", "-d", wt.branch }, cwd) then
      notify("Deleted branch " .. wt.branch)
      return done()
    end
    confirm(wt.branch .. " is not fully merged. Force delete?", function()
      local forced, err = git({ "branch", "-D", wt.branch }, cwd)
      notify(forced and ("Deleted branch " .. wt.branch) or err, forced and vim.log.levels.INFO or vim.log.levels.ERROR)
      done()
    end, done)
  end, done)
end

---@param wt worktrees.Worktree
---@param done? fun() Called at the end of the flow, whatever its outcome
function M.remove(wt, done)
  done = done or function() end
  if wt.main or wt.bare then
    notify("The main worktree cannot be removed", vim.log.levels.WARN)
    return done()
  end
  local main = M.list(wt.path)[1] or M.list()[1]
  if M.root() == wt.path and not M.switch(main.path) then
    return done()
  end
  local name = vim.fn.fnamemodify(wt.path, ":~")
  local _, status = git({ "status", "--porcelain" }, wt.path)
  local function run(force)
    -- Removing a worktree deletes its node_modules too, which takes a few seconds
    local p = progress("Removing " .. name)
    M.delete(wt, force, function(ok, out)
      if not ok then
        p.stop(out, vim.log.levels.ERROR)
        return done()
      end
      p.stop("Removed " .. name)
      delete_branch(wt, main.path, done)
    end)
  end
  if wt.prunable or status == "" then
    confirm("Remove " .. name .. "?", function()
      run(wt.prunable)
    end, done)
  else
    confirm(name .. " has uncommitted changes. Force remove?", function()
      run(true)
    end, done)
  end
end

---@param path string
---@param p worktrees.Progress
local function after_create(path, p)
  p.update("Copying ignored files into " .. vim.fn.fnamemodify(path, ":~"))
  -- Switch only once node_modules is there, otherwise the LSP servers start without the dependencies
  M.copy_ignored(path, nil, function(copied, failed)
    local msg = "Created " .. vim.fn.fnamemodify(path, ":~")
    if #copied > 0 then
      msg = msg .. "\nCopied " .. table.concat(copied, ", ")
    end
    if #failed > 0 then
      p.stop(msg .. "\nFailed to copy " .. table.concat(failed, ", "), vim.log.levels.WARN)
    else
      p.stop(msg)
    end
    M.switch(path)
  end)
end

---@param branch string
---@param base? string
local function ask_path(branch, base)
  Snacks.input({ prompt = "Worktree path", default = M.default_path(branch), completion = "dir" }, function(path)
    if not path or path == "" then
      return
    end
    path = vim.fs.normalize(vim.fn.fnamemodify(path, ":p")):gsub("/$", "")
    local p = progress("Creating " .. vim.fn.fnamemodify(path, ":~"))
    M.add({ branch = branch, path = path, base = base }, function(ok, out)
      if not ok then
        return p.stop(out, vim.log.levels.ERROR)
      end
      after_create(path, p)
    end)
  end)
end

function M.create()
  if not M.root() then
    return notify("Not in a git repository", vim.log.levels.WARN)
  end
  Snacks.input({ prompt = "Branch" }, function(branch)
    branch = branch and vim.trim(branch) or ""
    if branch == "" then
      return
    end
    local p = progress("Fetching origin")
    git_async({ "fetch", "origin" }, nil, function(ok)
      if ok then
        p.stop("Fetched origin")
      else
        p.stop("git fetch failed, using local refs", vim.log.levels.WARN)
      end
      if M.branch_kind(branch) ~= "new" then
        return ask_path(branch)
      end
      Snacks.input({ prompt = "Base", default = M.config.base }, function(base)
        if base and vim.trim(base) ~= "" then
          ask_path(branch, vim.trim(base))
        end
      end)
    end)
  end)
end

function M.pick()
  local root = M.root()
  if not root then
    return notify("Not in a git repository", vim.log.levels.WARN)
  end
  local items = {}
  for _, wt in ipairs(M.list()) do
    if not wt.bare then
      items[#items + 1] = {
        text = (wt.branch or "") .. " " .. wt.path,
        wt = wt,
        cwd = wt.path,
        current = wt.path == root,
      }
    end
  end
  Snacks.picker.pick({
    title = "Worktrees",
    items = items,
    format = function(item)
      local wt = item.wt ---@type worktrees.Worktree
      return {
        { item.current and "● " or "  ", "SnacksPickerGitBranchCurrent" },
        { wt.branch or ("(detached " .. (wt.head or "?") .. ")"), "SnacksPickerGitBranch" },
        { wt.main and " (main)" or "", "SnacksPickerSpecial" },
        { wt.prunable and " (prunable)" or "", "SnacksPickerComment" },
        { "  " },
        { vim.fn.fnamemodify(wt.path, ":~"), "SnacksPickerDir" },
      }
    end,
    preview = function(ctx)
      Snacks.picker.preview.cmd(
        { "git", "--no-pager", "log", "--oneline", "--decorate", "--color=always", "-n", "100" },
        ctx
      )
    end,
    confirm = function(picker, item)
      picker:close()
      if item then
        M.switch(item.wt.path)
      end
    end,
    actions = {
      worktree_create = function(picker)
        picker:close()
        M.create()
      end,
      worktree_remove = function(picker, item)
        picker:close()
        if item then
          M.remove(item.wt, M.pick)
        end
      end,
    },
    win = {
      input = {
        keys = {
          ["<a-n>"] = { "worktree_create", mode = { "n", "i" }, desc = "Create worktree" },
          ["<c-x>"] = { "worktree_remove", mode = { "n", "i" }, desc = "Remove worktree" },
        },
      },
    },
  })
end

return M
