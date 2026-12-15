-- 按项目保存与恢复窗口布局、树展开状态和光标位置。
return function(startup_arg_path, outline)
  local layout_sizes = require("nixconfig.layout")
  local session_dir = vim.env.NVIM_NIX_SESSION_DIR or vim.fn.expand("~/.local/state/nvim-nix/sessions")
  local last_code_file
  local project_markers = {
    ".git", "flake.nix", "shell.nix", "vim.nix", "Cargo.toml", "package.json",
    "pyproject.toml", "build.sbt", "build.sc", "pom.xml", "go.mod",
  }

  local function project_file(path, root)
    return type(path) == "string" and path:sub(1, #root + 1) == root .. "/"
      and not path:find("/%.git/", 1, false) and vim.fn.filereadable(path) == 1
  end

  local function session_path(root)
    return session_dir .. "/" .. vim.fn.sha256(root) .. ".json"
  end

  local function project_root_for(path)
    local dir = type(path) == "string" and path ~= "" and path or vim.fn.getcwd()
    if vim.fn.isdirectory(dir) == 0 then dir = vim.fn.fnamemodify(dir, ":h") end
    dir = vim.fs.normalize(vim.fn.resolve(dir))
    -- A directory argument is an explicit workspace, even without markers.
    if path ~= "" and vim.fn.isdirectory(path) == 1 then return dir end
    local fallback = dir
    while dir ~= "/" and dir ~= "." do
      for _, marker in ipairs(project_markers) do
        if vim.fn.filereadable(dir .. "/" .. marker) == 1
          or vim.fn.isdirectory(dir .. "/" .. marker) == 1 then
          return dir
        end
      end
      dir = vim.fn.fnamemodify(dir, ":h")
    end
    return fallback
  end

  -- A Neovim process represents one project session.  Keep this root fixed:
  -- opening the personal help file or another file outside the project must not
  -- overwrite the session belonging to the project that was originally opened.
  local session_root = project_root_for(startup_arg_path)
  if project_file(startup_arg_path, session_root) then last_code_file = startup_arg_path end

  local function expanded_tree_dirs(node, result)
    for _, child in ipairs(node.nodes or {}) do
      if child.nodes and child.open then
        result[#result + 1] = child.absolute_path
        expanded_tree_dirs(child, result)
      end
    end
  end

  local function window_view(win)
    if not win or win == 0 or not vim.api.nvim_win_is_valid(win) then return nil end
    return vim.api.nvim_win_call(win, vim.fn.winsaveview)
  end

  local function restore_window_view(win, view)
    if not win or win == 0 or type(view) ~= "table" then return end
    pcall(vim.api.nvim_win_call, win, function() vim.fn.winrestview(view) end)
  end

  -- Store only normal project-file windows.  Plugin sidebars are restored by
  -- their own APIs below, while transient terminal/fzf/help windows are omitted.
  local function capture_code_layout(layout, root, windows, win_to_id)
    if type(layout) ~= "table" then return nil end
    if layout[1] == "leaf" then
      local win = layout[2]
      if not win or not vim.api.nvim_win_is_valid(win) then return nil end
      local buf = vim.api.nvim_win_get_buf(win)
      local file = vim.api.nvim_buf_get_name(buf)
      if vim.bo[buf].buftype ~= "" or not project_file(file, root) then return nil end
      local id = #windows + 1
      windows[id] = {
        id = id,
        file = file,
        cursor = vim.api.nvim_win_get_cursor(win),
        view = window_view(win),
      }
      win_to_id[win] = id
      return { kind = "leaf", id = id }
    end

    if layout[1] ~= "row" and layout[1] ~= "col" then return nil end
    local children = {}
    for _, child in ipairs(layout[2] or {}) do
      local saved = capture_code_layout(child, root, windows, win_to_id)
      if saved then children[#children + 1] = saved end
    end
    if #children == 0 then return nil end
    if #children == 1 then return children[1] end
    return { kind = layout[1], children = children }
  end

  local function restore_code_layout(layout, windows, root, target_win, restored)
    if type(layout) ~= "table" or not vim.api.nvim_win_is_valid(target_win) then return end
    if layout.kind == "leaf" then
      local saved = windows and windows[layout.id]
      if not saved or not project_file(saved.file, root) then return end
      vim.api.nvim_set_current_win(target_win)
      vim.cmd("silent edit " .. vim.fn.fnameescape(saved.file))
      restored[layout.id] = target_win
      return
    end

    if (layout.kind ~= "row" and layout.kind ~= "col") or type(layout.children) ~= "table" then return end
    local child_wins = { target_win }
    -- Create every sibling before recursively splitting any child, otherwise a
    -- nested first child would cause later siblings to be inserted inside it.
    for index = 2, #layout.children do
      vim.api.nvim_set_current_win(child_wins[index - 1])
      vim.cmd(layout.kind == "row" and "rightbelow vsplit" or "rightbelow split")
      child_wins[index] = vim.api.nvim_get_current_win()
    end
    for index, child in ipairs(layout.children) do
      restore_code_layout(child, windows, root, child_wins[index], restored)
    end
  end

  vim.api.nvim_create_autocmd("BufEnter", {
    callback = function(event)
      -- Opening a directory lets nvim-tree replace and wipe Neovim's temporary
      -- directory buffer.  A queued BufEnter callback can therefore receive a
      -- buffer number which is already invalid by the time this function runs.
      if not event.buf or not vim.api.nvim_buf_is_valid(event.buf) then return end
      if vim.bo[event.buf].buftype == "" and vim.bo[event.buf].filetype ~= "gitcommit" then
        local name = vim.api.nvim_buf_get_name(event.buf)
        if project_file(name, session_root) then last_code_file = name end
      end
    end,
  })

  vim.api.nvim_create_autocmd("VimLeavePre", {
    callback = function()
      local root = session_root
      local files, seen = {}, {}
      for _, buf in ipairs(vim.api.nvim_list_bufs()) do
        local path = vim.api.nvim_buf_get_name(buf)
        if vim.bo[buf].buflisted and project_file(path, root) and not seen[path] then
          files[#files + 1] = path
          seen[path] = true
        end
      end
      local active = project_file(last_code_file, root) and last_code_file or files[1]
      if not active then return end
      local cursor = { 1, 0 }
      for _, win in ipairs(vim.api.nvim_list_wins()) do
        if vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(win)) == active then
          cursor = vim.api.nvim_win_get_cursor(win)
          break
        end
      end
      local tree = require("nvim-tree.api")
      local dirs = {}
      local nodes = tree.tree.get_nodes()
      if nodes then expanded_tree_dirs(nodes, dirs) end
      local tree_win = tree.tree.winid()
      local code_win = active and vim.fn.bufwinid(active) or -1
      local outline_win
      for _, win in ipairs(vim.api.nvim_list_wins()) do
        if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "Outline" then
          outline_win = win
          break
        end
      end
      local current_win = vim.api.nvim_get_current_win()
      local code_windows, win_to_id = {}, {}
      local code_layout = capture_code_layout(vim.fn.winlayout(), root, code_windows, win_to_id)
      local state = {
        root = root, files = files, active = active, cursor = cursor,
        tree_open = tree.tree.is_visible(), outline_open = outline.is_open(),
        tree_root = nodes and nodes.absolute_path or root, tree_dirs = dirs,
        code_view = window_view(code_win), tree_view = window_view(tree_win),
        outline_view = window_view(outline_win),
        code_layout = code_layout, code_windows = code_windows,
        active_code_id = win_to_id[code_win], focus_code_id = win_to_id[current_win],
        -- Count splits like layout.capture(); context floats are not restored windows.
        window_count = vim.fn.winnr("$"), window_geometry = layout_sizes.capture(),
        focus = current_win == tree_win and "tree"
          or current_win == outline_win and "outline" or "code",
      }
      vim.fn.mkdir(session_dir, "p")
      local path = session_path(root)
      local temp = path .. "." .. vim.fn.getpid() .. ".tmp"
      if vim.fn.writefile({ vim.json.encode(state) }, temp) == 0 then
        vim.uv.fs_rename(temp, path)
      end
    end,
  })

  -- Restore the project after startup, before normal user input begins. The Nix
  -- wrapper may finish VimEnter before this file reaches its session section, so
  -- handle both an already-entered editor and the conventional startup order.
  local function restore_project_session()
    -- nvim-tree also handles directory arguments during VimEnter. Run after all
    -- handlers in the current event have completed, but before normal user
    -- interaction; this avoids both directory re-hijacking and delayed jumps.
    vim.schedule(function()
    local arg_path = startup_arg_path
    if arg_path ~= "" and vim.fn.fnamemodify(arg_path, ":p"):find("/%.git/", 1, false) then
      return
    end
    local root = session_root
    if vim.fn.getcwd() ~= root then
      vim.cmd("cd " .. vim.fn.fnameescape(root))
    end
    local path = session_path(root)
    if vim.fn.filereadable(path) == 0 then return end
    local ok, state = pcall(vim.json.decode, table.concat(vim.fn.readfile(path), "\n"))
    if not ok or type(state) ~= "table" or state.root ~= root then return end
    local explicit_file = arg_path ~= "" and vim.fn.isdirectory(arg_path) == 0
    for _, file in ipairs(state.files or {}) do
      if project_file(file, root) then
        vim.cmd("badd " .. vim.fn.fnameescape(file))
      end
    end
    local restored_code_windows = {}
    if not explicit_file and type(state.code_layout) == "table" and type(state.code_windows) == "table" then
      -- Opening `vim <directory>` lets nvim-tree hijack Neovim's only startup
      -- window. Never reuse that sidebar as the target for normal file buffers:
      -- create a real code window first, then rebuild the saved code layout.
      if vim.bo.filetype == "NvimTree" then
        vim.cmd("rightbelow vnew")
      end
      pcall(vim.cmd, "silent! only")
      restore_code_layout(state.code_layout, state.code_windows, root,
        vim.api.nvim_get_current_win(), restored_code_windows)
    elseif project_file(state.active, root) then
      if not explicit_file then vim.cmd("edit " .. vim.fn.fnameescape(state.active)) end
      if vim.api.nvim_buf_get_name(0) == state.active and type(state.cursor) == "table" then
        pcall(vim.api.nvim_win_set_cursor, 0, state.cursor)
      end
    end
    local active_code_win = restored_code_windows[state.active_code_id or state.focus_code_id]
      or vim.fn.bufwinid(state.active or "")
    if active_code_win and active_code_win > 0 and vim.api.nvim_win_is_valid(active_code_win) then
      vim.api.nvim_set_current_win(active_code_win)
    end
    -- A directory argument explicitly means "open this project"; keep its tree
    -- visible even if an older session was saved while the restore bug was
    -- closing the sidebar. Plain `vim` still follows the saved tree state.
    local directory_start = arg_path ~= "" and vim.fn.isdirectory(arg_path) == 1
    if state.tree_open or directory_start then
      local tree = require("nvim-tree.api")
      local tree_root = vim.fn.isdirectory(state.tree_root or "") == 1 and state.tree_root or root
      tree.tree.open({ path = tree_root })
      vim.cmd("wincmd p")
      -- nvim-tree may automatically reveal the active buffer on startup. Reset
      -- that transient expansion, then replay exactly the saved directory list.
      if tree.tree.is_visible() then
        local expanded = {}
        for _, dir in ipairs(state.tree_dirs or {}) do expanded[dir] = true end
        tree.tree.collapse_all()
        tree.tree.expand_all(nil, { expand_until = function(_, node)
          return expanded[node.absolute_path] == true
        end })
      end
    end
    if state.outline_open then outline.open({ focus_outline = false }) end
    local tree_win = require("nvim-tree.api").tree.winid()
    local code_win = restored_code_windows[state.active_code_id or state.focus_code_id]
      or vim.fn.bufwinid(state.active or "")
    local outline_win
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "Outline" then
        outline_win = win
        break
      end
    end
    if vim.fn.winnr("$") == tonumber(state.window_count) then
      layout_sizes.apply(state.window_geometry or layout_sizes.from_legacy(state.winrestcmd))
    end
    if type(state.code_windows) == "table" then
      for id, saved in ipairs(state.code_windows) do
        restore_window_view(restored_code_windows[id], saved.view)
      end
    else
      restore_window_view(code_win, state.code_view)
    end
    restore_window_view(tree_win, state.tree_view)
    restore_window_view(outline_win, state.outline_view)
    local focus_win = state.focus == "tree" and tree_win
      or state.focus == "outline" and outline_win
      or restored_code_windows[state.focus_code_id or state.active_code_id] or code_win
    if focus_win and focus_win > 0 and vim.api.nvim_win_is_valid(focus_win) then
      vim.api.nvim_set_current_win(focus_win)
    end
    end)
  end

  -- This config reaches the session section while a directory explorer's
  -- VimEnter handler is already running. A newly registered VimEnter callback
  -- would miss that same event, so restore on the next event-loop turn directly.
  restore_project_session()
end
