{ config, lib, pkgs, ... }:

let
  kitty = lib.getExe config.programs.kitty.package;
  gsettings = "/usr/bin/gsettings";
  mediaKeysSchema = "org.gnome.settings-daemon.plugins.media-keys";
  bindingPath = "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/nix-kitty/";
  bindingSchema = "${mediaKeysSchema}.custom-keybinding:${bindingPath}";
in
{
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
      name = "monospace";
      size = 14;
    };
    shellIntegration.enableBashIntegration = true;

    settings = {
      cursor_blink_interval = "0.8";
      remember_window_size = false;
      initial_window_width = "80c";
      initial_window_height = "20c";
      enabled_layouts = "splits";

      tab_bar_edge = "top";
      tab_bar_style = "separator";
      active_tab_foreground = "#e2e2e3";
      active_tab_background = "#2c2e34";
      active_tab_title_template = "🐱{fmt.fg.red}{bell_symbol}{activity_symbol}{fmt.fg.tab}{title}";
      inactive_tab_foreground = "#2c2e34";
      inactive_tab_background = "#e2e2e3";

      # Tango Dark palette from nix_config.
      background = "#2c2e34";
      foreground = "#e2e2e3";
      cursor = "#e2e2e3";
      color0 = "#2c2e34";
      color1 = "#cc0000";
      color2 = "#4e9a06";
      color3 = "#c4a000";
      color4 = "#3465a4";
      color5 = "#75507b";
      color6 = "#06989a";
      color7 = "#e2e2e3";
      color8 = "#555753";
      color9 = "#ef2929";
      color10 = "#8ae234";
      color11 = "#fce94f";
      color12 = "#729fcf";
      color13 = "#ad7fa8";
      color14 = "#34e2e2";
      color15 = "#eeeeec";
    };

    keybindings = {
      "alt+s" = "launch --cwd=current --location=hsplit";
      "alt+v" = "launch --cwd=current --location=vsplit";
      "ctrl+shift+t" = "launch --cwd=current --type=tab --location=neighbor";
      "ctrl+shift+n" = "launch --cwd=current --type=os-window";
      "ctrl+shift+f" = "show_scrollback";
      "ctrl+equal" = "change_font_size all +2.0";
      "ctrl+shift+equal" = "change_font_size all +1.0";
      "ctrl+minus" = "change_font_size all -2.0";
      "ctrl+shift+minus" = "change_font_size all -1.0";
      "ctrl+0" = "change_font_size all 0";
      "f2" = "detach_window ask";
    };

    mouseBindings."left click" = "ungrabbed mouse_handle_click selection prompt";
    extraConfig = ''
      # Kitty uses a file name here. Child programs expect a D-Bus address.
      env IBUS_ADDRESS
    '';
  };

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
