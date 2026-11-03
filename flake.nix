{
  description = "openshell on nix";

  # Flake inputs
  inputs.nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.1"; # unstable Nixpkgs

  # Flake outputs
  outputs =
    { self, ... }@inputs:

    let
      # The systems supported for this flake
      supportedSystems = [
        "x86_64-linux" # 64-bit Intel/AMD Linux
        "aarch64-linux" # 64-bit ARM Linux
        "aarch64-darwin" # 64-bit ARM macOS
      ];

      # Helper to provide system-specific attributes
      forEachSupportedSystem =
        f:
        inputs.nixpkgs.lib.genAttrs supportedSystems (
          system:
          f {
            inherit system;
            pkgs = import inputs.nixpkgs { inherit system; };
          }
        );
    in
    {
      packages = forEachSupportedSystem (
        { pkgs, ... }:
        let
          cli = pkgs.callPackage ./package.nix { };
          mkComponent = name: description: cli.override {
            cargoPackage = name;
            pname = name;
            inherit description;
          };
        in
        {
          default = cli;
          openshell = cli;
          openshell-gateway = mkComponent "openshell-gateway" "OpenShell control-plane gateway";
          openshell-driver-docker = mkComponent "openshell-driver-docker" "OpenShell Docker compute driver";
          openshell-driver-podman = mkComponent "openshell-driver-podman" "OpenShell Podman compute driver";
          openshell-driver-kubernetes = mkComponent "openshell-driver-kubernetes" "OpenShell Kubernetes compute driver";
          # Requires an explicit runtime bundle; see README.md before enabling.
          openshell-driver-vm = mkComponent "openshell-driver-vm" "OpenShell MicroVM compute driver";
          openshell-vm-init = cli.override {
            cargoPackage = "openshell-driver-vm";
            pname = "openshell-vm-init";
            description = "OpenShell MicroVM guest init helper";
            cargoExtraFlags = [ "--no-default-features" ];
            needsVmRuntime = false;
          };
          openshell-supervisor = mkComponent "openshell-supervisor" "OpenShell policy and workload supervisor";
          openshell-sandbox = mkComponent "openshell-sandbox" "OpenShell sandbox isolation runtime";
          openshell-driver-kubernetes-secrets = mkComponent "openshell-driver-kubernetes-secrets" "OpenShell Kubernetes Secrets credential driver";
          openshell-driver-vault = mkComponent "openshell-driver-vault" "OpenShell Vault credential driver";
        }
      );

      devShells = forEachSupportedSystem (
        { pkgs, system }:
        {
          default = pkgs.mkShellNoCC {
            # The Nix packages provided in the environment
            # Add any you need here
            packages = with pkgs; [ self.formatter.${system} self.packages.${system}.default ];

            # Set any environment variables for your dev shell
            env = { };

            # Add any shell logic you want executed any time the environment is activated
            shellHook = "";
          };
        }
      );

      formatter = forEachSupportedSystem ({ pkgs, ... }: pkgs.nixfmt);
    };
}
