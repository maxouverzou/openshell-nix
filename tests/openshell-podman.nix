# Public nixos-lib.runTest entry point; packages come from the parent flake.
{
  pkgs,
  openshell,
  openshell-gateway,
  openshellModule ? import ../modules/openshell.nix,
  ...
}:
let
  nixosLib = import (pkgs.path + "/nixos/lib") { };
in
assert pkgs.stdenv.hostPlatform.system == "x86_64-linux";
nixosLib.runTest {
  name = "openshell-podman";
  hostPkgs = pkgs;
  nodes.machine = import ./podman-node.nix {
    inherit
      pkgs
      openshell
      openshell-gateway
      openshellModule
      ;
  };
  testScript = builtins.readFile ./openshell-podman.py;
}
