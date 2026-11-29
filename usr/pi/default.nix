{ pkgs ? import (import ../../npins).nixpkgs { config.allowUnfree = true; } }:

[
  pkgs.nodejs_24
  (import ./resume-package.nix { inherit pkgs; })
]
