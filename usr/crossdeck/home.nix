{ pkgs, ... }:

{
  home.packages = [ (import ./default.nix { inherit pkgs; }) ];
}
