{ pkgs, sources, ... }:

let
  vim = import ./vim/default.nix { inherit pkgs sources; };
in
{
  # 有配置和服务的应用由各自的 home.nix 安装；这里仅组合通用软件与工具。
  home.packages = import ./application.nix { inherit pkgs; }
    ++ vim.packages
    ++ [ (import ./yosys/yosys.nix { inherit pkgs; }) ];
}
