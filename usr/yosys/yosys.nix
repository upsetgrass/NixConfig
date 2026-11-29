{ pkgs ? import (import ../../npins).nixpkgs { } }:

let
  synth = pkgs.writeShellApplication {
    name = "yosys-synth";
    runtimeInputs = [ pkgs.python3 pkgs.yosys ];
    text = ''
      exec python3 ${./yosys-synth.py} ${./analysis.ys} "$@"
    '';
  };
in
pkgs.symlinkJoin {
  name = "yosys-synthesis-tools";
  paths = [ synth ];
  postBuild = ''
    ln -s yosys-synth "$out/bin/yosys-file"
  '';
}
