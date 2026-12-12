# OpenShell on Nix

Nix packages for [OpenShell](https://github.com/ai-openshell/openshell), pinned to v0.1.12.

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
| `terraform-provider-openshell` | NemoClaw's OpenTofu provider |

For example, to build a component yourself:

```sh
nix build .#openshell-gateway
nix build .#openshell-driver-podman
```

The OpenShell component packages use the same source and Cargo lockfile. Nix can
share vendored dependencies, but separate component derivations do not share
compiled Cargo artifacts. The gateway has Z3 as a build/runtime dependency, not just a test input.
Checks remain enabled and select the same Cargo package as the build.

The OpenShell components are Linux binary packages, not container/guest images.
Installing a supervisor or sandbox binary on the host does not automatically install it into
a sandbox image. `openshell-server` is a library used by the gateway, not a
separate service executable. Packages alone do not configure a working host;
the optional NixOS module below manages the native gateway/Podman setup.

## NixOS module

Import `inputs.openshell-nix.nixosModules.default` into your host configuration.
The module runs native gateways for existing normal users with rootless Podman.
Importing the module alone starts nothing.

```nix
{
  virtualisation.podman.enable = true;
  users.users.alice.isNormalUser = true;

  services.openshell = {
    stateDir = "/var/lib/openshell-nix"; # default
    gateways.personal = {
      user = "alice";
      # port = 17670; # default, loopback TLS
      workspaces = {
        development = {
          credentials.api.bookings = {
            endpoints = [ "https://api.example.com" ];
            binaries = [ "/usr/bin/curl" ];
            credentialFile = "/run/secrets/bookings";
          };
          credentials.inference.model = {
            api = "openai-completions";
            binaries = [ "/usr/bin/agent" ];
            server.endpoint = "https://models.example.com/v1";
            credentialFile = "/run/secrets/model";
          };
        };
        research = {
          name = "research-team";
        };
      };
    };
  };
}
```

Each enabled gateway needs a distinct user and port. The module enables user
lingering and runs `openshell-<name>-gateway.service` in that user's systemd
manager. It supplies the matching Podman compute-driver subprocess. Gateway
config, runtime state, and generated TLS identity remain isolated under
`~/.local/state/openshell-instances/<name>/`. The module does not open firewall
ports, enroll the CLI, preload images, or manage custom provider profiles.

Workspace options reuse the [checked-in provider types](nix/generated/openshell-provider.nix).
Workspace names default to their attribute keys. The module supplies the gateway
reference and runtime mTLS paths. Optional upstream workspace fields and lifecycle
options remain available. Singleton resources reject OpenTofu `count`, `for_each`,
and provider aliases. The [module implementation](nix/modules/openshell.nix)
declares the host options.

Each workspace can declare `credentials.api` and `credentials.inference` registrations using the generated
`openshell_api` and `openshell_inference` types. Registration names default to
attribute keys. The module supplies the gateway and workspace references.
`binaries` must list the executable paths allowed to use each registration inside
a sandbox. Registration alone does not attach a provider to a sandbox.

`credentialFile` names a plain-text API key file outside the Nix store. The file
must be readable by the gateway owner. The module uses systemd `LoadCredential`
and exports the key to OpenTofu through a generated environment variable. Keys
never enter generated configuration or OpenTofu state. Empty files fail closed,
and trailing newlines are removed. Other registration fields, including API
endpoint rules, retain their generated types.

`openshell-<name>-workspaces.service` is a user-scoped oneshot ordered after and
requiring that gateway. It runs OpenTofu in `stateDir/<name>/`, which is private
to the gateway owner. State, backups, plugin metadata, and the lockfile persist
there. Successful applies record the configuration and private credential
fingerprints. Unchanged configurations and credentials skip OpenTofu across
service restarts and reboots. Changed configurations restart the service during
NixOS activation. A user path unit watches credential files and triggers a refresh
when a file changes or appears. A failed OpenTofu apply leaves no success marker
and can be retried. Missing credential files fail before OpenTofu runs.

The service uses Tofunix to generate the OpenTofu configuration. It runs wrapped
OpenTofu directly in the persistent directory rather than through `mkCli`'s
temporary-directory state copying.

Removing a workspace declaration fails closed: the provider requires explicit
destructive mode to delete a workspace, and that mode forbids creation. Normal
service applies retain this upstream safeguard. Disabling or removing a gateway
stops its units without destroying its resources or state. Changing `stateDir`
does not migrate state. Back up and migrate existing state before changing that
path, and do not point two configurations at the same state directory.

For a failed apply, run as the gateway owner:

```sh
systemctl --user restart openshell-personal-workspaces
journalctl --user -u openshell-personal-workspaces
```

To request reconciliation after external drift, remove
`stateDir/<name>/.applied-config` before restarting the workspace service.
The service intentionally does not poll for drift.

This replaces the previous Python-based module. The `enrollment`, `providers`,
`profiles`, `policies`, and `imageArchives` options no longer exist. Existing
CLI registrations, images, and runtime data are not removed.

### Sandboxes

Each workspace can declare `sandboxes` using the generated `openshell_sandbox`
resource type. The module supplies the gateway, workspace, owner, and default
sandbox name. `credentials.api` and `credentials.inference` select registrations
from that workspace. An empty selection attaches no credentials. Unknown names
fail evaluation. The upstream `providers` field remains available for explicit
provider references.

Caution: removing or replacing a sandbox deletes its files and conversation
history. Keep durable data on mounted storage. Set `lifecycle.prevent_destroy = true`
to block destructive changes. Disabling a gateway retains its resources instead.

Replace `<agent-image>` with an image containing `/usr/bin/agent` and `/usr/bin/curl`:

```nix
services.openshell.gateways.personal.workspaces.development.sandboxes.worker = {
  image = "<agent-image>";
  launch = {
    command = [ "/usr/bin/agent" ];
    environment = { }; # nonsecret values only
    binaries = [ "/usr/bin/agent" "/usr/bin/curl" ];
    policy = { version = 1; network_policies = { }; };
    metadata = { };
  };
  credentials.api = [ "bookings" ];
  credentials.inference = [ "model" ];
  policy.explicit = {
    version = 1;
    filesystem_policy = {
      read_only = [ "/bin" "/usr" "/lib" "/lib64" "/etc" "/proc" "/dev/urandom" ];
      read_write = [ "/tmp" "/sandbox" ];
    };
  };
};
```

`launch` is the structured, nonsecret form of the launch configuration; the
module serializes it to the upstream `launch_json` field. Existing declarations
may continue to set `launch_json` directly, but do not set both forms. Neither
form is a place for secrets. `policy.explicit` supplies this sandbox's
explicit policy. OpenShell adds the network grants for attached credential
registrations. Policy definitions can be reused as Nix values, but each sandbox
receives its own policy. CPU, memory, GPU, service, driver, and lifecycle settings
retain their generated provider types.

Sandbox creation requires access to the workload and trusted runtime images,
unless the operator already loaded them into the owner's Podman store. The
module does not build or preload images. This example declares a workload, not
a Fabric agent.

## Disposable NixOS validation

These checks cover our configuration and deployment wiring without changing host
services. They do not re-test OpenShell's policy enforcement or credential injection:

```sh
nix build path:.#checks.x86_64-linux.openshell-module-options --no-link
nix build path:.#checks.x86_64-linux.openshell-apply-runner --no-link
nix build path:.#checks.x86_64-linux.openshell-workspaces --no-link
nix build path:.#checks.x86_64-linux.openshell-workspaces-live --no-link
nix build path:.#checks.x86_64-linux.openshell-sandboxes-live --no-link
```

The fixture VM covers lifecycle behavior and failure recovery. The live VM uses
the packaged gateway, rootless Podman driver, and provider to create a workspace
and API/inference registrations over mTLS. It verifies secret rotation, missing
secret recovery, and retained state on attempted workspace removal. A separate
sandbox smoke check confirms that a declared workload starts and that removal
preserves its workspace.
See [the validation notes](nix/TESTING.md) for coverage and limits. See the
[identity and migration guide](nix/IDENTITY.md) before renaming declarations or
moving persistent state.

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
from upstream's [vm-runtime release](https://github.com/ai-openshell/openshell/releases/tag/vm-runtime),
plus locally built v0.1.12 helpers:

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
This firmware predates the current OpenShell release. Required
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
