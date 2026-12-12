# OpenShell module validation

The checks run as Nix builds and disposable NixOS VMs. They do not activate services or change OpenTofu state on the host. Run Nix directly; CI does not install or depend on direnv.

## Scope of this suite

Add a test when it can fail because our packaging, Nix declarations, generated configuration, systemd wiring, credential-file transport, or persistent-state handling is wrong. Prefer evaluation and configuration assertions for those contracts. Keep live tests to a small number of integration smoke checks that confirm the packaged pieces work together.

Do not add a second OpenShell conformance suite. Filesystem and network enforcement, credential injection into requests, and other OpenShell runtime semantics belong to upstream. Policy coverage here checks that our module accepts and emits the intended policy, not that OpenShell enforces each rule. Credential coverage checks selection and secret transport, not external API behavior. Upstream's own package build checks remain enabled.

## Run the checks

1. Option and generated provider checks:

   ```sh
   nix build --no-link -L \
     .#checks.x86_64-linux.openshell-module-options \
     .#checks.x86_64-linux.openshell-apply-runner \
     .#checks.x86_64-linux.openshell-provider-options \
     .#checks.x86_64-linux.openshell-provider-options-freshness \
     .#checks.x86_64-linux.terraform-provider-openshell
   ```

2. Fixture lifecycle VM:

   ```sh
   nix build --no-link -L .#checks.x86_64-linux.openshell-workspaces
   ```

3. Packaged gateway/provider live workspace VM:

   ```sh
   nix build --no-link -L .#checks.x86_64-linux.openshell-workspaces-live
   ```

4. Image-backed sandbox VM:

   ```sh
   nix build --no-link -L .#checks.x86_64-linux.openshell-sandboxes-live
   ```

5. Release compatibility and package-platform evaluation:

   ```sh
   nix build --no-link -L \
     .#checks.x86_64-linux.release-compatibility \
     .#checks.x86_64-linux.package-platform-support
   ```

VM checks require an x86_64 Linux builder with accessible KVM. The sandbox check fetches fixed-output OCI inputs during the Nix build; its VM does not need registry access to pull images. A self-hosted integration runner needs Nix, a working x86_64 `/dev/kvm` readable and writable by the runner, and enough disk and memory for the VM and OCI layers. GitHub-hosted pull-request jobs run only fast checks; they never execute pull-request code on a self-hosted host. The KVM job runs only on pushes to `main` or manual dispatches targeting `main`. It verifies KVM access and fails rather than silently skipping.

## Coverage

`nix/tests/openshell-module-options.nix` evaluates the public module. It checks generated workspace, registration, and sandbox types; automatic names and references; service dependencies; private state paths; disabled gateways; OpenTofu validation for generated API, inference, and sandbox configuration; inline policy blocks; and named credential attachments. It rejects removed options, invalid resource fields, duplicate ports or owners, unsafe state paths, root owners, and overrides of managed gateway topology.

`nix/tests/openshell-apply-runner.nix` checks our extracted apply logic without a VM: unchanged-input skipping, credential rotation, partial failures, rollback, and rejection of empty or missing credential input before OpenTofu runs.

`nix/tests/openshell-workspaces.nix` uses fixture gateway and OpenTofu executables. Its VM checks automatic recovery when the credential file and its parent directory first appear after boot, gateway-before-apply ordering, owner-only state access, unchanged-config skipping across restart and reboot, configuration-triggered applies, retry after a partial failure, retained bindings on removal, retained state after disabling a gateway, and state-directory creation before user-unit activation. It also checks that sandbox declarations reach apply and can be removed without removing the workspace. The Python file beside this test is a NixOS test-driver script, not a deployed module helper.

`nix/tests/openshell-workspaces-live.nix` uses the packaged OpenShell gateway, Podman compute driver, and OpenTofu provider. It creates a workspace and API/inference registrations using generated mTLS credentials. It checks persistent identities, unchanged-config skipping, credential rotation through the user path unit, missing-secret recovery, and absence of raw secrets from generated configuration and OpenTofu state. It also verifies that attempted workspace removal fails without losing the workspace binding.

`nix/tests/openshell-sandboxes-live.nix` is a provisioning smoke check using the packaged gateway, provider, and Podman driver. It loads pinned 0.1.12 runtime images and a minimal Nix-built image through a test-only preload unit. It confirms that the declared `sleep` command starts, resources and selected credential references reach the configuration/state, unchanged inputs do not reapply or replace the container, and removing the sandbox retains the workspace and state directory. It contains no policy-enforcement probes or credential-backed requests.

The runtime and supervisor archive outputs are fixed by hashes. They are platform-specific archives selected from the upstream multi-platform manifests: sandbox index `sha256:df6123b3de3b546e669165facec25e66fd949da08ba458effb90e48746f20362` resolves to the x86_64 child `sha256:132883ef6eafca662b8774c82b747cb56e2a5376abf2727abb94a8b3e8dd2ccc`; supervisor index `sha256:3750e2cb0dfda4b7985cec1e3975520174483b42561517a6971d838c1f47916f` resolves to x86_64 child `sha256:0ba1ba8146511f1a12c132b80c81de812bcf149db08e6686a69b4c7884f34ea6`. The pinned runtime exposes `/openshell-sandbox`; the driver mounts it from the runtime image and launches the workload image with the supervisor binary. These paths and selected manifests were checked against upstream OpenShell 0.1.12 source and Quay manifest metadata.

## Limits

The live checks cover our Linux x86_64 integration with a small local fixture, not general image compatibility or OpenShell's security guarantees. Network and filesystem enforcement, credential rewriting, external services, and cross-platform runtime behavior are intentionally outside this suite. Tests use synthetic keys and never contact the `.invalid` endpoints.

The provider's destructive mode forbids workspace creation. The module uses normal mode, so deleting a workspace declaration intentionally fails the apply service. The sandbox test removes the sandbox while retaining its workspace; it does not bypass the separate workspace deletion guard.

Persistent OpenTofu state is never a build input. VMs create state under `/var/lib/openshell-nix` or the configured test directory.
