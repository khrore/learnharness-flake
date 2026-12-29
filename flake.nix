{
  description = "LearnHarness desktop app for Linux and macOS";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { nixpkgs, ... }:
    let
      inherit (nixpkgs) lib;
      inherit (lib.importJSON ./release.json) version hashes;
      productName = "LearnHarness";
      pname = lib.toLower productName;
      meta = {
        description = "Desktop app for adaptive teaching and practice with AI agents";
        homepage = "https://github.com/amosblomqvist/learnharness";
        license = lib.licenses.agpl3Only;
        sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
        mainProgram = pname;
        platforms = builtins.attrNames builds;
      };

      download =
        pkgs: file:
        pkgs.fetchurl {
          url = "${meta.homepage}/releases/download/v${version}/${productName}-${version}-${file}";
          sha256 = hashes.${file};
        };

      linux = nixpkgs.legacyPackages.x86_64-linux;
      mac = nixpkgs.legacyPackages.aarch64-darwin;

      linuxSource = download linux "x86_64.AppImage";
      appDir = linux.appimageTools.extract {
        inherit pname version;
        src = linuxSource;
        postExtract = ''
          # The FHS wrapper exists even when the AppImage payload is incomplete.
          for file in AppRun ${pname} resources/app.asar resources/server/standalone/server.js; do
            if [[ ! -f "$out/$file" || ! -s "$out/$file" ]]; then
              echo "Missing or empty AppImage file: $file" >&2
              exit 1
            fi
          done
          test -x "$out/AppRun"
          test -x "$out/${pname}"
          ${lib.getExe linux.asar} extract-file "$out/resources/app.asar" package.json
          ${lib.getExe linux.jq} -es --arg version ${lib.escapeShellArg version} '
            length == 2 and all(.[]; .name == "${pname}" and .version == $version)
            or error("Expected LearnHarness \($version) in both the desktop app and server")
          ' package.json "$out/resources/server/standalone/package.json" >/dev/null
        '';
      };

      builds.x86_64-linux = linux.buildFHSEnv (
        linux.appimageTools.defaultFhsEnvArgs
        // {
          inherit pname version meta;
          passthru.src = linuxSource;

          # Upstream AppRun silently adds --no-sandbox if its namespace probe fails.
          extraPreBwrapCmds = ''
            if ! ${lib.getExe' linux.util-linuxMinimal "unshare"} -Ur ${linux.coreutils}/bin/true; then
              echo "LearnHarness requires unprivileged user namespaces for the Electron sandbox." >&2
              exit 1
            fi
          '';
          profile = ''
            unset APPIMAGE
            export APPDIR=${appDir}
            export PATH="$APPDIR:$PATH"
            export XDG_DATA_DIRS="$APPDIR/usr/share:$XDG_DATA_DIRS"
            export LD_LIBRARY_PATH="$APPDIR/usr/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
          '';
          runScript = "${appDir}/${pname}";

          extraInstallCommands = ''
            ${linux.desktop-file-utils}/bin/desktop-file-install \
              --dir="$out/share/applications" --remove-key=TryExec \
              --set-key=Exec --set-value="$out/bin/${pname} %U" \
              --set-icon=${pname} ${appDir}/${pname}.desktop

            cd ${appDir}/usr/share
            for icon in icons/hicolor/*/apps/${pname}.{png,svg,xpm}; do
              [[ -f "$icon" && -s "$icon" ]] || continue
              install -Dm444 "$icon" "$out/share/$icon"
            done
            if [[ ! -d "$out/share/icons" ]]; then
              echo "No LearnHarness application icons found" >&2
              exit 1
            fi
          '';
        }
      );

      macBundle = "${productName}.app";
      macExecutable = "${macBundle}/Contents/MacOS/${productName}";
      macResources = "${macBundle}/Contents/Resources";
      builds.aarch64-darwin = mac.stdenvNoCC.mkDerivation {
        inherit pname version meta;
        src = download mac "arm64-mac.zip";
        nativeBuildInputs = [
          mac.unzip
          mac.makeWrapper
        ];
        sourceRoot = ".";
        dontFixup = true; # Preserve the upstream signature.
        installPhase = ''
          runHook preInstall
          test -x ${macExecutable}
          test -s ${macResources}/app.asar
          test -s ${macResources}/server/standalone/server.js
          test -s ${macResources}/server-title-guard.cjs
          mkdir -p "$out/Applications"
          mv ${macBundle} "$out/Applications/"
          makeWrapper "$out/Applications/${macExecutable}" "$out/bin/${pname}"
          runHook postInstall
        '';
      };
    in
    {
      packages = lib.mapAttrs (_: learnharness: {
        inherit learnharness;
        default = learnharness;
      }) builds;
      checks = lib.mapAttrs (_: learnharness: { inherit learnharness; }) builds;
    };
}
