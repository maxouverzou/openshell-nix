# Generated OpenShell provider options

`openshell-provider.nix` contains the Tofunix-generated Nix module options for the packaged OpenShell provider. This checked-in copy lets internal modules use the types without building the provider or extracting its schema during evaluation.

The file is generated output. Do not edit or format it manually.

## Regenerate the options

1. Update the provider and compatible OpenShell pins in `nix/releases.nix`, or the Tofunix input, when needed.

   The OpenShell source revision used for protobuf files must match NemoClaw's Cargo lockfile. Changes to that lockfile require an updated Cargo dependency hash. Nix records the Tofunix revision in `flake.lock`.

2. Run the update script from the repository root:

   ```sh
   bash nix/update-openshell-provider-options.sh
   ```

   The script builds `openshell-provider-options` and copies the generated provider module to the stable filename `nix/generated/openshell-provider.nix`.

3. Run the type, freshness, and upstream compatibility checks:

   ```sh
   nix build path:.#checks.x86_64-linux.openshell-provider-options \
     path:.#checks.x86_64-linux.openshell-provider-options-freshness \
     path:.#checks.x86_64-linux.release-compatibility --no-link
   ```

   The type check evaluates the checked-in module and validates its emitted configuration with OpenTofu. The freshness check compares the checked-in file byte-for-byte with regenerated output. The compatibility check reads the pinned upstream metadata, Cargo dependencies, image pins, and protobuf sources.

4. Review and commit the generated diff with the relevant source and lockfile changes.

## Generation process

`nix/openshell-provider-options.nix` calls `tofunixLib.generateOptions [ provider ]`. Tofunix installs the packaged provider from its local filesystem mirror, runs `tofu providers schema -json`, and converts the schema to Nix module options. The build does not contact NVIDIA's unpublished registry or a gateway. An initial build can fetch source archives, dependencies, and cached build outputs.

The original build output uses a versioned filename. The update script copies that file unchanged to a stable filename, so internal imports do not depend on the provider version. It copies only the provider module, not the generated directory's `default.nix`.

These options belong to Tofunix's module system, not directly to the host NixOS option namespace. The generated module needs the base Tofunix module, which supplies options such as `generated` and `terraform`. The NixOS module reuses the generated workspace type and evaluates both modules together in a separate context to emit OpenTofu configuration. The snapshot itself does not deploy resources.

Generator reference: [Tofunix usage](https://tofunix.projects.tf/usage/).
