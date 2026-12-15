{
  pkgs ? import (import ../../npins).nixpkgs { config.allowUnfree = true; },
  sources ? import ../../npins,
}:

let
  outlineTreesitterProvider = pkgs.vimUtils.buildVimPlugin {
    name = "outline-treesitter-provider.nvim";
    src = sources.outline-treesitter-provider;
    doCheck = false;
    postPatch = ''
      substituteInPlace lua/outline/providers/treesitter/aerial/init.lua \
        --replace-fail "for id, node in pairs(matches) do" "for id, nodes in pairs(matches) do
      local node = type(nodes) == 'table' and nodes[1] or nodes"
    '';
  };

  scalaHighlightOverrides = pkgs.runCommand "nvim-scala-highlight-overrides" { } ''
    mkdir -p "$out/queries/scala"
    cat > "$out/queries/scala/highlights.scm" <<'EOF'
    ; extends

    ; Scala's upstream query treats many uppercase identifiers as types. Chisel
    ; commonly uses uppercase signal names, so declarations such as `val X86PC`
    ; must retain variable highlighting instead of inheriting the type colour.
    (val_definition
      pattern: (identifier) @variable
      (#set! priority 200))

    (var_definition
      pattern: (identifier) @variable
      (#set! priority 200))

    (val_declaration
      name: (identifier) @variable
      (#set! priority 200))

    (var_declaration
      name: (identifier) @variable
      (#set! priority 200))
    EOF
  '';

  # Opening a blank/root row can yield no node while the tree is redrawing.
  # Guard the shared entry point used by Enter, double-click and split opens.
  nvimTree = pkgs.vimPlugins.nvim-tree-lua.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace lua/nvim-tree/actions/node/open-file.lua \
        --replace-fail 'local function open_or_expand_or_dir_up(node, mode, toggle_group, edit_opts)' 'local function open_or_expand_or_dir_up(node, mode, toggle_group, edit_opts)
      if not node then return end'
    '';
  });

  neovim = pkgs.neovim.override {
    withPython3 = false;
    withRuby = false;
    withNodeJs = false;
    configure.packages.plugins.start = with pkgs.vimPlugins; [
      nvimTree
      fzf-lua
      project-nvim
      outline-nvim
      outlineTreesitterProvider
      toggleterm-nvim
      gitsigns-nvim
      vim-fugitive
      indent-blankline-nvim
      markdown-preview-nvim
      blink-cmp
      nvim-lspconfig
      nvim-metals
      onedark-nvim
      nvim-treesitter-context
      (nvim-treesitter.withPlugins (parsers: map (name: builtins.getAttr name parsers) [
        "bash" "c" "cpp" "c_sharp" "css" "go" "html" "java"
        "javascript" "json" "lua" "make" "markdown" "markdown_inline"
        "nix" "php" "python" "ruby" "rust" "scala" "systemverilog" "toml"
        "tsx" "typescript" "vim" "vimdoc" "yaml" "zig"
      ]))
      scalaHighlightOverrides
      snacks-nvim
    ];
  };

  mermaidConfig = pkgs.writeText "nvim-mermaid.json" ''{"layout":"elk"}'';
  mermaidRenderer = pkgs.writeShellScriptBin "mmdc" ''
    exec ${pkgs.mermaid-cli}/bin/mmdc --configFile ${mermaidConfig} "$@"
  '';

  editorTools = with pkgs; [
    mermaidRenderer
    fzf fd ripgrep imagemagick glib.out xclip wl-clipboard xdg-utils
    nil lua-language-server bash-language-server clang-tools pyright
    rust-analyzer marksman vscode-langservers-extracted typescript-language-server
    metals gopls
  ];

  vim = pkgs.writeShellScriptBin "vim" ''
    set -eu

    runtime_dir="$(${pkgs.coreutils}/bin/mktemp -d "''${TMPDIR:-/tmp}/nvim-nix.XXXXXXXX")"
    cleanup() {
      ${pkgs.coreutils}/bin/rm -rf -- "$runtime_dir"
    }
    trap cleanup EXIT

    persistent_data="$HOME/.local/share/nvim-nix"
    persistent_cache="$HOME/.cache/nvim-nix"
    ${pkgs.coreutils}/bin/mkdir -p \
      "$runtime_dir/config" "$runtime_dir/state" \
      "$persistent_data/nvim" "$persistent_cache"

    # Browser children need desktop associations; Neovim keeps isolated XDG paths.
    export NVIM_NIX_DESKTOP_CONFIG_HOME="''${XDG_CONFIG_HOME:-$HOME/.config}"
    export NVIM_NIX_DESKTOP_DATA_HOME="''${XDG_DATA_HOME:-$HOME/.local/share}"
    export NVIM_NIX_DESKTOP_STATE_HOME="''${XDG_STATE_HOME:-$HOME/.local/state}"
    export NVIM_NIX_DESKTOP_CACHE_HOME="''${XDG_CACHE_HOME:-$HOME/.cache}"
    export NVIM_NIX_DESKTOP_CONFIG_DIRS="''${XDG_CONFIG_DIRS:-/etc/xdg}"
    export NVIM_NIX_DESKTOP_DATA_DIRS="''${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"

    export XDG_CONFIG_HOME="$runtime_dir/config"
    export XDG_DATA_HOME="$persistent_data"
    export XDG_STATE_HOME="$runtime_dir/state"
    export XDG_CACHE_HOME="$persistent_cache"
    export XDG_CONFIG_DIRS="$runtime_dir/empty-config-dirs"
    export XDG_DATA_DIRS="$runtime_dir/empty-data-dirs"
    unset VIMINIT EXINIT VIM VIMRUNTIME NVIM_APPNAME NVIM_RPLUGIN_MANIFEST
    unset LUA_PATH LUA_CPATH LUA_INIT LUA_INIT_5_1

    ${neovim}/bin/nvim -u ${./.}/init.lua "$@"
  '';
in
{
  packages = [ vim ] ++ editorTools;
}
