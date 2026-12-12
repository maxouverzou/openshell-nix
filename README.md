# OpenShell on Nix

Nix packages for [OpenShell](https://github.com/ai-openshell/openshell), pinned to v0.1.12.

## Packages

Package assembly is in `nix/packages/default.nix`; release and runtime pins are in `nix/releases.nix`. OpenShell binaries target Linux; the bundled VM runtime targets x86_64 Linux.

`terraform-provider-openshell` packages NemoClaw's OpenTofu provider for Linux and Apple Silicon Darwin, including a local provider mirror for offline initialization.

The `openshell-provider-options` package generates typed Tofunix options. A [checked-in snapshot and regeneration guide](nix/generated/README.md) keep normal evaluation independent of provider builds.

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

These are Linux binary packages, not container/guest images. Installing a
supervisor or sandbox binary on the host does not automatically install it into
a sandbox image. `openshell-server` is a library used by the gateway, not a
separate service executable. Packages alone do not configure a working host;
the optional NixOS module below manages the native gateway/Podman setup.

## NixOS module

`nixosModules.default` (also exported as `nixosModules.openshell`) runs named
native OpenShell gateways, each for one existing normal user with rootless
Podman. It is opt-in and does not enable Podman merely because the module is
imported.

Add the input to your flake and the module to your existing host's module list:

```nix
# In your flake inputs:
inputs.openshell-nix.url = "github:maxouverzou/openshell-nix";

# In your nixpkgs.lib.nixosSystem call:
modules = [
  inputs.openshell-nix.nixosModules.default
  ./configuration.nix
];
```

In `configuration.nix` (replace `alice` with your account):

```nix
{
  virtualisation.podman.enable = true;
  users.users.alice.isNormalUser = true;
  users.users.bob.isNormalUser = true;

  services.openshell.gateways = {
    personal = {
      user = "alice";
      enrollment.enable = true;
      # port defaults to 17670
    };
    experiments = {
      user = "bob";
      port = 17671;
      enrollment.enable = true;
    };
  };
}
```

Each named instance installs its configured CLI, enables lingering for its owner,
and starts `openshell-<name>-gateway.service` after that user's Podman API. The
preload unit deliberately uses the owner's normal Podman XDG configuration and
storage so images are visible through that same API; only gateway XDG
config/state/data and TLS/JWT identity are isolated under
`~/.local/state/openshell-instances/<name>/`; the regular CLI remains in the normal
XDG directories. Names are stable identities. Set `enrollment.enable = true` to
opt in to bounded, owner-user CLI enrollment from the gateway's runtime-generated
mTLS identity; it does not add/select a gateway or modify `active_gateway`. With
enrollment disabled (the default), no system registration metadata is installed.
The gateway defaults to authenticated TLS at **`https://127.0.0.1:17670`**,
selects Podman explicitly, and pins the trusted v0.1.7 sandbox/supervisor images
by digest. It does not open firewall
ports or change unrelated rootful Podman/Docker services. Only the selected user
runs this gateway; the module does not create an account or grant shared access.

After rebuilding NixOS, run these commands **as the selected user**, not root:

```sh
# Also useful on first activation, before the next login/reboot:
systemctl --user daemon-reload
systemctl --user start openshell-personal-gateway
systemctl --user status openshell-personal-gateway

# With enrollment enabled as above, target the automatic registration explicitly:
openshell --gateway personal status --output json

# Optional smoke workload; no model-provider credentials needed.
openshell --gateway personal sandbox create --name smoke --from docker.io/library/alpine:3.22.2 \
  --detach -- /bin/sh -c 'sleep 600'
openshell --gateway personal sandbox exec smoke --no-tty -- id
openshell --gateway personal sandbox delete smoke
```

Without preloaded images, sandbox creation needs registry access. Policies and
workload lifecycle remain operator-managed. Provider management is optional as
shown below; no API keys or private keys belong in Nix configuration or the Nix store.

### Module options and operational limits

Options below are under `services.openshell.gateways.<name>`. Their declarations,
types and descriptions are in [`modules/openshell.nix`](modules/openshell.nix).

| Option | Purpose |
| --- | --- |
| `enable` | Enable this instance; defaults to `true`. |
| `user` | Required existing normal, non-root account owning the gateway and Podman store. |
| `port` | Loopback TLS port; defaults to `17670`. |
| `package` | CLI package; defaults to this repository's recipe using the host's Nixpkgs. |
| `gatewayPackage` | Matching native gateway package. |
| `settings` | Nonsecret upstream schema-v2 TOML overrides; managed topology cannot be overridden. |
| `imageArchives` | Optional archives to preload into the owner's normal Podman store. |
| `enrollment.enable` | Automatically register/provision the owner's CLI; defaults to `false`. |
| `providers` | Named providers with nonsecret type/config and runtime credential file paths. |
| `profiles` | Named nonsecret custom profile definitions. |
| `policies` | Named complete public upstream policy documents exported for explicit selection. |

### Declarative policy files

Each `policies.<name>` is a complete upstream policy document, not an overlay
on OpenShell's restrictive fallback. Nothing is selected or granted merely by
declaring it. For example, for the purpose-built Nix Pi image:

```nix
services.openshell.gateways.t3.policies.pi-nix = {
  version = 1;
  filesystem_policy = {
    include_workdir = true;
    read_only = [ "/bin" "/usr" "/lib" "/proc" "/dev/urandom" "/etc" "/var/log" "/nix/store" ];
    read_write = [ "/tmp" "/dev/null" ];
  };
  landlock.compatibility = "best_effort";
};
```

After applying the NixOS configuration, the gateway owner can explicitly use it:

```sh
openshell --gateway t3 sandbox create --name pi-nix \
  --from localhost/pi-agent:nix \
  --policy /etc/openshell/gateways/t3/policies/pi-nix.yaml \
  --no-auto-providers --detach -- /bin/sleep 300
```

This provider-free startup example uses sleep as a smoke workload; it is not a
Pi startup, inference, or network-access test. `/bin/node` resolves into the image's Nix store; allowing `/bin` alone does not
allow its symlink target. The broad read/execute grant covers the **container's**
store, not the host store unless separately mounted. It is an explicit tradeoff
for this image, not a module default; tailor paths and Landlock compatibility to
your workload. Provider rules still compose normally upstream; this file does
not suppress them or fix profile binary-path matching.

Policy names must be safe path components (letters, digits, `_`, `-`, starting
with a letter or digit). Enabled gateways export to
`/etc/openshell/gateways/<gateway>/policies/<name>.yaml`, independently of
CLI enrollment. Disabled gateways and empty policy sets export no files.
Files and their Nix store sources are public: **never put secrets in policies**.
The module checks only JSON-compatible Nix structure, not the upstream schema;
semantic validation happens when OpenShell consumes the document. OpenShell
0.1.7 has no CLI `policy validate` command.

The module neither publishes policies to the gateway API nor sets a CLI default,
attaches policies, or manages sandbox lifecycle. Updating or removing a file
changes the artifact only, not saved or running sandboxes; explicitly create or
manage sandboxes using the desired policy. Existing sandboxes retain their own
runtime state. No fallback grants, including `/nix/store`, are added.


### Declarative providers

```nix
services.openshell.gateways.personal = {
  user = "alice";
  enrollment.enable = true;
  providers.example = {
    type = "openai";
    credentialFiles.OPENAI_API_KEY = "/run/secrets/openshell-openai";
    # config = { SOME_NONSECRET_KEY = "value"; };
    # adopt = true; # explicitly permit takeover of a matching existing provider
  };
  # profiles.my-profile = { id = "my-profile"; display_name = "My profile"; ...; };
};
```

`credentialFiles` values are **strings** naming absolute runtime files, not Nix
paths or secret contents. Provision them with any secret manager, readable only
by the gateway owner; the CLI rejects store targets, nonregular, empty or
non-UTF-8 files. It preserves the exact UTF-8 bytes, **including trailing
newlines**. All provider `config` values and profile definitions are public Nix
store data: never put secrets there. Provider `config` values must be nonempty;
whitespace is preserved, not trimmed. The gateway treats an empty update as key
deletion. The patched CLI passes only file paths in
argv and sends values over authenticated TLS; upstream OpenShell persists them
in its encrypted gateway database (and manages the associated KEK). No extra
module-generated secret copy or credential hash is stored. Protect gateway state,
process memory and secret files accordingly.

The owner-context `openshell-personal-providers.service` runs after enrollment,
requires authenticated status at the configured loopback HTTPS endpoint, ignores
inherited OpenShell endpoint/insecure overrides, and selects the default workspace
explicitly without changing active gateway selection. The package override must
include this repository's `--credential-file` CLI patch. Provisioning by a system
service cannot be ordered directly with `After=` in a user service. The user
unit still starts at login/linger boot, so it can fail if secrets aren't ready;
the provisioner must subsequently trigger the system-to-user handoff below.
Missing/unreadable/empty files fail visibly. Manual recovery remains available:
run `systemctl --user start openshell-personal-providers.service` as the owner.
Every successful invocation refreshes declared credentials because they cannot be
safely compared. The oneshot does not restart the gateway or workloads, and
existing sandboxes may need a separately planned reconnect/recreation to pick up
changes. Unit configuration changes do not automatically restart it.

#### Automatic refresh via a provisioner hook

For every enabled gateway with providers or profiles the module exposes the
system unit `openshell-<gateway>-providers-refresh.service`. It runs as the
owner, connects to that user's lingering systemd manager and **waits** for the
user provider reconciliation to finish. It is not enabled at boot by default
and does not watch files. A provisioner must publish all files first and then
run `systemctl restart openshell-personal-providers-refresh.service`; propagate
its failure and retry after correcting provisioning. Use `restart`, not `start`:
the system unit remains active after success for NixOS activation hooks. The
user manager must already be running (`user@UID.service`, linger is enabled by
this module); if it isn't, the hook fails rather than starting with missing
secrets. Serialize provisioning and hook calls: systemd can coalesce simultaneous
restart jobs, so publish the complete generation before triggering, and do not
publish the next generation until the previous hook completes. The reconciler's
existing lock serializes actual reconciliations, including manual invocations.
No timestamp or credential hash is used to infer what was applied.

For example, with sops-nix (replace name, owner and UID with your host's values):

```nix
sops.secrets.openshell-openai = {
  owner = "alice";
  restartUnits = [ "openshell-personal-providers-refresh.service" ];
};
# Arm the hook on boot, after the user's manager and systemd-based sops install.
# For activation-script sops, provisioning occurs before normal boot units.
systemd.services.openshell-personal-providers-refresh = {
  wantedBy = [ "multi-user.target" ];
  after = [ "user@1000.service" "sops-install-secrets.service" ];
  requires = [ "user@1000.service" ];
};
```

Ensure the secret is readable by the owner and all provider files are ready
before the hook starts; adjust ordering for the actual provisioner. After the
first deployment, explicitly start the system hook once if it wasn't started by
the switch; inspect both system and user unit status. sops-nix `restartUnits`
is a NixOS activation integration, not a general watcher of arbitrary edits:
verify its behavior against your pinned sops-nix and NixOS versions. In
particular the pinned NixOS activation-script restart-list interface warns it
is deprecated for removal in 26.11. If a hook fails and is inactive, re-arm it
with a successful explicit restart after fixing the source; do not assume an
inactive unit is restarted by a later activation. An external manager that
rotates outside NixOS activation must invoke the hook itself. Atomic symlink
replacement is supported because the file is opened afresh on reconciliation;
no `systemd.path` target watch is claimed to track symlink generations.

An existing same-name provider is never taken over without `adopt = true`; even
then type and credential/config key sets must match. Managed identities and key
sets are checked; changing type or key sets requires separate manual migration.
Removing a declaration retains the provider, its credentials, its attachments,
and its ownership record. Back up the nonsecret owner records under
`~/.local/state/openshell-instances/<name>/providers-owner.json` with gateway
state. If a mutation succeeds but its response or ownership write fails, the
outcome is uncertain: inspect the gateway and deliberately resolve the ownership
conflict before retrying. Do not delete ownership records casually.

Profile definitions use the v0.1.12 JSON profile schema, are keyed by matching
`id`, and must not include `resource_version`: the reconciler imports absent
profiles and supplies the current version for updates. It refuses to take over
existing unmanaged profiles, and detects modifications to the exported managed
profile. Removal retains profiles. Built-in/global profile name collisions are
refused. Changes and profiles should be validated against the pinned CLI. Provider
list/get exposes credential and config **keys**, not config values or profile
scope; external edits to config values or same-type profile binding cannot be
fully detected. The last applied nonsecret config is recorded; reconciliation
reapplies declared values. This is not complete drift protection or a concurrency
transaction with other API clients. No generic AWS signing proxy is provided.
Focused fake-CLI tests do not prove live gateway/profile compatibility.

An empty `services.openshell.gateways` set does nothing. Enabled names must be safe and ports and users must be unique; users
must be existing normal non-root accounts. Each enabled Podman store owner must
be distinct. Ports default to 17670 (choose another if a local service collides).
Legacy singleton options are removed with no alias, migration or legacy-state
deletion. Enrollment is opt-in, targets the named alias, and never writes
`active_gateway`. Existing conflicting user metadata/bundles and modified managed
credentials are safely refused; a valid managed bundle refreshes when source hashes
change, preserving private ownership/modes. Disabling an instance removes its
managed metadata/units but retains TLS/JWT/database/client credentials and
workloads for re-enable. This supports only local loopback TLS gateways using
rootless Podman; VM and Kubernetes backends are not yet supported. The
`openshell-module-options` check forces NixOS evaluation
and tests assertions, defaults, disabled instances and enrollment metadata.

For example, set
`services.openshell.gateways.personal.settings.openshell.drivers.podman.default_image` to a desired
workload image. The module supports **Podman, loopback binding and TLS only**;
configuration assertions reject other backends, plaintext and explicit socket
paths. Socket discovery uses the selected user's runtime directory, so no fixed
UID is required. It relies on NixOS's existing Podman/subordinate-ID setup.

For offline operation, supply `imageArchives` and override image references in
`settings` to the exact versioned names/tags preserved by those archives. Do not
assume a Docker archive preserves registry digest lookup after loading. The
[integration test](tests/podman-node.nix) demonstrates this arrangement with
[fixed-output image fetches](tests/images.nix). Images are reloaded after reboot;
there is no automatic image, identity or workload deletion when disabling the
module. Publisher-signature verification is not provided.

Instance state, configuration, gateway caches and TLS/JWT identity live under
`~/.local/state/openshell-instances/<name>`. Client enrollment remains under
`~/.config/openshell`, and rootless container storage uses the owner's normal
Podman storage directory.
Back up database, encryption key, TLS/JWT identity and relevant volumes together.
Nix generation rollback does **not** roll back database state. Do not delete or
regenerate partial identity state to work around a failed service. Inspect logs
with `journalctl --user -u openshell-personal-gateway -u openshell-personal-enrollment -u openshell-personal-images -u podman`.

To select a default yourself, run `openshell gateway select personal`. Enrollment
never selects it for you. Conflicting or modified credentials cause the enrollment
unit to fail without stopping the gateway. Interrupted credential transactions
with staging/backup directories are refused for manual inspection rather than
automatically repaired or overwritten.

The module is runtime-tested on **x86_64 Linux with this repository's Nixpkgs
pin**. Other host pins, architectures and kernel configurations need validation.
OpenShell requires cgroups v2, usable rootless namespaces, Landlock ABI 3+ and
seccomp user-notification support; kernel version alone is not proof of support.
Docker, Kubernetes, VM, GPU, remote exposure and automatic workload restart are
outside this module's supported scope. Changing the selected user does not
migrate the previous user's state. Package overrides must retain matching
CLI/gateway/runtime-image versions.

## Disposable NixOS validation

An experimental `x86_64-linux` VM test exercises a native gateway with rootless
Podman through the public NixOS module above. Test-only images, policies and
network fixtures remain in the test host; running the test does not configure
the machine running it.

```sh
# path:. also includes newly created, not-yet-tracked test files.
nix build path:.#checks.x86_64-linux.release-identity -L
nix build path:.#checks.x86_64-linux.openshell-podman -L
```

The VM runs without external networking or provider credentials. Runtime images
are fetched at build time from immutable release digests and loaded into the
selected user's Podman store. Image content is pinned; publisher signatures are
not independently verified by this test. Running the VM test requires Linux KVM
access and a Nix builder advertising `kvm` and `nixos-test`.

The VM suite also verifies that personal enrollment preserves a pre-existing
user-selected independent gateway, and that enrollment refuses conflicting user
metadata or credential bundles without changing them. See [the test guide](docs/testing-openshell.md)
for scenario details, validation results, and remaining limitations. The [setup research](docs/research/openshell-nixos-setup.md)
explains the architecture and automation boundaries. A passing package-version
check alone does not establish working sandbox execution or security enforcement.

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
