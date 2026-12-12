{ lib, schema }:
let
  tofunixSchema = import ./tofunix-schema.nix { inherit lib schema; };
  gateway = "\${data.openshell_gateway.current.ref}";
  resourceKey =
    workspace: name: "w${toString (builtins.stringLength workspace)}_${workspace}_${name}";
  credentialEnv =
    kind: workspace: name:
    "OPENSHELL_CREDENTIAL_${
      builtins.substring 0 32 (
        builtins.hashString "sha256" (
          builtins.toJSON [
            kind
            workspace
            name
          ]
        )
      )
    }";
  registrations =
    kind: workspace:
    tofunixSchema.extendResource "openshell_${kind}" (
      { name, config, ... }: {
        options.credentialFile = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Absolute runtime file containing a nonempty API key, readable by the gateway owner. Its value never enters the Nix store. Trailing newlines are removed.";
        };
        config = lib.mkMerge [
          {
            name = lib.mkDefault name;
            gateway = lib.mkForce gateway;
            workspace = lib.mkForce "\${openshell_workspace.${workspace}.ref}";
          }
          (lib.mkIf (config.credentialFile != null) (
            if kind == "api" then
              {
                credential_env = lib.mkForce (credentialEnv kind workspace name);
              }
            else
              {
                server = {
                  type = lib.mkDefault "inference_server";
                  credential_env = lib.mkForce (credentialEnv kind workspace name);
                  credential_source = lib.mkDefault null;
                };
              }
          ))
        ];
      }
    );
  sandboxModel = import ./sandboxes.nix { inherit lib schema resourceKey; };
  runtimePath =
    path:
    lib.hasPrefix "/" path
    && path != "/nix/store"
    && !lib.hasPrefix "/nix/store/" path
    && !builtins.hasContext path
    && builtins.match "/[A-Za-z0-9_./-]+" path != null
    && lib.all (part: part != "" && part != "." && part != "..") (lib.tail (lib.splitString "/" path));
in
{
  type = tofunixSchema.extendResource "openshell_workspace" (
    { name, ... }: {
      options = {
        sandboxes = lib.mkOption {
          type = sandboxModel.type name;
          default = { };
          description = "Typed sandbox resources. Removal or replacement deletes sandbox files and history.";
        };
        credentials.api = lib.mkOption {
          type = registrations "api" name;
          default = { };
          description = "Typed API credential registrations owned by this workspace.";
        };
        credentials.inference = lib.mkOption {
          type = registrations "inference" name;
          default = { };
          description = "Typed model-inference registrations owned by this workspace.";
        };
      };
      config = {
        name = lib.mkDefault name;
        gateway = lib.mkForce gateway;
      };
    }
  );
  render =
    workspaces:
    let
      entries = lib.concatLists (
        lib.mapAttrsToList (
          workspace: w:
          lib.concatMap
            (
              kind:
              lib.mapAttrsToList (name: value: {
                inherit
                  kind
                  workspace
                  name
                  value
                  ;
                key = resourceKey workspace name;
                env = credentialEnv kind workspace name;
              }) w.credentials.${kind}
            )
            [
              "api"
              "inference"
            ]
        ) workspaces
      );
      credentials = map (entry: {
        inherit (entry) env;
        file = entry.value.credentialFile;
      }) (lib.filter (entry: entry.value.credentialFile != null) entries);
      resourcesFor =
        kind:
        builtins.listToAttrs (
          map (
            entry:
            lib.nameValuePair entry.key (
              tofunixSchema.clean (builtins.removeAttrs entry.value [ "credentialFile" ])
            )
          ) (lib.filter (entry: entry.kind == kind) entries)
        );
    in
    {
      resources = {
        openshell_workspace = lib.mapAttrs (
          _: w:
          tofunixSchema.clean (
            builtins.removeAttrs w [
              "credentials"
              "sandboxes"
            ]
          )
        ) workspaces;
        openshell_api = resourcesFor "api";
        openshell_inference = resourcesFor "inference";
        openshell_sandbox = tofunixSchema.resources (sandboxModel.render workspaces);
      };
      inherit credentials;
      assertions = sandboxModel.assertions workspaces ++ [
        {
          assertion =
            lib.all (
              w:
              lib.all (field: w.${field} == null || lib.isType "unset" w.${field}) [
                "count"
                "for_each"
                "provider"
              ]
            ) (builtins.attrValues workspaces)
            && lib.all (
              entry:
              lib.all (field: entry.value.${field} == null || lib.isType "unset" entry.value.${field}) [
                "count"
                "for_each"
                "provider"
              ]
            ) entries;
          message = "OpenShell singleton resources do not support count, for_each, or provider aliases.";
        }
        {
          assertion = lib.all (entry: builtins.match "[a-zA-Z0-9][a-zA-Z0-9_-]*" entry.name != null) entries;
          message = "OpenShell API and inference resource keys must be safe components.";
        }
        {
          assertion = lib.all (credential: runtimePath credential.file) credentials;
          message = "OpenShell credentialFile must be a canonical absolute runtime string path outside /nix/store, without Nix string context.";
        }
      ];
    };
}
