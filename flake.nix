{
  description = "LearnHarness desktop app for Linux and macOS";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { nixpkgs, ... }:
    let
      inherit (nixpkgs) lib;
      inherit (lib.importJSON ./release.json) version hashes;
      pname = "learnharness";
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
          url = "${meta.homepage}/releases/download/v${version}/LearnHarness-${version}-${file}";
          sha256 = hashes.${file};
        };

      linux = nixpkgs.legacyPackages.x86_64-linux;
      mac = nixpkgs.legacyPackages.aarch64-darwin;

      builds.x86_64-linux = linux.appimageTools.wrapType2 (app: {
        inherit pname version meta;
        src = download linux "x86_64.AppImage";
        extraInstallCommands = ''
          mkdir -p "$out/share/applications"
          desktop="$out/share/applications/learnharness.desktop"
          substitute ${app.contents}/learnharness.desktop "$desktop" \
            --replace-fail 'Exec=AppRun --no-sandbox' "Exec=$out/bin/learnharness"
          ${linux.desktop-file-utils}/bin/desktop-file-validate "$desktop"
          cp -r ${app.contents}/usr/share/icons "$out/share/"
          test -s "$out/share/icons/hicolor/512x512/apps/learnharness.png"
        '';
      });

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
          mkdir -p "$out/Applications"
          mv LearnHarness.app "$out/Applications/"
          makeWrapper "$out/Applications/LearnHarness.app/Contents/MacOS/LearnHarness" "$out/bin/learnharness"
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
