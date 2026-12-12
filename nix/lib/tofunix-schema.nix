{ lib, schema }:
let
  resourceType = kind: schema.config.generated.resource.${kind}.type.nestedTypes.right;
  clean =
    value:
    if builtins.isAttrs value then
      lib.mapAttrs (_: clean) (
        lib.filterAttrs (name: item: name != "_name" && !lib.isType "unset" item) value
      )
    else if builtins.isList value then
      map clean value
    else
      value;
  resources = value: clean value;
  extendResource =
    kind: module:
    let
      type = resourceType kind;
    in
    type.substSubModules (type.getSubModules ++ [ module ]);
in
{
  inherit
    resourceType
    clean
    resources
    extendResource
    ;
}
