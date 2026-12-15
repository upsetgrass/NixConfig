-- LSP、补全与 Metals/Mill 构建接入。
return function(fzf, fzf_bottom_window)
  require("blink.cmp").setup({
    keymap = {
      preset = "none",
      ["<Up>"] = { "select_prev", "fallback" },
      ["<Down>"] = { "select_next", "fallback" },
      ["<Tab>"] = { "accept", "fallback" },
      ["<C-Space>"] = { "show", "fallback" },
      ["<C-e>"] = { "hide", "fallback" },
    },
    completion = { list = { selection = { preselect = false } } },
    sources = { default = { "lsp", "path", "buffer" } },
    fuzzy = { implementation = "lua" },
  })

  vim.lsp.config("*", { capabilities = require("blink.cmp").get_lsp_capabilities() })
  vim.lsp.config("clangd", {
    cmd = { vim.fn.exepath("clangd"), "--background-index", "--clang-tidy" },
  })
  vim.lsp.config("lua_ls", {
    cmd = { vim.fn.exepath("lua-language-server") },
    settings = { Lua = { telemetry = { enable = false } } },
    on_init = function(client)
      local root = client.root_dir
      if root and (vim.uv.fs_stat(root .. "/.luarc.json") or vim.uv.fs_stat(root .. "/.luarc.jsonc")) then
        return
      end
      if root == vim.fn.expand("~/work/NixConfig/usr/vim") then
        client.config.settings.Lua = vim.tbl_deep_extend("force", client.config.settings.Lua, {
          runtime = { version = "LuaJIT" },
          workspace = { library = { vim.env.VIMRUNTIME }, checkThirdParty = false },
          diagnostics = { globals = { "vim", "Snacks" } },
        })
      end
    end,
  })
  local metals = require("metals")
  local metals_base_config = metals.bare_config()
  metals_base_config.capabilities = require("blink.cmp").get_lsp_capabilities()
  metals_base_config.init_options.statusBarProvider = "off"
  metals_base_config.init_options.bspStatusBarProvider = "off"
  metals_base_config.settings = {
    useGlobalExecutable = true,
    automaticImportBuild = "initial",
    enableBestEffort = true,
    fallbackScalaVersion = "2.13.18",
    showImplicitArguments = true,
    showImplicitConversionsAndClasses = true,
    showInferredType = true,
    superMethodLensesEnabled = true,
  }
  metals_base_config.root_patterns = {
    "build.sc", "build.mill", "build.sbt", "pom.xml",
    "settings.gradle", "settings.gradle.kts", "build.gradle", "build.gradle.kts",
    ".bsp", ".git",
  }
  metals_base_config.find_root_dir_max_project_nesting = 8

  local function mill_bloop_needs_import(root)
    local build_time = 0
    for _, name in ipairs({ "build.sc", "build.mill", ".mill-version" }) do
      local stat = vim.uv.fs_stat(root .. "/" .. name)
      if stat then build_time = math.max(build_time, stat.mtime.sec) end
    end
    local newest_config = 0
    for _, path in ipairs(vim.fn.glob(root .. "/.bloop/*.json", false, true)) do
      if vim.fn.fnamemodify(path, ":t") ~= "bloop.settings.json" then
        local stat = vim.uv.fs_stat(path)
        if stat then newest_config = math.max(newest_config, stat.mtime.sec) end
      end
    end
    return newest_config == 0 or build_time > newest_config
  end

  local function metals_project_config(bufnr)
    local config = vim.deepcopy(metals_base_config)
    local root = vim.fs.root(bufnr, config.root_patterns)
    if not root then
      return config
    end

    -- Pin the exact workspace root. This avoids a nested Scala source being
    -- attached to an unrelated parent repository or a stale Metals workspace.
    config.settings.customProjectRoot = root
    if vim.uv.fs_stat(root .. "/build.sc") or vim.uv.fs_stat(root .. "/build.mill") then
      config.settings.targetBuildTool = "mill"
      config.settings.defaultBspToBuildTool = false
      config.settings.automaticImportBuild = "off"
      local bsp_config = root .. "/.bsp/mill-bsp.json"
      if vim.fn.filereadable(bsp_config) == 1 then
        local ok, bsp = pcall(vim.json.decode, table.concat(vim.fn.readfile(bsp_config), "\n"))
        local executable = ok and type(bsp) == "table" and type(bsp.argv) == "table" and bsp.argv[1]
        -- Nix's .mill-wrapped has no shebang; use the same package's launcher.
        if type(executable) == "string" then
          executable = executable:gsub("/%.mill%-wrapped$", "/mill")
        end
        if type(executable) == "string" and vim.fn.executable(executable) == 1 then
          config.settings.millScript = executable
        end
      end
      if not config.settings.millScript and vim.fn.executable(root .. "/mill") == 1 then
        config.settings.millScript = root .. "/mill"
      end
    elseif vim.uv.fs_stat(root .. "/build.sbt") then
      config.settings.targetBuildTool = "sbt"
    elseif vim.uv.fs_stat(root .. "/pom.xml") then
      config.settings.targetBuildTool = "maven"
    elseif vim.uv.fs_stat(root .. "/settings.gradle")
        or vim.uv.fs_stat(root .. "/settings.gradle.kts")
        or vim.uv.fs_stat(root .. "/build.gradle")
        or vim.uv.fs_stat(root .. "/build.gradle.kts") then
      config.settings.targetBuildTool = "gradle"
    end
    return config
  end

  local mill_import_jobs = {}
  local function attach_metals(bufnr)
    if not vim.api.nvim_buf_is_valid(bufnr) or not vim.api.nvim_buf_is_loaded(bufnr) then return end
    vim.api.nvim_buf_call(bufnr, function()
      metals.initialize_or_attach(metals_project_config(bufnr))
    end)
  end

  local function start_metals(bufnr)
    bufnr = bufnr or vim.api.nvim_get_current_buf()
    if not vim.api.nvim_buf_is_valid(bufnr) or not vim.api.nvim_buf_is_loaded(bufnr) then
      return
    end
    local config = metals_project_config(bufnr)
    local root = config.settings.customProjectRoot
    if config.settings.targetBuildTool ~= "mill" or not root then
      attach_metals(bufnr)
      return
    end
    if mill_import_jobs[root] then
      mill_import_jobs[root][bufnr] = true
      return
    end
    if not mill_bloop_needs_import(root) then
      attach_metals(bufnr)
      return
    end

    local mill = config.settings.millScript or vim.fn.exepath("mill")
    if mill == "" then
      vim.notify("Metals: Mill executable not found for " .. root, vim.log.levels.ERROR)
      return
    end
    mill_import_jobs[root] = { [bufnr] = true }
    vim.notify("Metals: exporting Mill build to Bloop before LSP startup", vim.log.levels.INFO)
    local started, err = pcall(vim.system, { mill, "--import", "ivy:com.lihaoyi::mill-contrib-bloop:",
      "mill.contrib.bloop.Bloop/install" }, { cwd = root, text = true }, function(result)
      vim.schedule(function()
        local buffers = mill_import_jobs[root] or {}
        mill_import_jobs[root] = nil
        if result.code ~= 0 then
          local detail = (result.stderr or result.stdout or ""):sub(-1200)
          vim.notify("Metals: Mill Bloop export failed: " .. detail, vim.log.levels.ERROR)
          return
        end
        for pending_buf in pairs(buffers) do attach_metals(pending_buf) end
      end)
    end)
    if not started then
      -- A spawn error never runs the callback; don't leave later buffers queued.
      mill_import_jobs[root] = nil
      vim.notify("Metals: cannot start " .. mill .. ": " .. tostring(err), vim.log.levels.ERROR)
    end
  end

  local metals_group = vim.api.nvim_create_augroup("nvim_metals", { clear = true })
  vim.api.nvim_create_autocmd("FileType", {
    group = metals_group,
    pattern = { "scala", "sbt", "java" },
    callback = function(event)
      start_metals(event.buf)
    end,
  })

  -- Session restore can create a Scala buffer before all restoration callbacks
  -- settle. Re-check loaded buffers once so every restored Scala window attaches.
  vim.schedule(function()
    for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_loaded(bufnr) then
        local filetype = vim.bo[bufnr].filetype
        if filetype == "scala" or filetype == "sbt" or filetype == "java" then
          start_metals(bufnr)
        end
      end
    end
  end)
  if vim.fn.exists(":LspInfo") == 0 then
    vim.api.nvim_create_user_command("LspInfo", function()
      vim.cmd("checkhealth vim.lsp")
    end, { desc = "Show LSP health and attached clients" })
  end
  vim.api.nvim_create_user_command("MetalsLog", function()
    local client = vim.lsp.get_clients({ bufnr = 0, name = "metals" })[1]
    local root = client and client.root_dir
      or vim.fs.root(0, { "build.sbt", "build.sc", "build.gradle", "build.gradle.kts", "pom.xml", ".git" })
    local path = root and root .. "/.metals/metals.log"
    if not path or vim.fn.filereadable(path) == 0 then
      vim.notify("No Metals log found for this project", vim.log.levels.WARN)
      return
    end
    vim.cmd("botright 12split " .. vim.fn.fnameescape(path))
    vim.bo.buflisted = false
    vim.bo.readonly = true
    vim.cmd("normal! G")
    vim.keymap.set("n", "q", "<cmd>close<CR>", { buffer = true, silent = true })
  end, { desc = "Open current project Metals log" })
  vim.api.nvim_create_autocmd("FileType", {
    pattern = "qf",
    callback = function(event)
      vim.keymap.set("n", "q", "<cmd>close<CR>", { buffer = event.buf, silent = true })
    end,
  })
  for _, server in ipairs({
    "nil_ls", "lua_ls", "bashls", "clangd", "pyright", "rust_analyzer",
    "marksman", "html", "cssls", "jsonls", "ts_ls", "gopls",
  }) do
    vim.lsp.enable(server)
  end

  local function grep_symbol_fallback(action)
    local word = vim.fn.expand("<cword>")
    if word == "" then
      vim.notify("No symbol under cursor", vim.log.levels.WARN)
      return
    end
    vim.notify("LSP returned no " .. action .. "; searching project text for: " .. word,
      vim.log.levels.WARN)
    fzf.grep_cword(fzf_bottom_window())
  end

  local function lsp_locations_or_grep(kind)
    local request = kind == "definition" and "textDocument/definition" or "textDocument/references"
    local clients = vim.lsp.get_clients({ bufnr = 0, method = request })
    if #clients == 0 then
      grep_symbol_fallback(kind)
      return
    end

    local on_list = function(options)
      if not options.items or vim.tbl_isempty(options.items) then
        grep_symbol_fallback(kind)
        return
      end
      vim.fn.setqflist({}, " ", options)
      if #options.items == 1 then
        vim.cmd("cfirst")
      else
        vim.cmd("botright copen")
      end
    end

    if kind == "definition" then
      vim.lsp.buf.definition({ on_list = on_list })
    else
      vim.lsp.buf.references(nil, { on_list = on_list })
    end
  end

  vim.keymap.set("n", "gd", function() lsp_locations_or_grep("definition") end,
    { silent = true, desc = "LSP definition, project grep fallback" })
  vim.keymap.set("n", "gr", function() lsp_locations_or_grep("references") end,
    { silent = true, desc = "LSP references, project grep fallback" })

  vim.api.nvim_create_autocmd("LspAttach", {
    callback = function(event)
      local opts = { buffer = event.buf, silent = true }
      vim.keymap.set("n", "<C-CR>", function() lsp_locations_or_grep("definition") end, opts)
      vim.keymap.set("n", "gD", vim.lsp.buf.declaration, opts)
      vim.keymap.set("n", "<C-Space>", function() lsp_locations_or_grep("references") end, opts)
      vim.keymap.set("n", "<C-@>", function() lsp_locations_or_grep("references") end, opts)
      vim.keymap.set("n", "<leader>ci", vim.lsp.buf.incoming_calls, opts)
      vim.keymap.set("n", "<leader>co", vim.lsp.buf.outgoing_calls, opts)
      vim.keymap.set("n", "gi", vim.lsp.buf.implementation, opts)
      vim.keymap.set("n", "K", vim.lsp.buf.hover, opts)
      vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename, opts)
    end,
  })
  vim.keymap.set("n", "<leader>d", vim.diagnostic.open_float, { desc = "Line diagnostics" })
  vim.keymap.set("n", "[d", function() vim.diagnostic.jump({ count = -1, float = true }) end)
  vim.keymap.set("n", "]d", function() vim.diagnostic.jump({ count = 1, float = true }) end)
end
