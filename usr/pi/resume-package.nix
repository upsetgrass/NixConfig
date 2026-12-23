{ pkgs }:

let
  # Backport the nixpkgs 1.10.0 package without changing the shared pin.
  base = pkgs.pi-coding-agent.overrideAttrs (final: previous: {
    version = "1.10.0";
    patches = (previous.patches or [ ]) ++ [ ./model-picker-order.patch ];
    src = pkgs.fetchFromGitHub {
      owner = "earendil-works";
      repo = "pi";
      tag = "v${final.version}";
      hash = "sha256-ip/MzyjVi29f2MoYCYYPIN3UpeUmAElD2U7D/h5A6KE=";
    };
    npmDeps = pkgs.fetchNpmDeps {
      inherit (final) src;
      name = "pi-coding-agent-${final.version}-npm-deps";
      hash = "sha256-Y9cQ9Ow4hC/nY7fxpDziEPU3BNVZXsWXYHvYQGI7X30=";
    };
    modelData = pkgs.fetchurl {
      url = "https://registry.npmjs.org/@earendil-works/pi-ai/-/pi-ai-${final.version}.tgz";
      hash = "sha256-9CBEAIPUAZ6VfrqoytZ9gYc8ZmIy8Ii5vE3UrlWNfBE=";
    };
    # 1.10.0 leaves workspace links such as p2 -> ../apps/p2; drop every
    # dangling link after the upstream cleanup.
    postInstall = previous.postInstall + ''
      find "$nm" -xtype l -delete
    '';
  });
  # Leave room for the search box, borders, scroll count, and standard footer.
  visibleRows = "Math.max(1,(process.stdout.rows||24)-14)";
  bundleAnchor = "onRenameSession;onError;maxVisible=10;";
  defaults = builtins.fromJSON (builtins.readFile ./settings.json);
  # /resume reuses parsed CLI options, even when provider auth is not ready yet.
  selectModel = ''
    if (appMode === "interactive" && !parsed.model && !parsed.models && !parsed.provider &&
        !parsed.apiKey && !parsed.noExtensions && !parsed.help && parsed.listModels === undefined) {
      parsed.model = "${defaults.defaultProvider}/${defaults.defaultModel}";
    }
  '';
in
pkgs.runCommand "${base.name}-adaptive-resume" { inherit (base) meta; } ''
  # Patch the packaged output to reuse nixpkgs' cached Pi build.
  cp -a --reflink=auto ${base} "$out"
  chmod -R u+w "$out"

  dist="$out/lib/node_modules/pi-monorepo/dist"
  mapfile -t chunks < <(grep -lF '${bundleAnchor}' "$dist"/bundle/chunks/*.js)
  if [ "''${#chunks[@]}" -ne 1 ]; then
    echo 'Pi session selector bundle changed; update usr/pi/resume-package.nix' >&2
    exit 1
  fi
  substituteInPlace "''${chunks[0]}" \
    --replace-fail '${bundleAnchor}' 'onRenameSession;onError;get maxVisible(){return ${visibleRows}}'
  substituteInPlace "$dist/modes/interactive/components/session-selector.js" \
    --replace-fail 'maxVisible = 10;' 'get maxVisible() { return ${visibleRows}; }'

  for entry in "$dist/main.js" "''${chunks[0]}"; do
    substituteInPlace "$entry" \
      --replace-fail 'time("createRuntime");' '${selectModel}time("createRuntime");'
  done

  mapfile -t hotkeysChunks < <(grep -lF '**Navigation**' "$dist"/bundle/chunks/*.js)
  if [ "''${#hotkeysChunks[@]}" -ne 1 ]; then
    echo 'Pi /hotkeys bundle changed; update usr/pi/localize-hotkeys.mjs' >&2
    exit 1
  fi
  ${pkgs.nodejs_24}/bin/node ${./localize-hotkeys.mjs} \
    "$dist/modes/interactive/interactive-mode.js" "''${hotkeysChunks[0]}"

  substituteInPlace "$out/bin/pi" "$out/bin/.pi-wrapped" \
    --replace-fail '${base}/' "$out/"
''
