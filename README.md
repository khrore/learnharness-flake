# LearnHarness for Nix

Run the official [LearnHarness](https://github.com/amosblomqvist/learnharness)
desktop binaries on `x86_64-linux` or `aarch64-darwin` (Apple Silicon).

```sh
nix run github:khrore/learnharness-flake
nix build github:khrore/learnharness-flake#learnharness
```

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

GitHub Actions checks for stable releases daily and updates the pin only after
both platforms build successfully. Run `nix flake update learnharness` in your
configuration and rebuild. Use Nix rather than the in-app updater, since the
Nix store is read-only.
