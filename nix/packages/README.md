# Package outputs

`nix/packages/default.nix` assembles the flake packages and accepts `{ pkgs }`.

## Platform support

The OpenShell command-line and component packages target Linux. The VM runtime bundle and `openshell-driver-vm-bundled` target `x86_64-linux` only. Flake outputs omit packages that do not support the target platform.

`openshell-driver-vm` remains available on Linux as a deliberately broken derivation. It has no embedded runtime and refuses to build without one. Use `openshell-driver-vm-bundled` on `x86_64-linux` to embed the pinned runtime bundle.

## Release pins

`nix/releases.nix` is the checked-in release contract for OpenShell, its container images and the experimental VM runtime.

Run `nix eval .#packages.<system>` to inspect package outputs. Run `nix build .#<package>` to build a package for the selected system.
