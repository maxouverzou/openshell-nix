{ lib, schema }:
let
  tofunixSchema = import ./tofunix-schema.nix { inherit lib schema; };
in
{
  type = tofunixSchema.extendResource "openshell_workspace" (
    { name, ... }: {
      config = {
        name = lib.mkDefault name;
        gateway = lib.mkForce "\${data.openshell_gateway.current.ref}";
      };
    }
  );
  render = workspaces: {
    resources.openshell_workspace = lib.mapAttrs (_: w: tofunixSchema.clean w) workspaces;
    assertions = [
      {
        assertion = lib.all (
          w: lib.all (field: w.${field} == null || lib.isType "unset" w.${field}) [
            "count" "for_each" "provider"
          ]
        ) (builtins.attrValues workspaces);
        message = "OpenShell singleton resources do not support count, for_each, or provider aliases.";
      }
    ];
  };
}
