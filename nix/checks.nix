{
  pkgs,
  packages,
  self,
  nixpkgs,
  tofunix,
}:
let
  openshellVersion = (import ./releases.nix).openshell.version;
in
{
  terraform-provider-openshell = packages.terraform-provider-openshell.tests.init;
  openshell-provider-options = packages.openshell-provider-options.tests.types;
  openshell-provider-options-freshness = packages.openshell-provider-options.tests.freshness;
  openshell-apply-runner = import ./tests/openshell-apply-runner.nix { inherit pkgs; };
  openshell-workspaces = import ./tests/openshell-workspaces.nix {
    inherit pkgs;
    openshellModule = self.nixosModules.default;
  };
  openshell-workspaces-live = import ./tests/openshell-workspaces-live.nix {
    inherit pkgs;
    openshellModule = self.nixosModules.default;
  };
  openshell-sandboxes-live = import ./tests/openshell-sandboxes-live.nix {
    inherit pkgs;
    openshellModule = self.nixosModules.default;
  };
  openshell-module-options = import ./tests/openshell-module-options.nix {
    inherit pkgs;
    openshellModule = self.nixosModules.default;
  };
  release-identity = pkgs.runCommand "openshell-release-identity" { } ''
    test "$(${packages.openshell}/bin/openshell --version)" = 'openshell ${openshellVersion}'
    test "$(${packages.openshell-gateway}/bin/openshell-gateway --version)" = 'openshell-gateway ${openshellVersion}'
    touch "$out"
  '';
  release-compatibility = import ./tests/release-compatibility.nix {
    inherit pkgs packages;
  };
  package-platform-support = import ./tests/package-platforms.nix {
    inherit nixpkgs tofunix;
    runCommand = pkgs.runCommand;
  };
}
