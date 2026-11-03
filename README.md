# OpenShell on Nix

Nix packages for [NVIDIA OpenShell](https://github.com/NVIDIA/OpenShell), pinned to v0.1.5.

## Packages

The default package remains the CLI. Components are separate packages, so building
one does not build every binary in the workspace.

| Flake package | Purpose |
| --- | --- |
| `openshell` / `default` | CLI |
| `openshell-gateway` | Control-plane service |
| `openshell-driver-docker` | Docker compute driver |
| `openshell-driver-podman` | Podman compute driver |
| `openshell-driver-kubernetes` | Kubernetes compute driver |
| `openshell-driver-vm` | MicroVM compute driver; requires a runtime bundle (below) |
| `openshell-vm-init` | VM init helper, built without the compute-driver feature |
| `openshell-supervisor` | Policy and workload supervisor |
| `openshell-sandbox` | Sandbox isolation runtime |
| `openshell-driver-kubernetes-secrets` | Kubernetes Secrets credential driver |
| `openshell-driver-vault` | Vault credential driver |

For example, to build a component yourself:

```sh
nix build .#openshell-gateway
nix build .#openshell-driver-podman
```

All packages use the same source and Cargo lockfile. Vendored dependencies can be
shared by Nix, but separate component derivations do not share compiled Cargo
artifacts. The gateway has Z3 as a build/runtime dependency, not just a test input.
Checks remain enabled and select the same Cargo package as the build.

These are Linux binary packages, not NixOS service modules or container/guest
images. Docker, Podman, Kubernetes, credentials, and gateway configuration must
be provided separately. Installing a supervisor or sandbox binary on the host
does not automatically install it into a sandbox image. `openshell-server` is a
library used by the gateway, not a separate service executable.

## MicroVM runtime bundle

The VM driver embeds its runtime at build time. Without a bundle, upstream's
build script generates empty placeholder resources. To avoid shipping that
unusable driver, `openshell-driver-vm` is marked broken until its
`vmRuntimeCompressedDir` argument is supplied. A pre-build guard also rejects a
missing bundle if broken packages are allowed globally.

A consumer flake can enable it using a prepared bundle derivation:

```nix
openshellVm = inputs.openshell-nix.packages.${system}.openshell-driver-vm.override {
  vmRuntimeCompressedDir = myCompressedRuntimeBundle;
};
```

For Linux the bundle directory must contain these nonempty Zstandard files:

- `libkrun.so.zst`
- `libkrunfw.so.5.zst`
- `umoci.zst`
- `openshell-sandbox.zst`
- `openshell-supervisor.zst`
- `openshell-vm-init.zst`

The artifacts must match the target architecture and OpenShell runtime interface.
Host artifacts must have usable runtime library paths; guest executables must
run inside the guest without depending on the host's Nix store. The standalone
`openshell-vm-init` package does not by itself provide a self-contained guest
bundle.

### Experimental upstream bundle (Linux x86_64)

This flake can assemble a bundle using the prebuilt libraries and static umoci
from upstream's [vm-runtime release](https://github.com/NVIDIA/OpenShell/releases/tag/vm-runtime),
plus locally built v0.1.5 helpers:

```sh
nix build .#openshell-vm-runtime-bundle --out-link result-vm-runtime
nix build .#openshell-driver-vm-bundled --out-link result-vm-driver
./result-vm-driver/bin/openshell-driver-vm --help
```

The original `openshell-driver-vm` package still requires an explicit bundle.
The experimental packages are currently exposed only on `x86_64-linux`.
They target Nix hosts, not standalone deployment to arbitrary Linux systems.

`vm-runtime-bundle.nix` pins the archive by SHA-256, patches host library paths
before compression, preserves host runtime references for garbage collection,
and checks guest static linkage, architecture, decompression, provenance fields,
and the driver's required libkrun symbols. Guest sandbox/init builds retain their
Cargo tests; the supervisor remains a native host executable. The bundled driver
also retains the bundle in its closure and supplies coreutils/e2fsprogs on PATH.

**Compatibility warning:** upstream calls this a development release. The pinned
archive's provenance records a build on 2026-09-21, libkrunfw commit
`617938cf2ae9a3a0e5696d23a5d6252cd7a1ef4f`, Linux 6.12.109, and umoci v0.6.0.
That firmware commit differs from the one pinned by OpenShell v0.1.5. Required
symbols and successful builds are not proof of kernel enforcement or complete
runtime compatibility. Keep this opt-in until VM boot and security tests pass.
The archive's GitHub attestation was verified during initial packaging; the Nix
build checks its content hash, not a fresh online attestation.

The archive URL uses upstream's mutable `vm-runtime` tag. If upstream replaces
the asset, the fixed hash deliberately fails rather than silently changing the
runtime; preserve the original archive or use a binary cache for durability.

This embedded bundle is not a bootstrap root filesystem. Running a VM still
requires a trusted bootstrap image configured via `bootstrap_image` or
`default_image`, KVM access on Linux, and the normal gateway/driver configuration.
A real boot, workload lifecycle, bind-mount, and enforcement test is needed in
addition to the build-time checks.

## Development shell

The development shell includes the Nix formatter, but not OpenShell itself, so
entering it (including through direnv) does not trigger an OpenShell build.
Build or run the CLI explicitly when needed:

```sh
nix build .#openshell
nix run .#openshell -- --help
```
