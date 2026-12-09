{ pkgs ? import (import ../../npins).nixpkgs {} }:

let
  inherit (pkgs) lib;
  fontConfig = pkgs.writeText "crossdesk-fonts.conf" ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
    <fontconfig>
      <include ignore_missing="yes">/etc/fonts/fonts.conf</include>
      <include ignore_missing="yes">${pkgs.fontconfig.out}/etc/fonts/fonts.conf</include>
      <dir>/usr/share/fonts</dir>
      <dir>/usr/local/share/fonts</dir>
      <dir prefix="xdg">fonts</dir>
      <cachedir prefix="xdg">fontconfig</cachedir>
    </fontconfig>
  '';
in
pkgs.stdenv.mkDerivation rec {
  pname = "crossdesk";
  version = "1.7.8-1-20261201";

  src = pkgs.fetchurl {
    url = "https://github.com/kunkundi/crossdesk/releases/download/v${version}/crossdesk-linux-amd64-v${version}.deb";
    hash = "sha256-Gp/z+xS0aQNZgikpxFT6Rmo0YaP/Fd5ILWEwxfK4QTc=";
  };

  nativeBuildInputs = with pkgs; [
    dpkg
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = with pkgs; [
    stdenv.cc.cc.lib
    libglvnd
    zlib
    libpulseaudio
    libx11
    libxext
    libxrender
    libxft
    libxtst
    libxrandr
    libxfixes
    libxcursor
    libxi
    libxcb
    dbus
    fribidi
    freetype
    expat
  ];

  # SDL and Slint dlopen these libraries, including from libslint_cpp.so.
  # appendRunpaths covers shared libraries as well as the executable.
  appendRunpaths = map (package: "${lib.getLib package}/lib") (with pkgs; [
    alsa-lib
    libayatana-appindicator
    gtk3
    libdrm
    libglvnd
    libx11
    libxcb
    libxkbcommon
    libxinerama
    libxscrnsaver
    pipewire
    fuse3
    vulkan-loader
    wayland
  ]);

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb -x "$src" .
    runHook postUnpack
  '';

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/bin" "$out/lib" "$out/share"
    cp -r usr/lib/crossdesk "$out/lib/"
    cp -r usr/share/applications usr/share/icons "$out/share/"

    # The Debian updater invokes apt/pkexec; Nix owns this installation instead.
    rm "$out/lib/crossdesk/crossdesk_updater" "$out/lib/crossdesk/package-name"

    makeWrapper "$out/lib/crossdesk/crossdesk-bin" "$out/bin/crossdesk" \
      --prefix PATH : ${lib.makeBinPath [ pkgs.xdg-utils ]} \
      --prefix XDG_DATA_DIRS : "$out/share" \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ pkgs.mesa ]} \
      --set-default __EGL_VENDOR_LIBRARY_FILENAMES ${pkgs.mesa}/share/glvnd/egl_vendor.d/50_mesa.json \
      --set-default FONTCONFIG_FILE ${fontConfig}
    ln -s crossdesk "$out/bin/CrossDesk"

    substituteInPlace "$out/share/applications/"*.desktop \
      --replace-fail /usr/bin/crossdesk "$out/bin/crossdesk"

    runHook postInstall
  '';

  meta = {
    description = "Cross-platform remote desktop client (official standard Debian binary)";
    homepage = "https://www.crossdesk.cn/";
    license = lib.licenses.gpl3Only;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "crossdesk";
  };
}
