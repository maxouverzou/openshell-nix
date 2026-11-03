#!/usr/bin/env bash
# Direct entry point while flake check wiring is being developed. No services
# run on the host: nix builds a disposable nixos-lib.runTest derivation.
set -euo pipefail
cd "$(dirname "$0")/.."
exec nix build --impure --expr '
  let
    f = builtins.getFlake ("path:" + toString ./.);
    pkgs = import f.inputs.nixpkgs { system = "x86_64-linux"; };
  in import ./tests/openshell-podman.nix {
    inherit pkgs;
    inherit (f.packages.x86_64-linux) openshell openshell-gateway;
  }
' "$@"
