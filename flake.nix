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
      nixosModules.openshell = import ./modules/openshell.nix;
      nixosModules.default = self.nixosModules.openshell;

      packages = forEachSupportedSystem (
        { pkgs, ... }:
        let
          cli = pkgs.callPackage ./package.nix { };
          guestComponent =
            cargoPackage: pname: extra:
            pkgs.pkgsStatic.callPackage ./package.nix (
              {
                inherit cargoPackage pname;
                needsVmRuntime = false;
                # libclang is loaded by build-time bindgen, not by the guest.
                libclang = pkgs.buildPackages.libclang;
                coreutils = pkgs.buildPackages.coreutils;
                util-linux = pkgs.buildPackages.util-linux;
              }
              // extra
            );
          vmRuntimeBundle = pkgs.callPackage ./vm-runtime-bundle.nix {
            openshellSandboxGuest = guestComponent "openshell-sandbox" "openshell-sandbox" { };
            openshellVmInitGuest = guestComponent "openshell-driver-vm" "openshell-vm-init" {
              cargoExtraFlags = [ "--no-default-features" ];
            };
            openshellSupervisor = mkComponent "openshell-supervisor" "OpenShell policy and workload supervisor";
          };
          mkComponent =
            name: description:
            cli.override {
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
        // pkgs.lib.optionalAttrs (pkgs.stdenv.hostPlatform.system == "x86_64-linux") {
          openshell-vm-runtime-bundle = vmRuntimeBundle;
          openshell-driver-vm-bundled =
            (cli.override {
              cargoPackage = "openshell-driver-vm";
              pname = "openshell-driver-vm";
              vmRuntimeCompressedDir = vmRuntimeBundle;
            }).overrideAttrs
              (old: {
                nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.makeWrapper ];
                nativeCheckInputs = old.nativeCheckInputs ++ [ pkgs.e2fsprogs ];
                postPatch = (old.postPatch or "") + ''
                  # Copy-control fixtures clear PATH, but their sleep/cp still
                  # need to resolve inside the Nix build sandbox.
                  substituteInPlace crates/openshell-driver-vm/tests/image_preparation.rs \
                    --replace-fail '/usr/bin:/bin' '${pkgs.coreutils}/bin'
                '';
                postInstall = (old.postInstall or "") + ''
                  # Preserve references hidden inside the embedded compressed runtime.
                  mkdir -p "$out/nix-support"
                  echo ${vmRuntimeBundle} > "$out/nix-support/vm-runtime-bundle"
                  wrapProgram "$out/bin/openshell-driver-vm" \
                    --prefix PATH : ${
                      pkgs.lib.makeBinPath [
                        pkgs.e2fsprogs
                        pkgs.coreutils
                      ]
                    }
                '';
              });
        }
      );

      checks.x86_64-linux =
        let
          pkgs = import inputs.nixpkgs { system = "x86_64-linux"; };
          packages = self.packages.x86_64-linux;
        in
        {
          openshell-podman = import ./tests/openshell-podman.nix {
            inherit pkgs;
            openshellModule = self.nixosModules.default;
            inherit (packages) openshell openshell-gateway;
          };
          providers-integration = import ./tests/providers-integration.nix {
            inherit pkgs;
            openshellModule = self.nixosModules.default;
            inherit (packages) openshell openshell-gateway;
          };
          openshell-module-options = import ./tests/openshell-module-options.nix {
            inherit pkgs;
            openshellModule = self.nixosModules.default;
          };
          providers-reconcile =
            pkgs.runCommand "openshell-providers-reconcile" { nativeBuildInputs = [ pkgs.python3 ]; }
              ''
                export OPENSHELL_RECONCILER=${./modules/reconcile-providers.py}
                python3 ${./tests/providers-reconcile.py}
                touch "$out"
              '';
          release-identity = pkgs.runCommand "openshell-release-identity" { } ''
            test "$(${packages.openshell}/bin/openshell --version)" = 'openshell 0.1.12'
            test "$(${packages.openshell-gateway}/bin/openshell-gateway --version)" = 'openshell-gateway 0.1.12'
            touch "$out"
          '';
        };

      devShells = forEachSupportedSystem (
        { pkgs, system }:
        {
          default = pkgs.mkShellNoCC {
            # The Nix packages provided in the environment
            # Add any you need here
            packages = [ self.formatter.${system} ];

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
