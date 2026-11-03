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
bundle. This flake does not yet assemble or validate the complete runtime bundle.

## Development shell

The development shell includes the CLI. Entering it (including through direnv)
may build the CLI if it is not already available.
