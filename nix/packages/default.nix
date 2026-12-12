{
  pkgs,
  tofunix ? null,
}:
let
  lib = pkgs.lib;
  system = pkgs.stdenv.hostPlatform.system;
  linux = lib.hasSuffix "-linux" system;
  cli = pkgs.callPackage ../../package.nix { };
  provider = pkgs.callPackage ../terraform-provider-openshell.nix { };
  mkComponent =
    name: description:
    cli.override {
      cargoPackage = name;
      pname = name;
      inherit description;
    };
  guestComponent =
    cargoPackage: pname: extra:
    pkgs.pkgsStatic.callPackage ../../package.nix (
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
  vmRuntimeBundle = pkgs.callPackage ../../vm-runtime-bundle.nix {
    openshellSandboxGuest = guestComponent "openshell-sandbox" "openshell-sandbox" { };
    openshellVmInitGuest = guestComponent "openshell-driver-vm" "openshell-vm-init" {
      cargoExtraFlags = [ "--no-default-features" ];
    };
    openshellSupervisor = mkComponent "openshell-supervisor" "OpenShell policy and workload supervisor";
  };
  linuxPackages = {
    default = cli;
    openshell = cli;
    openshell-gateway = mkComponent "openshell-gateway" "OpenShell control-plane gateway";
    openshell-driver-docker = mkComponent "openshell-driver-docker" "OpenShell Docker compute driver";
    openshell-driver-podman = mkComponent "openshell-driver-podman" "OpenShell Podman compute driver";
    openshell-driver-kubernetes = mkComponent "openshell-driver-kubernetes" "OpenShell Kubernetes compute driver";
    # Deliberately remains marked broken by package.nix without an explicit bundle.
    # The separate bundled output below is the usable x86_64-linux variant.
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
  };
  providerPackages = {
    terraform-provider-openshell = provider;
  }
  // lib.optionalAttrs (tofunix != null) {
    openshell-provider-options = pkgs.callPackage ../openshell-provider-options.nix {
      inherit provider tofunix;
    };
  };
in
providerPackages
// lib.optionalAttrs linux linuxPackages
// lib.optionalAttrs (system == "x86_64-linux") {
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
          # Copy-control fixtures clear PATH, but their sleep/cp still need to
          # resolve inside the Nix build sandbox.
          substituteInPlace crates/openshell-driver-vm/tests/image_preparation.rs \
            --replace-fail '/usr/bin:/bin' '${pkgs.coreutils}/bin'
        '';
        postInstall = (old.postInstall or "") + ''
          # Preserve references hidden inside the embedded compressed runtime.
          mkdir -p "$out/nix-support"
          echo ${vmRuntimeBundle} > "$out/nix-support/vm-runtime-bundle"
          wrapProgram "$out/bin/openshell-driver-vm" \
            --prefix PATH : ${
              lib.makeBinPath [
                pkgs.e2fsprogs
                pkgs.coreutils
              ]
            }
        '';
      });
}
