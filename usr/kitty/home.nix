{ config, lib, pkgs, sources, ... }:

let
  kitty = lib.getExe config.programs.kitty.package;
  gsettings = "/usr/bin/gsettings";
  mediaKeysSchema = "org.gnome.settings-daemon.plugins.media-keys";
  bindingPath = "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/nix-kitty/";
  bindingSchema = "${mediaKeysSchema}.custom-keybinding:${bindingPath}";
  nordwandMono = pkgs.runCommand "nordwand-mono-font" { nativeBuildInputs = [ pkgs.unzip ]; } ''
    mkdir -p "$out/share/fonts/truetype"
    unzip -j ${sources.nordwand-mono} '*.ttf' -d "$out/share/fonts/truetype"
  '';
in
{
  fonts.fontconfig.enable = true;
  home.packages = [
    nordwandMono
    pkgs.sarasa-gothic # Sarasa Mono SC 来自仓库固定的 nixpkgs。
    (pkgs.writeShellScriptBin "kitty-help" ''
      exec ${pkgs.coreutils}/bin/cat ${./help.md}
    '')
  ];

  programs.kitty = {
    enable = true;

    # Ubuntu does not provide Mesa at the Nix OpenGL driver path.
    package = pkgs.symlinkJoin {
      inherit (pkgs.kitty) name version meta;
      paths = [ pkgs.kitty pkgs.kitty.terminfo ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        wrapProgram "$out/bin/kitty" \
          --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath [ pkgs.mesa ]}" \
          --prefix __EGL_VENDOR_LIBRARY_FILENAMES : "${pkgs.mesa}/share/glvnd/egl_vendor.d/50_mesa.json" \
          --run ${lib.escapeShellArg ''
            # Kitty 0.49's X11 frontend reads IBUS_ADDRESS as a file name.
            # The Fcitx5 IBus frontend listens on the desktop session bus.
            if [ -n "''${DISPLAY:-}" ] && [ -n "''${XDG_RUNTIME_DIR:-}" ] && [ -n "''${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
              address_file="$XDG_RUNTIME_DIR/kitty-ibus-address"
              tmp_file="$(${pkgs.coreutils}/bin/mktemp "$address_file.XXXXXXXX")"
              printf 'IBUS_ADDRESS=%s\n' "$DBUS_SESSION_BUS_ADDRESS" > "$tmp_file"
              ${pkgs.coreutils}/bin/mv -fT -- "$tmp_file" "$address_file"
              export GLFW_IM_MODULE=ibus IBUS_ADDRESS="$address_file"
            fi
          ''}
      '';
    };

    font = {
      name = "Nordwand Mono";
      size = 14;
    };
    shellIntegration.enableBashIntegration = false;

    settings = {
      cursor_blink_interval = "0.8";
      remember_window_size = false;
      initial_window_width = "80c";
      initial_window_height = "20c";
      enabled_layouts = "splits";
      # 悬停 Pi 等程序输出的超链接时显示真实路径或网址。
      show_hyperlink_targets = "always";
      # 只统计有任务的窗格；后台任务也应避免被误关。
      confirm_os_window_close = "-1 count-background";

      tab_bar_edge = "top";
      tab_bar_style = "separator";
      active_tab_foreground = "#2c2c2c";
      active_tab_background = "#cccccc";
      active_tab_title_template = "🐱{fmt.fg.red}{bell_symbol}{activity_symbol}{fmt.fg.tab}{title}";
      inactive_tab_foreground = "#cccccc";
      inactive_tab_background = "#2c2c2c";

      # 背景、正文和光标使用下方引入的 Tomorrow Night Eighties 原色。
    };

    keybindings = {
      "ctrl+shift+tab" = "previous_window";
      "ctrl+tab" = "next_window";
      "ctrl+shift+[" = "no_op";
      "ctrl+shift+]" = "no_op";
      "ctrl+shift+w" = "close_window_with_confirmation ignore-shell";
      "ctrl+shift+q" = "close_tab";
      "ctrl+shift+f5" = "kitten ${./refresh-fonts.py} ${pkgs.fontconfig.lib}/lib/libfontconfig.so.1";
      "ctrl+shift+h" = "no_op";
      "ctrl+shift+e" = "no_op"; # 移除 Kitty 默认的 URL 提示/打开绑定。
      "ctrl+shift+d" = "launch --cwd=current --location=hsplit";
      "ctrl+shift+r" = "launch --cwd=current --location=vsplit";
      "ctrl+shift+t" = "launch --cwd=current --type=tab --location=neighbor";
      "ctrl+shift+n" = "no_op";
      "ctrl+shift+f" = "show_scrollback";
      "ctrl+equal" = "change_font_size all +2.0";
      "ctrl+shift+equal" = "change_font_size all +1.0";
      "ctrl+minus" = "change_font_size all -2.0";
      "ctrl+shift+minus" = "change_font_size all -1.0";
      "ctrl+0" = "change_font_size all 0";
      "f2" = "detach_window ask";
    };

    mouseBindings."left click" = "ungrabbed mouse_handle_click selection prompt";
    extraConfig = lib.mkBefore ''
      include ${./Tomorrow_Night_Eighties.conf}
      symbol_map U+2E80-U+9FFF,U+F900-U+FAFF,U+FF00-U+FFEF,U+20000-U+323AF 等距更纱黑体 SC
      # Kitty uses a file name here. Child programs expect a D-Bus address.
      env IBUS_ADDRESS
      # Kitty 的 Nix Mesa 路径会导致 Ubuntu WebKit 子进程初始化 EGL 时崩溃。
      env __EGL_VENDOR_LIBRARY_FILENAMES
    '';
  };

  # Starship 会重写 PS1；最后加载 Kitty 集成，才能保留空闲提示符标记。
  programs.bash.initExtra = lib.mkOrder 2000 ''
    if [ -n "''${KITTY_INSTALLATION_DIR:-}" ]; then
      export KITTY_SHELL_INTEGRATION="${config.programs.kitty.shellIntegration.mode}"
      source "$KITTY_INSTALLATION_DIR/shell-integration/bash/kitty.bash"
    fi
  '';

  # GNOME can monitor this directory across Home Manager profile updates.
  xdg.dataFile."applications/kitty.desktop".source =
    let
      entry = pkgs.makeDesktopItem {
        name = "kitty";
        desktopName = "Kitty";
        genericName = "Terminal Emulator";
        exec = kitty;
        icon = "${config.programs.kitty.package}/share/icons/hicolor/scalable/apps/kitty.svg";
        categories = [ "System" "TerminalEmulator" ];
        terminal = false;
        startupNotify = true;
        extraConfig = {
          # Ubuntu 22.04's desktop-file-utils validates version 1.0.
          Version = "1.0";
          StartupWMClass = "kitty";
        };
      };
    in
    "${entry}/share/applications/kitty.desktop";

  # Use Ubuntu's gsettings so updates reach the GNOME session's dconf database.
  home.activation.kittyShortcut = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    if [ -n "''${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -x ${gsettings} ] && \
       ${gsettings} list-keys ${mediaKeysSchema} | ${pkgs.gnugrep}/bin/grep -qx terminal; then
      existing="$(${gsettings} get ${mediaKeysSchema} custom-keybindings)"
      run ${gsettings} set '${bindingSchema}' name 'Kitty'
      run ${gsettings} set '${bindingSchema}' command '${kitty}'
      run ${gsettings} set '${bindingSchema}' binding '<Primary><Shift>a'
      case "$existing" in
        *"'${bindingPath}'"*) ;;
        '@as []'|'[]') run ${gsettings} set ${mediaKeysSchema} custom-keybindings "['${bindingPath}']" ;;
        *) run ${gsettings} set ${mediaKeysSchema} custom-keybindings "''${existing%]}, '${bindingPath}']" ;;
      esac
      run ${gsettings} set ${mediaKeysSchema} terminal '[]'
    fi
  '';
}
