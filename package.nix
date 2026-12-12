{
  lib,
  rustPlatform,
  fetchFromGitHub,
  applyPatches,
  pkg-config,
  cmake,
  openssl,
  zlib,
  protobuf,
  libclang,
  git,
  openssh,
  cacert,
  coreutils,
  util-linux,
  sqlite,
  z3,
  cargoPackage ? "openshell-cli",
  pname ? "openshell",
  mainProgram ? pname,
  description ? "A secure runtime for AI agents",
  cargoExtraFlags ? [ ],
  vmRuntimeCompressedDir ? null,
  needsVmRuntime ? cargoPackage == "openshell-driver-vm",
}:
let
  release = (import ./nix/releases.nix).openshell;
  inherit (release) version;
  # Keep the pristine upstream archive explicit: patching and workspace version
  # stamping produce a separate source used by the package derivation.
  upstreamSrc = fetchFromGitHub {
    owner = "ai-openshell";
    repo = "openshell";
    inherit (release) rev hash;
  };
  # Release archives retain the workspace's placeholder version. Stamp both
  # manifests before vendoring so --frozen sees a consistent lockfile, binaries
  # report the release, and trusted runtime images default to the release tag, not :dev.
  # In this pin every lockfile package at 0.0.0 is a local workspace member;
  # external dependency versions and checksums are left unchanged.
  src = applyPatches {
    name = "openshell-${version}-source";
    src = upstreamSrc;
    patches = [ ./patches/provider-credential-file.patch ];
    postPatch = ''
      substituteInPlace Cargo.toml Cargo.lock \
        --replace-fail 'version = "0.0.0"' 'version = "${version}"'
    '';
  };
in
rustPlatform.buildRustPackage (
  {
    inherit pname version;

    inherit src;

    cargoLock = {
      lockFile = "${src}/Cargo.lock";
      # Upstream pins its Cedar fork rather than the crates.io release.
      outputHashes."cedar-policy-4.13.0" = "sha256-1kRJF5WwdVk/rR2949K3VeR2uRScKz3MdHt+B3ukuRw=";
    };
    cargoBuildFlags = [
      "-p"
      cargoPackage
    ]
    ++ cargoExtraFlags;
    cargoTestFlags = [
      "-p"
      cargoPackage
    ]
    ++ cargoExtraFlags;

    nativeBuildInputs = [
      pkg-config
      cmake
      protobuf
    ];
    # The gateway links openshell-server, which uses SQLx with system SQLite
    # and the Z3-based policy prover.
    buildInputs = [
      openssl
      zlib
    ]
    ++ lib.optionals (cargoPackage == "openshell-gateway") [
      sqlite
      z3
    ];
    # The CLI only pulls in openshell-server as a dev-dependency.
    checkInputs = lib.optionals (cargoPackage == "openshell-cli") [
      sqlite
      z3
    ];
    nativeCheckInputs = [
      git
      openssh
    ]
    ++ lib.optionals (cargoPackage == "openshell-sandbox") [ util-linux ];
    preCheck = ''
      export SSL_CERT_FILE=${cacert}/etc/ssl/certs/ca-bundle.crt
    ''
    + lib.optionalString (cargoPackage == "openshell-supervisor") ''
      # The isolated build sandbox has no /etc/resolv.conf. Supply a test-only
      # fixture after the production binary has been built; do not change its
      # trusted resolver configuration path.
      printf 'nameserver 127.0.0.1\n' > "$TMPDIR/resolv.conf"
      substituteInPlace crates/openshell-supervisor-network/src/policy_dns/runtime.rs \
        --replace-fail '"/etc/resolv.conf"' '"'"$TMPDIR"'/resolv.conf"'
    ''
    + lib.optionalString (cargoPackage == "openshell-driver-docker") ''
      # Docker driver tests write sandbox state via XDG_STATE_HOME. Nix's
      # default HOME is not writable inside the build sandbox.
      export XDG_STATE_HOME="$TMPDIR/openshell-test-state"
      mkdir -p "$XDG_STATE_HOME"
    ''
    + lib.optionalString (cargoPackage == "openshell-driver-podman") ''
      # Podman create tests extract the sandbox binary into the XDG data cache.
      # The build sandbox's HOME is not writable, so use a private test cache.
      export XDG_DATA_HOME="$TMPDIR/openshell-test-data"
      mkdir -p "$XDG_DATA_HOME"
    '';
    LIBCLANG_PATH = "${libclang.lib}/lib";

    # Without a bundle upstream embeds empty stubs, yielding an unusable VM driver.
    env = lib.optionalAttrs (vmRuntimeCompressedDir != null) {
      OPENSHELL_VM_RUNTIME_COMPRESSED_DIR = toString vmRuntimeCompressedDir;
    };

    # The cargo setup hook sets this to 1 during preConfigure. OpenShell does
    # not provide system AWS-LC, so let aws-lc-sys build its bundled copy.
    postConfigure = ''
      export AWS_LC_SYS_USE_SYSTEM=0
    '';

    preBuild = lib.optionalString (needsVmRuntime && vmRuntimeCompressedDir == null) ''
      echo "openshell-driver-vm requires vmRuntimeCompressedDir; refusing to embed empty runtime stubs" >&2
      exit 1
    '';

    meta = {
      inherit description mainProgram;
      broken = needsVmRuntime && vmRuntimeCompressedDir == null;
      homepage = "https://github.com/ai-openshell/openshell";
      license = lib.licenses.asl20;
      platforms = lib.platforms.linux;
    };
  }
  // lib.optionalAttrs (cargoPackage == "openshell-driver-vm") {
    postPatch = ''
      # This host-driver integration test needs optional compute-driver crates;
      # the guest init is intentionally built without that feature.
      cat >> crates/openshell-driver-vm/Cargo.toml <<'EOF'

      [[test]]
      name = "serve_configure"
      required-features = ["compute-driver"]
      EOF
    '';
  }
  // lib.optionalAttrs (cargoPackage == "openshell-gateway") {
    # The preflight integration fixtures clear PATH, so their sleep commands
    # must use an absolute path available in the Nix build sandbox.
    postPatch = ''
      substituteInPlace crates/openshell-gateway/tests/config_preflight.rs \
        --replace-fail '/bin/sleep' '${coreutils}/bin/sleep'
    '';
  }
  // lib.optionalAttrs (cargoPackage == "openshell-sandbox") {
    # The closed-FD test isolation fix is upstream as of 0.1.12.
    patches = [ ./patches/sandbox-musl-tests.patch ];

    # These executable paths occur only in test code. Keep production sandbox
    # paths and policy fixtures unchanged, and do not rely on the tests' PATH:
    # several environment tests deliberately clear it.
    postPatch = ''
      substituteInPlace crates/openshell-sandbox/src/child_env.rs \
        crates/openshell-sandbox/src/process.rs \
        --replace-fail 'Command::new("/usr/bin/env")' 'Command::new("${coreutils}/bin/env")'

      substituteInPlace crates/openshell-sandbox/src/boundary_exec.rs \
        --replace-fail 'program: "/bin/sleep"' 'program: "${coreutils}/bin/sleep"'

      substituteInPlace crates/openshell-sandbox/src/boundary_server.rs \
        --replace-fail 'program: "/bin/sleep"' 'program: "${coreutils}/bin/sleep"' \
        --replace-fail 'program: "/bin/true"' 'program: "${coreutils}/bin/true"' \
        --replace-fail 'program: "/bin/false"' 'program: "${coreutils}/bin/false"' \
        --replace-fail '/usr/bin/setsid /bin/sleep' '${util-linux}/bin/setsid ${coreutils}/bin/sleep'

      substituteInPlace crates/openshell-sandbox/src/boundary_io.rs \
        --replace-fail 'Command::new("/bin/sleep")' 'Command::new("${coreutils}/bin/sleep")'

      substituteInPlace crates/openshell-sandbox/src/linux/child_seccomp.rs \
        --replace-fail 'Command::new("/bin/true")' 'Command::new("${coreutils}/bin/true")'
    '';
  }
)
