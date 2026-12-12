{
  description = "openshell on nix";

  inputs.nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.1";
  inputs.tofunix.url = "gitlab:TECHNOFAB/tofunix?dir=lib";

  outputs =
    {
      self,
      nixpkgs,
      tofunix,
      ...
    }:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forSystems =
        f:
        nixpkgs.lib.genAttrs supportedSystems (
          system:
          f {
            inherit system;
            pkgs = import nixpkgs { inherit system; };
          }
        );
      packageSet =
        pkgs:
        import ./nix/packages/default.nix {
          inherit pkgs tofunix;
        };
    in
    {
      nixosModules.openshell = import ./nix/modules/openshell.nix { inherit tofunix; };
      nixosModules.default = self.nixosModules.openshell;

      packages = forSystems ({ pkgs, ... }: packageSet pkgs);

      checks.x86_64-linux = import ./nix/checks.nix {
        pkgs = import nixpkgs { system = "x86_64-linux"; };
        packages = self.packages.x86_64-linux;
        inherit self nixpkgs tofunix;
      };

      devShells = forSystems (
        { pkgs, system }:
        {
          default = pkgs.mkShellNoCC {
            packages = [ self.formatter.${system} ];
          };
        }
      );

      formatter = forSystems ({ pkgs, ... }: pkgs.nixfmt);
    };
}
