# LearnHarness for Nix

This unofficial flake packages the official [LearnHarness](https://github.com/amosblomqvist/learnharness)
desktop binaries for `x86_64-linux` and `aarch64-darwin` (Apple Silicon).
The flake and its tooling are [MIT-licensed](./LICENSE).
LearnHarness itself is licensed under [AGPL-3.0-only](https://github.com/amosblomqvist/learnharness/blob/main/LICENSE).

```sh
nix run github:khrore/learnharness-flake
nix build github:khrore/learnharness-flake#learnharness
```

Linux requires unprivileged user namespaces for Bubblewrap and Electron.
The launcher exits instead of silently turning off Electron's sandbox.

## NixOS and Home Manager

Add the input to your `flake.nix`:

```nix
inputs.learnharness.url = "github:khrore/learnharness-flake";
inputs.learnharness.inputs.nixpkgs.follows = "nixpkgs";
```

In a module that receives `inputs` and `pkgs`, add the package to
`home.packages` (Home Manager) or `environment.systemPackages` (NixOS):

```nix
home.packages = [
  inputs.learnharness.packages.${pkgs.stdenv.hostPlatform.system}.default
];
```

## Updates

**On macOS, turn off Settings → General → Automatic updates in LearnHarness.**
Home Manager can install a writable copy of the signed app. The in-app updater
can replace that copy, and the next activation can restore the older Nix version.
Turning off automatic updates does not cancel an already staged update.

Use Nix instead of the in-app update button. GitHub Actions checks for stable
releases daily and updates the pin only after both platform builds pass.
Run `nix flake update learnharness` in your configuration and rebuild.
