{
  nixpkgs,
  tofunix,
  runCommand,
}:
let
  systems = [
    "x86_64-linux"
    "aarch64-linux"
    "aarch64-darwin"
  ];
  packagesBySystem = builtins.listToAttrs (
    map (system: {
      name = system;
      value = import ../packages/default.nix {
        pkgs = import nixpkgs { inherit system; };
        inherit tofunix;
      };
    }) systems
  );
  has = system: name: builtins.hasAttr name packagesBySystem.${system};
  checks = [
    (
      assert has "x86_64-linux" "openshell";
      true
    )
    (
      assert has "x86_64-linux" "openshell-driver-podman";
      true
    )
    (
      assert has "x86_64-linux" "openshell-vm-runtime-bundle";
      assert has "x86_64-linux" "openshell-driver-vm-bundled";
      assert packagesBySystem.x86_64-linux.openshell-driver-vm.meta.broken;
      true
    )
    (
      assert has "x86_64-linux" "terraform-provider-openshell";
      true
    )
    (
      assert has "aarch64-linux" "openshell";
      assert !(has "aarch64-linux" "openshell-driver-vm-bundled");
      true
    )
    (
      assert has "aarch64-linux" "terraform-provider-openshell";
      true
    )
    (
      assert has "aarch64-darwin" "terraform-provider-openshell";
      true
    )
    (
      assert !(has "aarch64-darwin" "openshell");
      true
    )
    (
      assert !(has "aarch64-darwin" "openshell-vm-runtime-bundle");
      true
    )
    (
      assert has "aarch64-darwin" "openshell-provider-options";
      true
    )
  ];
in
assert builtins.all (x: x) checks;
runCommand "openshell-package-platform-eval" { } ''touch "$out"''
