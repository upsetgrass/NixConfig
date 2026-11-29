{ pkgs, sources, ... }:

let
  fcitx5 = import ./default.nix {
    inherit pkgs;
    oriSource = sources.ori-fcitx5;
  };
in
{
  home.packages = fcitx5.packages;
  home.sessionVariables = fcitx5.sessionVariables;

  # Home Manager 让 Fcitx5 随图形用户会话启动，不再依赖 nix-shell hook。
  systemd.user.services.fcitx5-nix = {
    Unit = {
      Description = "Fcitx5 managed by Home Manager";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${fcitx5.launcher}/bin/fcitx5-nix";
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
