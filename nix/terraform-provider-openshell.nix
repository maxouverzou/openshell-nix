{
  lib,
  rustPlatform,
  fetchFromGitHub,
  stdenv,
  pkg-config,
  cmake,
  protobuf,
  openssl,
  runCommand,
  opentofu,
  jq,
}:
let
  releases = import ./releases.nix;
  inherit (releases.provider) revision;
  providerAddress = "nvidia.github.io/nemoclaw/openshell";
  platform = "${stdenv.hostPlatform.go.GOOS}_${stdenv.hostPlatform.go.GOARCH}";
  # Must match the OpenShell git dependency in NemoClaw's Cargo.lock.
  openshellSrc = fetchFromGitHub {
    owner = "ai-openshell";
    repo = "openshell";
    rev = releases.provider.openshellRevision;
    hash = releases.openshell.providerSource.hash;
  };
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "terraform-provider-openshell";
  version = releases.provider.version;

  src = fetchFromGitHub {
    owner = "NVIDIA";
    repo = "NemoClaw";
    rev = revision;
    hash = releases.provider.sourceHash;
  };
  cargoDeps =
    (rustPlatform.fetchCargoVendor {
      inherit (finalAttrs) src;
      hash = releases.provider.cargoHash;
    }).overrideAttrs
      (old: {
        # openshell-core/build.rs reads ../../proto relative to the vendored crate.
        # Cargo vendors crates, not their workspace-level protobuf sources.
        buildCommand = old.buildCommand + ''
          cp -r ${openshellSrc}/proto "$out/proto"
        '';
      });

  cargoBuildFlags = [
    "-p"
    "openshell-provider"
  ];
  cargoTestFlags = [
    "-p"
    "openshell-provider"
  ];
  nativeBuildInputs = [
    pkg-config
    cmake
    protobuf
  ];
  buildInputs = [ openssl ];
  # Select the bundled AWS-LC implementation, as in the OpenShell package.
  postConfigure = ''
    export AWS_LC_SYS_USE_SYSTEM=0
  '';
  env = {
    NEMOCLAW_DOCS_REVISION = revision;
    PROTOC = "${protobuf}/bin/protoc";
  };

  postInstall = ''
    dir="$out/libexec/terraform-providers/${providerAddress}/${finalAttrs.version}/${platform}"
    mkdir -p "$dir"
    mv "$out/bin/terraform-provider-openshell" "$dir/terraform-provider-openshell_${finalAttrs.version}"
    ln -s "../libexec/terraform-providers/${providerAddress}/${finalAttrs.version}/${platform}/terraform-provider-openshell_${finalAttrs.version}" \
      "$out/bin/terraform-provider-openshell"
  '';

  passthru = {
    provider-source-address = providerAddress;
    inherit (releases.provider) openshellVersion openshellRevision;
    targetOpenShellRevision = releases.openshell.rev;
    sourceHash = releases.provider.sourceHash;
    cargoHash = releases.provider.cargoHash;
    openshellSourceHash = releases.openshell.providerSource.hash;
    openshellSource = openshellSrc;
    tests.init = import ./tests/terraform-provider-openshell.nix {
      inherit runCommand opentofu jq;
      provider = finalAttrs.finalPackage;
    };
  };

  meta = {
    description = "OpenTofu provider for OpenShell gateways and sandboxes";
    homepage = "https://github.com/NVIDIA/NemoClaw";
    license = lib.licenses.asl20;
    mainProgram = "terraform-provider-openshell";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
})
