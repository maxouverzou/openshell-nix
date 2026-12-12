{
  lib,
  schema,
  resourceKey,
}:
let
  tofunixSchema = import ./tofunix-schema.nix { inherit lib schema; };
  kinds = [
    "api"
    "inference"
  ];
  providerRefs =
    workspace: selection:
    lib.concatMap (
      kind:
      map (name: "\${openshell_${kind}.${resourceKey workspace name}.ref}") (lib.unique selection.${kind})
    ) kinds;
  launchType = lib.types.submodule {
    options = {
      command = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        description = "Sandbox command and arguments.";
      };
      environment = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = { };
        description = "Nonsecret environment variables.";
      };
      binaries = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Executable paths allowed by the launch configuration.";
      };
      policy = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = { };
        description = "Structured runtime fallback policy.";
      };
      metadata = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = { };
        description = "Nonsecret launch metadata.";
      };
    };
  };
  isUnset = value: value == null || lib.isType "unset" value;
in
{
  type =
    workspace:
    tofunixSchema.extendResource "openshell_sandbox" (
      { name, config, ... }: {
        options = {
          credentials = lib.genAttrs kinds (
            kind:
            lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ ];
              description = "Names of this workspace's ${kind} credential registrations attached to this sandbox. Only explicitly selected registrations are attached.";
            }
          );
          launch = lib.mkOption {
            type = lib.types.nullOr launchType;
            default = null;
            description = "Structured, nonsecret sandbox launch configuration. Mutually exclusive with launch_json.";
          };
        };
        config = {
          name = lib.mkDefault name;
          gateway = lib.mkForce "\${data.openshell_gateway.current.ref}";
          workspace = lib.mkForce "\${openshell_workspace.${workspace}.ref}";
          owner = lib.mkForce "\${openshell_workspace.${workspace}.owner}";
          launch_json = lib.mkDefault null;
          providers = lib.mkIf (providerRefs workspace config.credentials != [ ]) (
            lib.mkAfter (providerRefs workspace config.credentials)
          );
        };
      }
    );
  render =
    workspaces:
    builtins.listToAttrs (
      lib.concatLists (
        lib.mapAttrsToList (
          workspace: w:
          lib.mapAttrsToList (
            name: sandbox:
            lib.nameValuePair (resourceKey workspace name) (
              builtins.removeAttrs
                (
                  sandbox
                  // lib.optionalAttrs (sandbox.launch != null) { launch_json = builtins.toJSON sandbox.launch; }
                )
                [
                  "credentials"
                  "launch"
                ]
            )
          ) w.sandboxes
        ) workspaces
      )
    );
  assertions =
    workspaces:
    lib.concatLists (
      lib.mapAttrsToList (
        workspace: w:
        lib.mapAttrsToList (name: sandbox: {
          assertion =
            builtins.match "[a-zA-Z0-9][a-zA-Z0-9_-]*" name != null
            && lib.all (
              kind:
              lib.all (credential: builtins.hasAttr credential w.credentials.${kind}) sandbox.credentials.${kind}
            ) kinds
            && (sandbox.launch == null || isUnset sandbox.launch_json)
            && lib.all (field: isUnset sandbox.${field}) [
              "count"
              "for_each"
              "provider"
            ];
          message = "OpenShell sandbox ${workspace}.${name} must use a safe key, select declared credentials, choose only one launch format, and omit count, for_each, and provider aliases.";
        }) w.sandboxes
      ) workspaces
    );
}
