{ pkgs, packages, self, nixpkgs, tofunix }:
let
  openshellVersion = (import ./releases.nix).openshell.version;
in
{
  release-identity = pkgs.runCommand "openshell-release-identity" { } ''
    test "$(${packages.openshell}/bin/openshell --version)" = 'openshell ${openshellVersion}'
    test "$(${packages.openshell-gateway}/bin/openshell-gateway --version)" = 'openshell-gateway ${openshellVersion}'
    touch "$out"
  '';
  openshell-podman = import ../tests/openshell-podman.nix {
    inherit pkgs;
    openshellModule = self.nixosModules.default;
    inherit (packages) openshell openshell-gateway;
  };
  providers-integration = import ../tests/providers-integration.nix {
    inherit pkgs;
    openshellModule = self.nixosModules.default;
    inherit (packages) openshell openshell-gateway;
  };
  openshell-module-options = import ../tests/openshell-module-options.nix {
    inherit pkgs;
    openshellModule = self.nixosModules.default;
  };
  providers-reconcile = pkgs.runCommand "openshell-providers-reconcile" { nativeBuildInputs = [ pkgs.python3 ]; } ''
    export OPENSHELL_RECONCILER=${../modules/reconcile-providers.py}
    python3 ${../tests/providers-reconcile.py}
    touch "$out"
  '';
  terraform-provider-openshell = packages.terraform-provider-openshell.tests.init;
  release-compatibility = import ./tests/release-compatibility.nix {
    inherit pkgs packages;
  };
  openshell-provider-options = packages.openshell-provider-options.tests.types;
  openshell-provider-options-freshness = packages.openshell-provider-options.tests.freshness;
  package-platform-support = import ./tests/package-platforms.nix {
    inherit nixpkgs tofunix;
    runCommand = pkgs.runCommand;
  };
}
