-- Load the bundled Lua modules from the same directory as this init.lua.
vim.opt.runtimepath:prepend(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2)))

vim.env.VIMINIT = nil

vim.g.mapleader = " "
vim.g.maplocalleader = " "

-- `argv()` is mutable and nvim-tree replaces a directory argument with its
-- internal `NvimTree_1` buffer before this config is evaluated. `v:argv`
-- retains the original process command line, so extract the first real file
-- or directory argument while skipping Neovim options and Ex commands.
local function original_startup_path()
  local options_with_value = {
    ["--cmd"] = true, ["-c"] = true, ["-u"] = true, ["-i"] = true,
    ["-S"] = true, ["--listen"] = true, ["--server"] = true,
    ["--startuptime"] = true, ["--log"] = true,
  }
  local skip_next = false
  for index = 2, #vim.v.argv do
    local argument = vim.v.argv[index]
    if skip_next then
      skip_next = false
    elseif options_with_value[argument] then
      skip_next = true
    elseif argument:sub(1, 1) ~= "-" and argument:sub(1, 1) ~= "+" then
      return vim.fn.fnamemodify(argument, ":p")
    end
  end
  return ""
end
local startup_arg_path = original_startup_path()

vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.mouse = "a"
vim.opt.ignorecase = true
vim.opt.smartcase = false
vim.opt.expandtab = true
vim.opt.shiftwidth = 2
vim.opt.tabstop = 2
vim.opt.softtabstop = 2
vim.opt.smartindent = true
vim.opt.termguicolors = true
require("onedark").setup({
  style = "darker",
  term_colors = true,
  code_style = {
    comments = "italic",
    keywords = "none",
    functions = "none",
    strings = "none",
    variables = "none",
  },
})
require("onedark").load()
vim.opt.signcolumn = "yes"
vim.opt.cursorline = true
vim.opt.guicursor = {
  "n-v-c-sm:block-Cursor/lCursor-blinkwait200-blinkon450-blinkoff450",
  "i-ci-ve:ver30-Cursor/lCursor-blinkwait200-blinkon450-blinkoff450",
  "r-cr-o:hor20-Cursor/lCursor-blinkwait200-blinkon450-blinkoff450",
  "t:block-TermCursor/lCursor-blinkwait200-blinkon450-blinkoff450",
}
local function highlight_cursor()
  local style = { fg = "#15171c", bg = "#f3d36a" }
  for _, name in ipairs({ "Cursor", "lCursor", "TermCursor" }) do
    vim.api.nvim_set_hl(0, name, style)
  end
end
highlight_cursor()
vim.api.nvim_create_autocmd("ColorScheme", { callback = highlight_cursor })
vim.opt.scrolloff = 8
vim.opt.wrap = false
vim.opt.splitright = true
vim.opt.splitbelow = true
vim.opt.undofile = true
vim.opt.autoread = false
vim.opt.rulerformat = '%l,%{charcol(".")} %P'
vim.opt.winbar = "%{%&buftype == '' ? '%f %m%r' : ''%}"
vim.opt.statusline = "%{%&buftype == '' ? '' : '%f '%}%h%w%m%r%=%l,%{charcol('.')} %P"

-- Keep Vim's built-in syntax files as a fallback for uncommon file variants;
-- supported source files switch to Treesitter in the FileType callback below.
vim.cmd("filetype plugin indent on")
vim.cmd("syntax enable")

require("ibl").setup({
  indent = { char = "┆" },
  scope = { enabled = false },
  exclude = { filetypes = { "NvimTree", "Outline", "help", "checkhealth", "qf" } },
})

vim.keymap.set("n", "<Esc>", "<cmd>nohlsearch<CR>", { silent = true })
vim.keymap.set("n", "<leader>p", function()
  local last_line = vim.api.nvim_buf_line_count(0)
  local target_line = vim.api.nvim_win_get_cursor(0)[1] == last_line and 1 or last_line
  vim.api.nvim_win_set_cursor(0, { target_line, 0 })
end, { desc = "Toggle between first and last line" })
vim.keymap.set("n", "<leader>w", "<cmd>write<CR>", { silent = true })
vim.keymap.set("n", "<leader>sw", function()
  vim.wo.wrap = not vim.wo.wrap
  vim.notify("wrap: " .. (vim.wo.wrap and "on" or "off"), vim.log.levels.INFO)
end, { desc = "Toggle line wrapping" })
-- Keep Ctrl-w exclusively as the Normal-mode window-command prefix.  In
-- Insert mode it otherwise deletes the previous word; command-line and
-- terminal modes may also consume it before Neovim can switch windows.
vim.keymap.set({ "i", "x", "s", "o", "c", "t" }, "<C-w>", "<Nop>", {
  silent = true,
  desc = "Disable Ctrl-w outside Normal mode",
})
vim.keymap.set("n", "<leader>cv", function()
  local path = vim.fn.expand("%:p")
  if path == "" or vim.bo.buftype ~= "" then
    vim.notify("Open a file to copy its path", vim.log.levels.WARN)
    return
  end
  vim.fn.setreg("+", path)
  vim.fn.setreg('"', path)
  vim.notify("Copied path: " .. path)
end, { desc = "Copy absolute file path" })
vim.keymap.set({ "x", "s" }, "<leader>c", '"+y', {
  silent = true, desc = "Copy selection to system clipboard",
})
vim.keymap.set("n", "<leader>q", "<cmd>quitall<CR>", { silent = true })
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "CursorHold", "CursorHoldI" }, {
  command = "checktime",
})
vim.api.nvim_create_autocmd("BufWritePre", {
  callback = function()
    local view = vim.fn.winsaveview()
    vim.cmd([[silent keepjumps keeppatterns %s/\s\+$//e]])
    vim.fn.winrestview(view)
  end,
})
vim.cmd([[
  cnoreabbrev <expr> q getcmdtype() ==# ':' && getcmdline() ==# 'q' ? 'qa' : 'q'
  cnoreabbrev <expr> qw getcmdtype() ==# ':' && getcmdline() ==# 'qw' ? 'wqa' : 'qw'
  cnoreabbrev <expr> q! getcmdtype() ==# ':' && getcmdline() ==# 'q!' ? 'qa!' : 'q!'
  cnoreabbrev <expr> qw! getcmdtype() ==# ':' && getcmdline() ==# 'qw!' ? 'wqa!' : 'qw!'
]])

require("nvim-tree").setup({
  hijack_netrw = true,
  -- Git status is refreshed explicitly below.  The built-in BufWritePost
  -- reload races with tree navigation and only preserves a line number.
  auto_reload_on_write = false,
  -- Build tools generate many directory/index events. Refresh on the explicit
  -- save/terminal events below instead of launching competing Git jobs.
  filesystem_watchers = { enable = false },
  reload_on_bufenter = false,
  sync_root_with_cwd = true,
  -- Do not let nvim-tree expand the active file automatically: that would
  -- overwrite the per-project expansion state restored below.  <leader>E
  -- remains the explicit "reveal current file" action.
  update_focused_file = { enable = false },
  view = { side = "left", width = function() return math.max(12, math.floor(vim.o.columns * 0.15)) end },
  filters = { git_ignored = false },
  git = {
    enable = true,
    show_on_dirs = true,
    show_on_open_dirs = true,
    -- Full status includes dirty submodules and can exceed 3 s under build I/O.
    -- Five timeouts permanently disable Git colours for this editor process.
    timeout = 30000,
  },
  renderer = {
    add_trailing = true,
    highlight_git = "name",
    special_files = {},
    icons = {
      show = { file = false, folder = false, folder_arrow = false, git = false },
    },
  },
  trash = { cmd = "gio trash" },
  on_attach = function(bufnr)
    local api = require("nvim-tree.api")
    api.config.mappings.default_on_attach(bufnr)
    vim.keymap.set("n", "<leader>o", api.node.open.vertical, {
      buffer = bufnr, silent = true, desc = "Open file in vertical split",
    })
    vim.keymap.set("n", "<leader>p", api.node.open.horizontal, {
      buffer = bufnr, silent = true, desc = "Open file in horizontal split",
    })
    for _, key in ipairs({ "d", "<Del>" }) do
      vim.keymap.set({ "n", "x" }, key, api.fs.trash, {
        buffer = bufnr, silent = true, desc = "Move to trash",
      })
    end
    vim.keymap.set("n", "bd", api.marks.bulk.trash, {
      buffer = bufnr, silent = true, desc = "Move bookmarked files to trash",
    })
  end,
})
local function tree_git_highlights()
  local normal = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  local colors = {
    clean = normal.fg and string.format("#%06x", normal.fg) or "#d8dee9",
    untracked = "#61afef",
    changed = "#98c379",
  }
  for _, group in ipairs({
    "NvimTreeFolderName", "NvimTreeEmptyFolderName", "NvimTreeOpenedFolderName",
    "NvimTreeSymlinkFolderName", "NvimTreeRootFolder", "NvimTreeFileName",
    "NvimTreeExecFile", "NvimTreeSymlink", "NvimTreeSpecialFile",
    "NvimTreeGitIgnoredIcon", "NvimTreeGitFileIgnoredHL", "NvimTreeGitFolderIgnoredHL",
  }) do
    vim.api.nvim_set_hl(0, group, { fg = colors.clean })
  end
  for _, group in ipairs({ "NvimTreeGitNewIcon", "NvimTreeGitFileNewHL", "NvimTreeGitFolderNewHL" }) do
    vim.api.nvim_set_hl(0, group, { fg = colors.untracked })
  end
  for _, group in ipairs({
    "NvimTreeGitDirtyIcon", "NvimTreeGitStagedIcon", "NvimTreeGitDeletedIcon",
    "NvimTreeGitRenamedIcon", "NvimTreeGitMergeIcon", "NvimTreeGitFileDirtyHL",
    "NvimTreeGitFileStagedHL", "NvimTreeGitFileDeletedHL", "NvimTreeGitFileRenamedHL",
    "NvimTreeGitFileMergeHL", "NvimTreeGitFolderDirtyHL", "NvimTreeGitFolderStagedHL",
    "NvimTreeGitFolderDeletedHL", "NvimTreeGitFolderRenamedHL", "NvimTreeGitFolderMergeHL",
  }) do
    vim.api.nvim_set_hl(0, group, { fg = colors.changed })
  end
end
tree_git_highlights()
vim.api.nvim_create_autocmd("ColorScheme", { callback = tree_git_highlights })
local tree_events = require("nvim-tree.api").events
tree_events.subscribe(tree_events.Event.TreeOpen, function()
  tree_git_highlights()
end)
local function restore_tree_cursor(path)
  local explorer = require("nvim-tree.core").get_explorer()
  if not explorer then return end
  local node = explorer:get_node_from_path(path)
  if node then explorer:focus_node_or_parent(node) end
end

-- Highlight common code annotations without requiring an extra runtime
-- plugin.  Matches are window-local so each split gets the same annotations.
local annotation_matches = {}
local annotation_groups = {
  { name = "Todo", pattern = [[\<TODO\>]], fg = "#ffcc66", bg = "#3d3420" },
  { name = "Fixme", pattern = [[\<FIXME\>]], fg = "#ff6b6b", bg = "#402326" },
  { name = "Note", pattern = [[\<NOTE\>]], fg = "#69dafa", bg = "#1d3740" },
  { name = "Hack", pattern = [[\<\%(HACK\|XXX\)\>]], fg = "#c099ff", bg = "#302842" },
  { name = "Warn", pattern = [[\<\%(WARN\|WARNING\|BUG\)\>]], fg = "#ff9e64", bg = "#422d20" },
}
for _, item in ipairs(annotation_groups) do
  vim.api.nvim_set_hl(0, item.name, { fg = item.fg, bg = item.bg, bold = true })
end
local function refresh_annotation_matches(win)
  win = win or vim.api.nvim_get_current_win()
  if not vim.api.nvim_win_is_valid(win) then return end
  for _, id in ipairs(annotation_matches[win] or {}) do
    pcall(vim.fn.matchdelete, id, win)
  end
  annotation_matches[win] = {}
  local buf = vim.api.nvim_win_get_buf(win)
  local ft = vim.bo[buf].filetype
  if ft == "NvimTree" or ft == "Outline" or ft == "qf" or vim.bo[buf].buftype ~= "" then return end
  for _, item in ipairs(annotation_groups) do
    local id = vim.fn.matchadd(item.name, item.pattern, 120, -1, { window = win })
    annotation_matches[win][#annotation_matches[win] + 1] = id
  end
end
vim.api.nvim_create_autocmd({ "BufWinEnter", "WinEnter", "FileType" }, {
  callback = function(event)
    vim.schedule(function()
      if vim.api.nvim_buf_is_valid(event.buf) then refresh_annotation_matches(event.win or vim.api.nvim_get_current_win()) end
    end)
  end,
})
vim.api.nvim_create_autocmd("WinClosed", {
  callback = function(event)
    annotation_matches[tonumber(event.match)] = nil
  end,
})
vim.schedule(function() refresh_annotation_matches() end)
-- nvim-tree updates Git status asynchronously.  Its renderer preserves the
-- cursor line, but the node occupying that line can change after a redraw.
-- Remember the node selected by the user and restore that exact path whenever
-- an asynchronous render moves the cursor to another node.
local tree_selected_path
local restoring_tree_cursor = false
local function remember_tree_cursor()
  if restoring_tree_cursor or vim.bo.filetype ~= "NvimTree" then return end
  local node = require("nvim-tree.api").tree.get_node_under_cursor()
  if node and node.absolute_path then tree_selected_path = node.absolute_path end
end
vim.api.nvim_create_autocmd("FileType", {
  pattern = "NvimTree",
  callback = function(event)
    vim.api.nvim_create_autocmd({ "CursorMoved", "BufEnter" }, {
      buffer = event.buf,
      callback = remember_tree_cursor,
    })
    vim.schedule(remember_tree_cursor)
  end,
})
tree_events.subscribe(tree_events.Event.TreeRendered, function()
  if restoring_tree_cursor or not tree_selected_path then return end
  local tree = require("nvim-tree.api")
  local current = tree.tree.get_node_under_cursor()
  if current and current.absolute_path == tree_selected_path then return end
  if not vim.uv.fs_stat(tree_selected_path) then
    tree_selected_path = current and current.absolute_path or nil
    return
  end
  restoring_tree_cursor = true
  -- Move only the cursor. find_file would expand nodes and redraw recursively.
  restore_tree_cursor(tree_selected_path)
  restoring_tree_cursor = false
end)
local tree_refresh_timer
local tree_refresh_inflight = {}
local function refresh_tree_git_status(path)
  -- Do not call nvim-tree.reload() here: it synchronously runs `git status`
  -- for every known project and blocks all input on large repositories.
  if vim.bo.filetype == "NvimTree" then return end
  if tree_refresh_timer then tree_refresh_timer:stop() end
  tree_refresh_timer = vim.defer_fn(function()
    tree_refresh_timer = nil
    if vim.bo.filetype == "NvimTree" then return end
    local tree = require("nvim-tree.api")
    if not tree.tree.is_visible() then return end

    local git = require("nvim-tree.git")
    local explorer = require("nvim-tree.core").get_explorer()
    local cwd = path and vim.fn.fnamemodify(path, ":h") or vim.fn.getcwd()
    local toplevel = git.get_toplevel(cwd)
    if not toplevel or tree_refresh_inflight[toplevel] then return end
    tree_refresh_inflight[toplevel] = true
    local refresh_path = path
      and (path == toplevel or path:sub(1, #toplevel + 1) == toplevel .. "/")
      and path or nil
    git.reload_project(toplevel, refresh_path, function()
      tree_refresh_inflight[toplevel] = nil
      if not explorer or not tree.tree.is_visible() then return end
      local project = git.get_project(toplevel) or {}
      if refresh_path then
        local node = explorer:get_node_from_path(refresh_path)
        while node do
          node:update_git_status(node.parent and node.parent:is_git_ignored() or false, project)
          node = node.parent
        end
      else
        git.reload_node_status(explorer, { [toplevel] = project })
      end
      explorer.renderer:draw()
    end)
  end, 150)
end
vim.api.nvim_create_autocmd({ "TermLeave", "TermClose" }, {
  callback = function() refresh_tree_git_status() end,
})
vim.api.nvim_create_autocmd("BufWritePost", {
  callback = function(event)
    refresh_tree_git_status(vim.api.nvim_buf_get_name(event.buf))
  end,
})
vim.api.nvim_create_autocmd("BufEnter", {
  pattern = { "*/.git/index", "*/.git/HEAD" },
  callback = function() refresh_tree_git_status() end,
})
vim.keymap.set("n", "<leader>e", "<cmd>NvimTreeToggle<CR>", { desc = "Toggle project tree" })
vim.keymap.set("n", "<leader>E", "<cmd>NvimTreeFindFile<CR>", { desc = "Reveal current file" })
vim.keymap.set("n", "<leader>ef", "<cmd>NvimTreeFocus<CR>", { desc = "Focus project tree" })

require("gitsigns").setup({
  numhl = true,
  current_line_blame = true,
  current_line_blame_opts = { delay = 600, virt_text_pos = "eol" },
  on_attach = function(bufnr)
    local gs = require("gitsigns")
    local opts = { buffer = bufnr, silent = true }
    vim.keymap.set("n", "]h", gs.next_hunk, vim.tbl_extend("force", opts, { desc = "Next Git change" }))
    vim.keymap.set("n", "[h", gs.prev_hunk, vim.tbl_extend("force", opts, { desc = "Previous Git change" }))
    vim.keymap.set("n", "<leader>gp", gs.preview_hunk, vim.tbl_extend("force", opts, { desc = "Preview Git change" }))
    vim.keymap.set("n", "<leader>gb", function() gs.blame_line({ full = true }) end,
      vim.tbl_extend("force", opts, { desc = "Show Git blame" }))
  end,
})

local function toggle_git_blame_list()
  local blame_windows = {}
  for _, winid in ipairs(vim.api.nvim_list_wins()) do
    local bufnr = vim.api.nvim_win_get_buf(winid)
    local filetype = vim.bo[bufnr].filetype
    local name = vim.api.nvim_buf_get_name(bufnr)
    if filetype == "fugitiveblame" or name:match("^fugitiveblame://") then
      table.insert(blame_windows, winid)
    end
  end

  if #blame_windows > 0 then
    for _, winid in ipairs(blame_windows) do
      if vim.api.nvim_win_is_valid(winid) then
        pcall(vim.api.nvim_win_close, winid, true)
      end
    end
    return
  end

  local ok, err = pcall(vim.cmd, "Git blame")
  if not ok then
    vim.notify("Git blame 打开失败：" .. tostring(err), vim.log.levels.ERROR)
  end
end
vim.keymap.set("n", "<leader>l", toggle_git_blame_list, { desc = "Toggle Git blame list" })

vim.g.project_history_no_data_notified = 1
require("project").setup({
  patterns = {
    ".git", "flake.nix", "shell.nix", "vim.nix", "Cargo.toml",
    "package.json", "pyproject.toml", "build.sbt", "build.sc", "pom.xml", "go.mod",
  },
  silent_chdir = true,
})

local fzf = require("fzf-lua")
fzf.setup({
  "default",
  file_icons = false,
  color_icons = false,
  fzf_opts = { ["--ignore-case"] = true },
  grep = { rg_opts = "--column --line-number --no-heading --color=always --ignore-case --max-columns=4096 -e" },
})
local function fzf_bottom_window()
  return { winopts = { split = "botright new" } }
end
vim.keymap.set("n", "<leader>f", function()
  fzf.files(fzf_bottom_window())
end, { desc = "Find project file in bottom window" })
vim.keymap.set("n", "<leader>g", function()
  fzf.live_grep(fzf_bottom_window())
end, { desc = "Search project text, respecting ignore files" })
vim.keymap.set("n", "<leader>gg", function()
  fzf.live_grep(vim.tbl_extend("force", fzf_bottom_window(), {
    hidden = true,
    no_ignore = true,
    rg_opts = "--column --line-number --no-heading --color=always --ignore-case --max-columns=4096 -g '!.git' -e",
  }))
end, { desc = "Search all project text, including ignored files" })
vim.keymap.set("n", "<leader>b", "<cmd>FzfLua buffers<CR>", { desc = "Find open buffer" })
vim.keymap.set("n", "<leader>fc", function()
  local ignore = vim.g.fzf_ignore_case ~= false
  vim.g.fzf_ignore_case = not ignore
  fzf.setup({ fzf_opts = { ["--ignore-case"] = vim.g.fzf_ignore_case } })
  vim.notify("fzf: " .. (vim.g.fzf_ignore_case and "ignore case" or "smart case"))
end, { desc = "Toggle fzf case mode" })

-- Render the current Markdown document in the system browser.  The Nix
-- package already contains its Node dependencies, so it does not read or
-- install anything from an external Neovim configuration.
vim.g.mkdp_auto_start = 0
vim.g.mkdp_auto_close = 1
vim.g.mkdp_refresh_slow = 0
vim.g.mkdp_command_for_global = 0
vim.g.mkdp_open_to_the_world = 0
vim.g.mkdp_open_ip = "127.0.0.1"
vim.g.mkdp_page_title = "${name} - Markdown Preview"
require("nixconfig.markdown").setup()
vim.api.nvim_create_autocmd("FileType", {
  pattern = "markdown",
  callback = function(event)
    vim.keymap.set("n", "<leader>mp", "<cmd>MarkdownPreviewToggle<CR>", {
      buffer = event.buf,
      silent = true,
      desc = "Toggle Markdown browser preview",
    })
  end,
})

local outline = require("outline")
outline.setup({
  providers = {
    priority = (function()
      local priority = vim.deepcopy(require("outline.config").defaults.providers.priority)
      table.insert(priority, "treesitter")
      return priority
    end)(),
  },
  outline_window = {
    position = "right",
    relative_width = true,
    width = 15,
    focus_on_open = false,
    auto_close = false,
    auto_jump = false,
  },
  guides = { enabled = true, markers = { bottom = "`", middle = "+", vertical = "|", horizontal = "-" } },
  symbols = {
    icon_fetcher = function(kind)
      local labels = {
        Class = "C", Interface = "I", Struct = "S", Enum = "E", EnumMember = "e",
        Method = "m", StaticMethod = "m", Function = "f", Constructor = "c",
        Field = "v", Property = "p", Variable = "v", Constant = "k",
        Module = "M", Namespace = "N", Package = "P", File = "F",
        String = "T", Object = "O", TypeAlias = "T", Macro = "#",
      }
      return "[" .. (labels[kind] or ".") .. "]"
    end,
  },
  symbol_folding = { autofold_depth = 2, markers = { ">", "v" } },
  keymaps = { close = {} },
})
vim.keymap.set("n", "<leader>r", function()
  if not outline.is_open() and vim.bo.buftype ~= "" then
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      local buf = vim.api.nvim_win_get_buf(win)
      if vim.bo[buf].buftype == "" then
        vim.api.nvim_set_current_win(win)
        break
      end
    end
  end
  outline.toggle({ focus_outline = false })
end, { desc = "Toggle document outline" })
vim.keymap.set("n", "<leader>o", outline.focus_toggle, { desc = "Focus outline or code" })
vim.keymap.set("n", "<leader>of", function()
  outline.open({ focus_outline = true })
end, { desc = "Focus document outline" })
vim.keymap.set("n", "<leader>oc", outline.focus_code, { desc = "Focus code" })

vim.filetype.add({
  extension = {
    cc = "cpp", cp = "cpp", cxx = "cpp", cplusplus = "cpp",
    hh = "cpp", hpp = "cpp", hxx = "cpp", inl = "cpp", ipp = "cpp", tpp = "cpp",
    scala = "scala", sbt = "scala", sc = "scala",
    mk = "make", mak = "make",
    v = "verilog", sv = "verilog", svh = "verilog",
  },
  filename = {
    ["Makefile"] = "make",
    ["GNUmakefile"] = "make",
    ["build.sbt"] = "scala",
    ["build.sc"] = "scala",
  },
  pattern = {
    [".*[Mm]akefile.*"] = "make",
  },
})

require("toggleterm").setup({ direction = "float", float_opts = { border = "rounded" } })
vim.keymap.set("n", "<leader>tt", "<cmd>ToggleTerm<CR>", { desc = "Toggle terminal" })
vim.keymap.set("t", "<C-]>", [[<C-\><C-n>]], { desc = "Leave outer terminal mode" })
vim.api.nvim_create_user_command("Shell", function()
  vim.cmd("botright 12new")
  local win = vim.api.nvim_get_current_win()
  vim.cmd("terminal")
  vim.api.nvim_create_autocmd("TermClose", {
    buffer = vim.api.nvim_get_current_buf(),
    once = true,
    callback = function()
      vim.schedule(function()
        if vim.api.nvim_win_is_valid(win) then
          vim.api.nvim_win_close(win, true)
        end
      end)
    end,
  })
  vim.cmd("startinsert")
end, { desc = "Open interactive shell split" })
vim.cmd([[
  cnoreabbrev <expr> shell getcmdtype() ==# ':' && getcmdline() ==# 'shell' ? 'Shell' : 'shell'
]])

local function language_semantic_highlights()
  -- OneDark intentionally keeps identifiers subdued. Use a higher-contrast
  -- code palette so Scala/Chisel keywords such as `val` and `class`, types,
  -- calls, members and literals are immediately distinguishable.
  local captures = {
    comment = { fg = "#727169", italic = true },
    keyword = { fg = "#ff7ab2", bold = true },
    ["keyword.type"] = { fg = "#c099ff", bold = true },
    ["keyword.function"] = { fg = "#c099ff", bold = true },
    ["keyword.import"] = { fg = "#82aaff" },
    ["keyword.modifier"] = { fg = "#ff7ab2" },
    ["keyword.operator"] = { fg = "#ff7ab2" },
    ["keyword.conditional"] = { fg = "#ff7ab2" },
    ["keyword.repeat"] = { fg = "#ff7ab2" },
    type = { fg = "#5de4c7" },
    ["type.builtin"] = { fg = "#5de4c7" },
    module = { fg = "#82aaff" },
    ["function"] = { fg = "#ffd866" },
    ["function.call"] = { fg = "#ffd866" },
    ["function.method"] = { fg = "#ffd866" },
    ["function.method.call"] = { fg = "#ffd866" },
    constructor = { fg = "#ffd866" },
    variable = { fg = "#d7dae0" },
    ["variable.parameter"] = { fg = "#f5bde6" },
    ["variable.member"] = { fg = "#7dcfff" },
    property = { fg = "#7dcfff" },
    string = { fg = "#a9dc76" },
    character = { fg = "#a9dc76" },
    number = { fg = "#ff9e64" },
    ["number.float"] = { fg = "#ff9e64" },
    boolean = { fg = "#ff9e64" },
    constant = { fg = "#ff9e64" },
    ["constant.builtin"] = { fg = "#ff9e64" },
    operator = { fg = "#89ddff" },
    attribute = { fg = "#f5bde6" },
  }
  local languages = {
    "bash", "c", "cpp", "c_sharp", "css", "go", "html", "java",
    "javascript", "json", "lua", "make", "markdown", "nix", "php",
    "python", "ruby", "rust", "scala", "systemverilog", "toml", "tsx",
    "typescript", "yaml", "zig",
  }
  for capture, style in pairs(captures) do
    vim.api.nvim_set_hl(0, "@" .. capture, style)
    for _, lang in ipairs(languages) do
      vim.api.nvim_set_hl(0, "@" .. capture .. "." .. lang, style)
    end
  end

  for _, lang in ipairs(languages) do
    for kind, capture in pairs({
      namespace = "module", type = "type", class = "type", enum = "type",
      interface = "type", struct = "type", typeParameter = "type",
      variable = "variable", parameter = "variable.parameter", property = "variable.member",
      enumMember = "constant", function_ = "function", method = "function.method",
      macro = "attribute", keyword = "keyword", comment = "comment",
      string = "string", number = "number", operator = "operator",
      decorator = "attribute",
    }) do
      local name = kind == "function_" and "function" or kind
      vim.api.nvim_set_hl(0, "@lsp.type." .. name .. "." .. lang, { link = "@" .. capture .. "." .. lang })
    end
  end
end
language_semantic_highlights()
vim.api.nvim_create_autocmd("ColorScheme", { callback = language_semantic_highlights })

local four_space_filetypes = {
  bash = true, c = true, cpp = true, c_sharp = true, cuda = true, go = true,
  java = true, javascript = true, javascriptreact = true, lua = true, nix = true,
  objc = true, objcpp = true, php = true, python = true, ruby = true, rust = true,
  scala = true, sh = true, systemverilog = true, typescript = true,
  typescriptreact = true, verilog = true, vim = true, zig = true,
}

vim.api.nvim_create_autocmd("FileType", {
  callback = function(event)
    local filetype = vim.bo[event.buf].filetype
    if filetype == "make" then
      -- GNU Make recipes require a literal tab as their first character.
      vim.bo[event.buf].expandtab = false
      vim.bo[event.buf].shiftwidth = 8
      vim.bo[event.buf].tabstop = 8
      vim.bo[event.buf].softtabstop = 0
    elseif four_space_filetypes[filetype] then
      vim.bo[event.buf].expandtab = true
      vim.bo[event.buf].shiftwidth = 4
      vim.bo[event.buf].tabstop = 4
      vim.bo[event.buf].softtabstop = 4
    else
      vim.bo[event.buf].expandtab = true
      vim.bo[event.buf].shiftwidth = 2
      vim.bo[event.buf].tabstop = 2
      vim.bo[event.buf].softtabstop = 2
    end
    if filetype == "verilog" then
      vim.treesitter.language.register("systemverilog", "verilog")
    end
    local lang = vim.treesitter.language.get_lang(filetype)
    if lang and pcall(vim.treesitter.language.add, lang) then
      pcall(vim.treesitter.start, event.buf, lang)
    end
  end,
})

require("treesitter-context").setup({
  mode = "topline",
  multiwindow = true,
  max_lines = 3,
  multiline_threshold = 1,
  on_attach = function(buf) return vim.bo[buf].buftype == "" end,
})

require("nixconfig.lsp")(fzf, fzf_bottom_window)

require("snacks").setup({
  image = {
    enabled = true,
    convert = {
      notify = true,
      mermaid = function()
        local theme = vim.o.background == "light" and "neo" or "neo-dark"
        return { "-i", "{src}", "-o", "{file}", "-b", "transparent", "-t", theme, "-s", "{scale}" }
      end,
    },
    doc = {
      enabled = true, inline = false, float = false,
      relative = "win", row = 1, col = 1,
      max_width = 80, max_height = 30,
    },
  },
})
local function size_image_preview()
  if vim.bo.buftype ~= "" then return end
  local win = vim.api.nvim_get_current_win()
  Snacks.image.config.doc.max_width = math.max(1, vim.api.nvim_win_get_width(win) - 12)
  Snacks.image.config.doc.max_height = math.max(1, vim.api.nvim_win_get_height(win) - 8)
end
vim.api.nvim_create_autocmd({ "BufEnter", "WinEnter", "WinResized", "VimResized" }, {
  callback = size_image_preview,
})
size_image_preview()
local manual_image_preview = false
local image_doc = Snacks.image.doc
local open_image_hover = image_doc.hover
local close_image_hover = image_doc.hover_close
image_doc.hover = function()
  if manual_image_preview then open_image_hover() end
end
local function toggle_document_image(kind)
  if manual_image_preview then
    manual_image_preview = false
    close_image_hover()
    return
  end
  local buf = vim.api.nvim_get_current_buf()
  local cursor = vim.api.nvim_win_get_cursor(0)
  Snacks.image.doc.find(buf, function(images)
    for _, image in ipairs(images) do
      local range = image.range
      local under_cursor = range and (
        (range[1] == range[3] and cursor[1] == range[1]
          and cursor[2] >= range[2] and cursor[2] <= range[4])
        or (range[1] ~= range[3] and cursor[1] >= range[1] and cursor[1] <= range[3])
      )
      if under_cursor and (kind ~= "mermaid" or image.type == "chart") then
        size_image_preview()
        manual_image_preview = true
        image_doc.hover()
        return
      end
    end
    vim.notify(kind == "mermaid" and "光标不在 Mermaid 代码块内" or "光标位置没有可预览的图片或图表", vim.log.levels.INFO)
  end)
end
vim.keymap.set("n", "<leader>i", function() toggle_document_image("any") end,
  { desc = "Toggle image or Mermaid preview" })
vim.keymap.set("n", "<leader>mm", function() toggle_document_image("mermaid") end,
  { desc = "Toggle Mermaid preview in current window" })

local personal_help_win
local function show_personal_help()
  if personal_help_win and vim.api.nvim_win_is_valid(personal_help_win) then
    vim.api.nvim_win_close(personal_help_win, true)
    personal_help_win = nil
    return
  end
  local path = vim.fn.expand("~/work/NixConfig/usr/vim/help.md")
  if vim.fn.filereadable(path) == 0 then
    vim.notify("Help file not found: " .. path, vim.log.levels.WARN)
    return
  end
  local lines = vim.fn.readfile(path)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].filetype = "markdown"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].modifiable = false
  local max_line = 40
  for _, line in ipairs(lines) do max_line = math.max(max_line, vim.fn.strdisplaywidth(line) + 2) end
  local width = math.min(math.max(max_line, 40), math.floor(vim.o.columns * 0.8))
  local height = math.min(math.max(#lines, 8), math.floor(vim.o.lines * 0.75))
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor", style = "minimal", border = "rounded",
    row = math.floor((vim.o.lines - height) / 2 - 1),
    col = math.floor((vim.o.columns - width) / 2), width = width, height = height,
  })
  personal_help_win = win
  vim.wo[win].wrap = true
  vim.wo[win].conceallevel = 2
  for _, key in ipairs({ "q", "<Esc>" }) do
    vim.keymap.set("n", key, "<cmd>close<CR>", { buffer = buf, silent = true })
  end
  vim.keymap.set("n", "<leader>h", show_personal_help, {
    buffer = buf, silent = true, desc = "Close personal Vim help",
  })
  vim.api.nvim_create_autocmd("WinClosed", {
    pattern = tostring(win), once = true,
    callback = function() personal_help_win = nil end,
  })
end
vim.keymap.set("n", "<leader>h", show_personal_help, { desc = "Toggle personal Vim help" })

require("nixconfig.session")(startup_arg_path, outline)
require("nixconfig.layout").setup()
