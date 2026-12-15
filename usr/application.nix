{ pkgs ? import (import ../npins).nixpkgs { config.allowUnfree = true; } }:

# 无需专门配置的软件，直接交给 Home Manager 安装。
with pkgs; [
  git
  gh # GitHub CLI
  drawio
  gtkwave
  nix-direnv
  npins
  bash-completion
  ripgrep
  lazygit
  htop
  gparted
  yosys
  magic-wormhole
  gitea
  goldendict-ng
  inetutils
  nix-search-cli
  poppler-utils
  scala-cli
  netlify-cli
  # dingdingTalk
  # weChat
  # vscode
  # tencent meeting
  # typora
  # WPS Office
  # securelink
]
