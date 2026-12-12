# OpenShell declaration and state identity

OpenShell has three identity layers. Keep them distinct when changing a Nix declaration:

1. **Stable declaration keys** are the attribute names under `gateways`, `workspaces`, `credentials.api`, `credentials.inference`, and `sandboxes`. For example, `gateways.personal.workspaces.development`.
2. **Upstream names** are the `name` values sent to the provider. They default to their declaration key, but an explicit `name` may differ. Changing an upstream name is a resource identity change, not a cosmetic rename.
3. **Generated resource addresses** are OpenTofu map keys. A workspace address is `openshell_workspace.<workspace-key>`. API, inference, and sandbox addresses are `openshell_<kind>.w<workspace-key-length>_<workspace-key>_<child-key>`, where `<child-key>` is the credential or sandbox declaration key. These deterministic map keys are not a promise that arbitrary key renames are migrations.

Changing a workspace key changes its OpenTofu address and also changes derived API, inference, and sandbox addresses. Changing a credential or sandbox key changes its resource address. Changing an upstream `name` can make the provider treat the declaration as a different object even when the address is stable. Either kind of change may produce a create/delete or provider conflict. Do not assume OpenTofu will infer a rename.

## Safe rename or migration

Before changing a declaration key, upstream name, gateway identity, or state path:

1. Stop concurrent applies and back up the gateway's complete state directory, including `terraform.tfstate`, backups, lock metadata, and `.applied-*` markers. Keep the backup private to the gateway owner.
2. Inspect `tofu state list` and `tofu state show <address>` as that owner from `stateDir/<gateway>/`.
3. Prefer an explicit `tofu state mv <old-address> <new-address>` when the provider supports the intended identity. For a remote object rename, update the remote object separately if required; a local address move does not rename it upstream.
4. Validate the generated configuration and inspect a plan before the normal service applies. If a state move is unsupported, use a provider-documented import/migration or plan a separately approved teardown and recreation.
5. Restore the original configuration and state backup if the plan is unexpected. Never run destructive mode merely to make an address mismatch disappear.

Do not point two gateway configurations at the same state directory. Changing `services.openshell.stateDir` does not copy or migrate state.

## Lifecycle behavior

- Removing a **workspace declaration** fails closed. The normal provider mode retains workspace bindings and refuses deletion.
- Removing or replacing a **sandbox** is destructive: files and conversation history are removed. Set the generated `lifecycle.prevent_destroy = true` option to block such a change. Keep durable data on mounted storage.
- Disabling or removing a **gateway** stops its units but leaves OpenTofu state and upstream resources in place. Re-enabling the same stable identity can resume management when it uses the same state directory.
- Removing a credential registration does not imply that a sandbox is detached or that state should be deleted; inspect the provider plan before applying.

The workspace apply unit remains `openshell-<gateway>-workspaces.service` and is an operational interface used for retries and diagnostics.
