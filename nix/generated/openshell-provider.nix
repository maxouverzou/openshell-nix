{ lib, options, config, ... }:
let
  inherit (lib) mkOption mkOptionType types isType literalExpression hasPrefix hasSuffix;
  unsetType = mkOptionType {
    name = "unset";
    description = "unset";
    descriptionClass = "noun";
    check = isType "unset";
  };
  unset = {
    _type = "unset";
  };
  unsetOr = typ:
    (types.either unsetType typ)
    // {
      inherit (typ) description getSubOptions;
    };
  mkUnsetOption = args:
    mkOption args
    // {
      type = unsetOr args.type;
      default = args.default or unset;
      defaultText = literalExpression "unset";
    };
  referenceType = mkOptionType {
    name = "reference";
    description = "reference";
    descriptionClass = "noun";
    check = val: (builtins.isString val || val ? __toString) && hasPrefix "\${" (builtins.toString val) && hasSuffix "}" (builtins.toString val);
  };
in
rec {
  _file = "generated openshell provider";
  config.terraform.required_providers.openshell = {
    source = "nvidia.github.io/nemoclaw/openshell";
    version = "0.1.0-dev.4be553fef93c";
  };
  config.generated.provider."openshell" = mkUnsetOption {
    type = types.attrsOf (types.submodule ({ name, ... }: {
      _file = "generated openshell provider";
      options = {
        _name = mkOption {
          internal = true;
          type = types.str;
          default = name;
        };
        _version = mkOption {
          internal = true;
          type = types.str;
          default = "0.1.0-dev.4be553fef93c";
        };
        alias = mkUnsetOption {
          type = types.str;
          default = if name != "default" then name else unset;
          description = ''
            Alias for this terraform provider. Automatically set to "${name}".
          '';
        };
        id = mkOption {
          readOnly = true;
          type = types.str;
          default = "\${openshell.${name}}";
          defaultText = literalExpression "\"\${openshell.${name}}\"";
          description = ''
            ID of provider, read only. Only returns a terraform reference string.
          '';
        };
        "destroy" = mkUnsetOption {
          type = (types.nullOr (types.either referenceType (types.bool)));
          description = "Permit removing this provider's objects during explicit teardown.";

        };

      };
    }));
    description = "empty";
  };

  # required for looking up the suboptions
  config.generated = {
    resource = {
      "openshell_api" = mkUnsetOption {
        type = types.attrsOf (types.submodule ({ name, ... }: {
          _file = "generated openshell provider";
          options = {
            _name = mkOption {
              internal = true;
              type = types.str;
              default = name;
            };
            count = mkUnsetOption {
              type = types.either referenceType types.int;
              description = ''
                Used to create multiple instances of this resource/data.
              '';
            };
            for_each = mkUnsetOption {
              type = types.oneOf [ referenceType (types.attrsOf types.str) (types.listOf types.str) ];
              description = ''
                Used to create multiple instances of this resource/data from a map or set.
              '';
            };
            depends_on = mkUnsetOption {
              type = types.listOf (types.coercedTo types.attrs builtins.toString types.str);
              description = ''
                Explicit dependency references. Use this to declare hidden dependencies that OpenTofu cannot automatically infer.
              '';
            };
            provider = mkUnsetOption {
              type = types.str;
              example = "aws.west";
              description = ''
                Provider reference for selecting a non-default provider configuration.
              '';
            };

            lifecycle = mkUnsetOption {
              type = types.submodule {
                options = {
                  create_before_destroy = mkUnsetOption {
                    type = types.bool;
                    description = ''
                      When `true`, the new replacement object is created first before destroying the old one.
                    '';
                  };
                  prevent_destroy = mkUnsetOption {
                    type = types.either referenceType types.bool;
                    description = ''
                      When `true`, OpenTofu will reject any plan that would destroy this resource.
                    '';
                  };
                  ignore_changes = mkUnsetOption {
                    type = types.either (types.enum [ "all" ]) (types.listOf types.str);
                    description = ''
                      List of attribute names to ignore during updates, or "all" to ignore all attributes.
                    '';
                  };
                  replace_triggered_by = mkUnsetOption {
                    type = types.listOf types.str;
                    description = ''
                      List of resource or attribute references that trigger replacement of this resource when changed.
                    '';
                  };
                  preconditions = mkUnsetOption {
                    type = types.listOf (types.submodule {
                      options = {
                        condition = mkOption {
                          type = types.either referenceType types.str;
                          description = ''
                            A condition expression that must evaluate to true for the check to pass.
                          '';
                        };
                        error_message = mkOption {
                          type = types.str;
                          description = ''
                            Error message displayed when the condition evaluates to false.
                          '';
                        };
                      };
                    })
                    ;
                    description = ''
                      Preconditions that must be met before applying changes.
                    '';
                  };
                  postconditions = mkUnsetOption {
                    type = types.listOf (types.submodule {
                      options = {
                        condition = mkOption {
                          type = types.either referenceType types.str;
                          description = ''
                            A condition expression that must evaluate to true for the check to pass.
                          '';
                        };
                        error_message = mkOption {
                          type = types.str;
                          description = ''
                            Error message displayed when the condition evaluates to false.
                          '';
                        };
                      };
                    })
                    ;
                    description = ''
                      Postconditions that must be met after applying changes.
                    '';
                  };
                  destroy = mkUnsetOption {
                    type = types.bool;
                    description = ''
                      When `false`, OpenTofu will "forget" the resource instead of destroying it.
                    '';
                  };
                  enabled = mkUnsetOption {
                    type = types.either referenceType types.bool;
                    description = ''
                      Controls whether a resource is created and managed by OpenTofu.
                      When `false`, the resource is excluded as if it did not exist.
                    '';
                  };
                };
              };
              description = ''
                Lifecycle customizations for this resource.
              '';
            };

            "auth_style" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "binaries" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "credential_digest" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "credential_env" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "endpoints" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "gateway" = mkOption {
              type = (types.nullOr (types.either referenceType (types.submodule {
                options = {
                  credential_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  endpoint = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  kubernetes = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  tls_ca_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  tls_certificate_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  tls_key_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  type = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                };
              })));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "generation" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "header_name" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "id" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "name" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "path_template" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "policy_authority" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "ref" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.submodule {
                options = {
                  generation = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  id = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  name = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  owner = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  registration = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  type = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  workspace = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                };
              })));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "registration" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "sandbox_env" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "workspace" = mkOption {
              type = (types.nullOr (types.either referenceType (types.submodule {
                options = {
                  name = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  owner = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  type = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                };
              })));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };

            "mcp" = mkUnsetOption {
              type =
                let
                  mod = (types.submodule {
                    options = {

                      "rules" = mkUnsetOption {
                        type =
                          let
                            mod = (types.submodule {
                              options = {

                                "allow" = mkOption {
                                  type =
                                    let
                                      mod = (types.submodule {
                                        options = {
                                          "method" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.str)));
                                            description = "HTTP or RPC method.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };
                                          "path" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.str)));
                                            description = "HTTP path glob.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };

                                          "params" = mkUnsetOption {
                                            type =
                                              let
                                                mod = (types.submodule {
                                                  options = {
                                                    "any" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                                                      description = "Nonempty list of nonempty glob strings.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };
                                                    "value" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.str)));
                                                      description = "The value itself, instead of the other attributes.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };


                                                  };
                                                });
                                                block = types.attrsOf mod;
                                              in
                                              types.either block (types.listOf block);
                                            description = "";
                                            apply = val:
                                              if isType "unset" val then val else
                                              let
                                                blocks = if builtins.isList val then val else [ val ];
                                                count = builtins.foldl' (total: item: total + builtins.length (builtins.attrNames item)) 0 blocks;
                                              in
                                              if count >= 0 && (0 == 0 || count <= 0)
                                              then val
                                              else throw ("Nested block 'params' expects 0..unbounded blocks; got " + toString count);
                                          };
                                          "tool" = mkUnsetOption {
                                            type =
                                              let
                                                mod = (types.submodule {
                                                  options = {
                                                    "any" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                                                      description = "Nonempty list of nonempty glob strings.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };
                                                    "value" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.str)));
                                                      description = "The value itself, instead of the other attributes.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };


                                                  };
                                                });
                                                block = mod;
                                              in
                                              types.either block (types.listOf block);
                                            description = "";
                                            apply = val:
                                              if isType "unset" val then val else
                                              let
                                                blocks = if builtins.isList val then val else [ val ];
                                                count = builtins.length blocks;
                                              in
                                              if count >= 0 && (1 == 0 || count <= 1)
                                              then val
                                              else throw ("Nested block 'tool' expects 0..1 blocks; got " + toString count);
                                          };

                                        };
                                      });
                                      block = mod;
                                    in
                                    types.either block (types.listOf block);
                                  description = "";
                                  apply = val:
                                    if isType "unset" val then val else
                                    let
                                      blocks = if builtins.isList val then val else [ val ];
                                      count = builtins.length blocks;
                                    in
                                    if count >= 1 && (1 == 0 || count <= 1)
                                    then val
                                    else throw ("Nested block 'allow' expects 1..1 blocks; got " + toString count);
                                };

                              };
                            });
                            block = mod;
                          in
                          types.either block (types.listOf block);
                        description = "";
                        apply = val:
                          if isType "unset" val then val else
                          let
                            blocks = if builtins.isList val then val else [ val ];
                            count = builtins.length blocks;
                          in
                          if count >= 0 && (9223372036854775807 == 0 || count <= 9223372036854775807)
                          then val
                          else throw ("Nested block 'rules' expects 0..9223372036854775807 blocks; got " + toString count);
                      };

                    };
                  });
                  block = mod;
                in
                types.either block (types.listOf block);
              description = "";
              apply = val:
                if isType "unset" val then val else
                let
                  blocks = if builtins.isList val then val else [ val ];
                  count = builtins.length blocks;
                in
                if count >= 0 && (1 == 0 || count <= 1)
                then val
                else throw ("Nested block 'mcp' expects 0..1 blocks; got " + toString count);
            };
            "rest" = mkUnsetOption {
              type =
                let
                  mod = (types.submodule {
                    options = {

                      "rules" = mkUnsetOption {
                        type =
                          let
                            mod = (types.submodule {
                              options = {

                                "allow" = mkOption {
                                  type =
                                    let
                                      mod = (types.submodule {
                                        options = {
                                          "method" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.str)));
                                            description = "HTTP or RPC method.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };
                                          "path" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.str)));
                                            description = "HTTP path glob.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };

                                          "params" = mkUnsetOption {
                                            type =
                                              let
                                                mod = (types.submodule {
                                                  options = {
                                                    "any" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                                                      description = "Nonempty list of nonempty glob strings.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };
                                                    "value" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.str)));
                                                      description = "The value itself, instead of the other attributes.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };


                                                  };
                                                });
                                                block = types.attrsOf mod;
                                              in
                                              types.either block (types.listOf block);
                                            description = "";
                                            apply = val:
                                              if isType "unset" val then val else
                                              let
                                                blocks = if builtins.isList val then val else [ val ];
                                                count = builtins.foldl' (total: item: total + builtins.length (builtins.attrNames item)) 0 blocks;
                                              in
                                              if count >= 0 && (0 == 0 || count <= 0)
                                              then val
                                              else throw ("Nested block 'params' expects 0..unbounded blocks; got " + toString count);
                                          };
                                          "tool" = mkUnsetOption {
                                            type =
                                              let
                                                mod = (types.submodule {
                                                  options = {
                                                    "any" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                                                      description = "Nonempty list of nonempty glob strings.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };
                                                    "value" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.str)));
                                                      description = "The value itself, instead of the other attributes.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };


                                                  };
                                                });
                                                block = mod;
                                              in
                                              types.either block (types.listOf block);
                                            description = "";
                                            apply = val:
                                              if isType "unset" val then val else
                                              let
                                                blocks = if builtins.isList val then val else [ val ];
                                                count = builtins.length blocks;
                                              in
                                              if count >= 0 && (1 == 0 || count <= 1)
                                              then val
                                              else throw ("Nested block 'tool' expects 0..1 blocks; got " + toString count);
                                          };

                                        };
                                      });
                                      block = mod;
                                    in
                                    types.either block (types.listOf block);
                                  description = "";
                                  apply = val:
                                    if isType "unset" val then val else
                                    let
                                      blocks = if builtins.isList val then val else [ val ];
                                      count = builtins.length blocks;
                                    in
                                    if count >= 1 && (1 == 0 || count <= 1)
                                    then val
                                    else throw ("Nested block 'allow' expects 1..1 blocks; got " + toString count);
                                };

                              };
                            });
                            block = mod;
                          in
                          types.either block (types.listOf block);
                        description = "";
                        apply = val:
                          if isType "unset" val then val else
                          let
                            blocks = if builtins.isList val then val else [ val ];
                            count = builtins.length blocks;
                          in
                          if count >= 0 && (9223372036854775807 == 0 || count <= 9223372036854775807)
                          then val
                          else throw ("Nested block 'rules' expects 0..9223372036854775807 blocks; got " + toString count);
                      };

                    };
                  });
                  block = mod;
                in
                types.either block (types.listOf block);
              description = "";
              apply = val:
                if isType "unset" val then val else
                let
                  blocks = if builtins.isList val then val else [ val ];
                  count = builtins.length blocks;
                in
                if count >= 0 && (1 == 0 || count <= 1)
                then val
                else throw ("Nested block 'rest' expects 0..1 blocks; got " + toString count);
            };

          };
        }));
        description = "empty";
      };
      "openshell_gateway_storage" = mkUnsetOption {
        type = types.attrsOf (types.submodule ({ name, ... }: {
          _file = "generated openshell provider";
          options = {
            _name = mkOption {
              internal = true;
              type = types.str;
              default = name;
            };
            count = mkUnsetOption {
              type = types.either referenceType types.int;
              description = ''
                Used to create multiple instances of this resource/data.
              '';
            };
            for_each = mkUnsetOption {
              type = types.oneOf [ referenceType (types.attrsOf types.str) (types.listOf types.str) ];
              description = ''
                Used to create multiple instances of this resource/data from a map or set.
              '';
            };
            depends_on = mkUnsetOption {
              type = types.listOf (types.coercedTo types.attrs builtins.toString types.str);
              description = ''
                Explicit dependency references. Use this to declare hidden dependencies that OpenTofu cannot automatically infer.
              '';
            };
            provider = mkUnsetOption {
              type = types.str;
              example = "aws.west";
              description = ''
                Provider reference for selecting a non-default provider configuration.
              '';
            };

            lifecycle = mkUnsetOption {
              type = types.submodule {
                options = {
                  create_before_destroy = mkUnsetOption {
                    type = types.bool;
                    description = ''
                      When `true`, the new replacement object is created first before destroying the old one.
                    '';
                  };
                  prevent_destroy = mkUnsetOption {
                    type = types.either referenceType types.bool;
                    description = ''
                      When `true`, OpenTofu will reject any plan that would destroy this resource.
                    '';
                  };
                  ignore_changes = mkUnsetOption {
                    type = types.either (types.enum [ "all" ]) (types.listOf types.str);
                    description = ''
                      List of attribute names to ignore during updates, or "all" to ignore all attributes.
                    '';
                  };
                  replace_triggered_by = mkUnsetOption {
                    type = types.listOf types.str;
                    description = ''
                      List of resource or attribute references that trigger replacement of this resource when changed.
                    '';
                  };
                  preconditions = mkUnsetOption {
                    type = types.listOf (types.submodule {
                      options = {
                        condition = mkOption {
                          type = types.either referenceType types.str;
                          description = ''
                            A condition expression that must evaluate to true for the check to pass.
                          '';
                        };
                        error_message = mkOption {
                          type = types.str;
                          description = ''
                            Error message displayed when the condition evaluates to false.
                          '';
                        };
                      };
                    })
                    ;
                    description = ''
                      Preconditions that must be met before applying changes.
                    '';
                  };
                  postconditions = mkUnsetOption {
                    type = types.listOf (types.submodule {
                      options = {
                        condition = mkOption {
                          type = types.either referenceType types.str;
                          description = ''
                            A condition expression that must evaluate to true for the check to pass.
                          '';
                        };
                        error_message = mkOption {
                          type = types.str;
                          description = ''
                            Error message displayed when the condition evaluates to false.
                          '';
                        };
                      };
                    })
                    ;
                    description = ''
                      Postconditions that must be met after applying changes.
                    '';
                  };
                  destroy = mkUnsetOption {
                    type = types.bool;
                    description = ''
                      When `false`, OpenTofu will "forget" the resource instead of destroying it.
                    '';
                  };
                  enabled = mkUnsetOption {
                    type = types.either referenceType types.bool;
                    description = ''
                      Controls whether a resource is created and managed by OpenTofu.
                      When `false`, the resource is excluded as if it did not exist.
                    '';
                  };
                };
              };
              description = ''
                Lifecycle customizations for this resource.
              '';
            };

            "compute_driver" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "data_path" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "endpoint" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "engine" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "generation" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "id" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "image" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "image_pull_policy" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "name" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "network_cidr" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "owner" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };


          };
        }));
        description = "empty";
      };
      "openshell_inference" = mkUnsetOption {
        type = types.attrsOf (types.submodule ({ name, ... }: {
          _file = "generated openshell provider";
          options = {
            _name = mkOption {
              internal = true;
              type = types.str;
              default = name;
            };
            count = mkUnsetOption {
              type = types.either referenceType types.int;
              description = ''
                Used to create multiple instances of this resource/data.
              '';
            };
            for_each = mkUnsetOption {
              type = types.oneOf [ referenceType (types.attrsOf types.str) (types.listOf types.str) ];
              description = ''
                Used to create multiple instances of this resource/data from a map or set.
              '';
            };
            depends_on = mkUnsetOption {
              type = types.listOf (types.coercedTo types.attrs builtins.toString types.str);
              description = ''
                Explicit dependency references. Use this to declare hidden dependencies that OpenTofu cannot automatically infer.
              '';
            };
            provider = mkUnsetOption {
              type = types.str;
              example = "aws.west";
              description = ''
                Provider reference for selecting a non-default provider configuration.
              '';
            };

            lifecycle = mkUnsetOption {
              type = types.submodule {
                options = {
                  create_before_destroy = mkUnsetOption {
                    type = types.bool;
                    description = ''
                      When `true`, the new replacement object is created first before destroying the old one.
                    '';
                  };
                  prevent_destroy = mkUnsetOption {
                    type = types.either referenceType types.bool;
                    description = ''
                      When `true`, OpenTofu will reject any plan that would destroy this resource.
                    '';
                  };
                  ignore_changes = mkUnsetOption {
                    type = types.either (types.enum [ "all" ]) (types.listOf types.str);
                    description = ''
                      List of attribute names to ignore during updates, or "all" to ignore all attributes.
                    '';
                  };
                  replace_triggered_by = mkUnsetOption {
                    type = types.listOf types.str;
                    description = ''
                      List of resource or attribute references that trigger replacement of this resource when changed.
                    '';
                  };
                  preconditions = mkUnsetOption {
                    type = types.listOf (types.submodule {
                      options = {
                        condition = mkOption {
                          type = types.either referenceType types.str;
                          description = ''
                            A condition expression that must evaluate to true for the check to pass.
                          '';
                        };
                        error_message = mkOption {
                          type = types.str;
                          description = ''
                            Error message displayed when the condition evaluates to false.
                          '';
                        };
                      };
                    })
                    ;
                    description = ''
                      Preconditions that must be met before applying changes.
                    '';
                  };
                  postconditions = mkUnsetOption {
                    type = types.listOf (types.submodule {
                      options = {
                        condition = mkOption {
                          type = types.either referenceType types.str;
                          description = ''
                            A condition expression that must evaluate to true for the check to pass.
                          '';
                        };
                        error_message = mkOption {
                          type = types.str;
                          description = ''
                            Error message displayed when the condition evaluates to false.
                          '';
                        };
                      };
                    })
                    ;
                    description = ''
                      Postconditions that must be met after applying changes.
                    '';
                  };
                  destroy = mkUnsetOption {
                    type = types.bool;
                    description = ''
                      When `false`, OpenTofu will "forget" the resource instead of destroying it.
                    '';
                  };
                  enabled = mkUnsetOption {
                    type = types.either referenceType types.bool;
                    description = ''
                      Controls whether a resource is created and managed by OpenTofu.
                      When `false`, the resource is excluded as if it did not exist.
                    '';
                  };
                };
              };
              description = ''
                Lifecycle customizations for this resource.
              '';
            };

            "api" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "binaries" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "cluster_source" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "credential_digest" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "gateway" = mkOption {
              type = (types.nullOr (types.either referenceType (types.submodule {
                options = {
                  credential_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  endpoint = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  kubernetes = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  tls_ca_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  tls_certificate_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  tls_key_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  type = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                };
              })));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "generation" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "id" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "name" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "policy_authority" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "ref" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.submodule {
                options = {
                  generation = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  id = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  name = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  owner = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  registration = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  type = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  workspace = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                };
              })));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "registration" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "sandbox_env" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "server" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.submodule {
                options = {
                  credential_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  credential_source = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  endpoint = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  type = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                };
              })));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "workspace" = mkOption {
              type = (types.nullOr (types.either referenceType (types.submodule {
                options = {
                  name = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  owner = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  type = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                };
              })));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };


          };
        }));
        description = "empty";
      };
      "openshell_kubernetes_auth" = mkUnsetOption {
        type = types.attrsOf (types.submodule ({ name, ... }: {
          _file = "generated openshell provider";
          options = {
            _name = mkOption {
              internal = true;
              type = types.str;
              default = name;
            };
            count = mkUnsetOption {
              type = types.either referenceType types.int;
              description = ''
                Used to create multiple instances of this resource/data.
              '';
            };
            for_each = mkUnsetOption {
              type = types.oneOf [ referenceType (types.attrsOf types.str) (types.listOf types.str) ];
              description = ''
                Used to create multiple instances of this resource/data from a map or set.
              '';
            };
            depends_on = mkUnsetOption {
              type = types.listOf (types.coercedTo types.attrs builtins.toString types.str);
              description = ''
                Explicit dependency references. Use this to declare hidden dependencies that OpenTofu cannot automatically infer.
              '';
            };
            provider = mkUnsetOption {
              type = types.str;
              example = "aws.west";
              description = ''
                Provider reference for selecting a non-default provider configuration.
              '';
            };

            lifecycle = mkUnsetOption {
              type = types.submodule {
                options = {
                  create_before_destroy = mkUnsetOption {
                    type = types.bool;
                    description = ''
                      When `true`, the new replacement object is created first before destroying the old one.
                    '';
                  };
                  prevent_destroy = mkUnsetOption {
                    type = types.either referenceType types.bool;
                    description = ''
                      When `true`, OpenTofu will reject any plan that would destroy this resource.
                    '';
                  };
                  ignore_changes = mkUnsetOption {
                    type = types.either (types.enum [ "all" ]) (types.listOf types.str);
                    description = ''
                      List of attribute names to ignore during updates, or "all" to ignore all attributes.
                    '';
                  };
                  replace_triggered_by = mkUnsetOption {
                    type = types.listOf types.str;
                    description = ''
                      List of resource or attribute references that trigger replacement of this resource when changed.
                    '';
                  };
                  preconditions = mkUnsetOption {
                    type = types.listOf (types.submodule {
                      options = {
                        condition = mkOption {
                          type = types.either referenceType types.str;
                          description = ''
                            A condition expression that must evaluate to true for the check to pass.
                          '';
                        };
                        error_message = mkOption {
                          type = types.str;
                          description = ''
                            Error message displayed when the condition evaluates to false.
                          '';
                        };
                      };
                    })
                    ;
                    description = ''
                      Preconditions that must be met before applying changes.
                    '';
                  };
                  postconditions = mkUnsetOption {
                    type = types.listOf (types.submodule {
                      options = {
                        condition = mkOption {
                          type = types.either referenceType types.str;
                          description = ''
                            A condition expression that must evaluate to true for the check to pass.
                          '';
                        };
                        error_message = mkOption {
                          type = types.str;
                          description = ''
                            Error message displayed when the condition evaluates to false.
                          '';
                        };
                      };
                    })
                    ;
                    description = ''
                      Postconditions that must be met after applying changes.
                    '';
                  };
                  destroy = mkUnsetOption {
                    type = types.bool;
                    description = ''
                      When `false`, OpenTofu will "forget" the resource instead of destroying it.
                    '';
                  };
                  enabled = mkUnsetOption {
                    type = types.either referenceType types.bool;
                    description = ''
                      Controls whether a resource is created and managed by OpenTofu.
                      When `false`, the resource is excluded as if it did not exist.
                    '';
                  };
                };
              };
              description = ''
                Lifecycle customizations for this resource.
              '';
            };

            "authentication_profile" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "compute_driver" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "context" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "environment" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "generation" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "id" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "kubeconfig_env" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "name" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "namespace" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "oidc" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "owner" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "release_present" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "running" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };


          };
        }));
        description = "empty";
      };
      "openshell_kubernetes_gateway" = mkUnsetOption {
        type = types.attrsOf (types.submodule ({ name, ... }: {
          _file = "generated openshell provider";
          options = {
            _name = mkOption {
              internal = true;
              type = types.str;
              default = name;
            };
            count = mkUnsetOption {
              type = types.either referenceType types.int;
              description = ''
                Used to create multiple instances of this resource/data.
              '';
            };
            for_each = mkUnsetOption {
              type = types.oneOf [ referenceType (types.attrsOf types.str) (types.listOf types.str) ];
              description = ''
                Used to create multiple instances of this resource/data from a map or set.
              '';
            };
            depends_on = mkUnsetOption {
              type = types.listOf (types.coercedTo types.attrs builtins.toString types.str);
              description = ''
                Explicit dependency references. Use this to declare hidden dependencies that OpenTofu cannot automatically infer.
              '';
            };
            provider = mkUnsetOption {
              type = types.str;
              example = "aws.west";
              description = ''
                Provider reference for selecting a non-default provider configuration.
              '';
            };

            lifecycle = mkUnsetOption {
              type = types.submodule {
                options = {
                  create_before_destroy = mkUnsetOption {
                    type = types.bool;
                    description = ''
                      When `true`, the new replacement object is created first before destroying the old one.
                    '';
                  };
                  prevent_destroy = mkUnsetOption {
                    type = types.either referenceType types.bool;
                    description = ''
                      When `true`, OpenTofu will reject any plan that would destroy this resource.
                    '';
                  };
                  ignore_changes = mkUnsetOption {
                    type = types.either (types.enum [ "all" ]) (types.listOf types.str);
                    description = ''
                      List of attribute names to ignore during updates, or "all" to ignore all attributes.
                    '';
                  };
                  replace_triggered_by = mkUnsetOption {
                    type = types.listOf types.str;
                    description = ''
                      List of resource or attribute references that trigger replacement of this resource when changed.
                    '';
                  };
                  preconditions = mkUnsetOption {
                    type = types.listOf (types.submodule {
                      options = {
                        condition = mkOption {
                          type = types.either referenceType types.str;
                          description = ''
                            A condition expression that must evaluate to true for the check to pass.
                          '';
                        };
                        error_message = mkOption {
                          type = types.str;
                          description = ''
                            Error message displayed when the condition evaluates to false.
                          '';
                        };
                      };
                    })
                    ;
                    description = ''
                      Preconditions that must be met before applying changes.
                    '';
                  };
                  postconditions = mkUnsetOption {
                    type = types.listOf (types.submodule {
                      options = {
                        condition = mkOption {
                          type = types.either referenceType types.str;
                          description = ''
                            A condition expression that must evaluate to true for the check to pass.
                          '';
                        };
                        error_message = mkOption {
                          type = types.str;
                          description = ''
                            Error message displayed when the condition evaluates to false.
                          '';
                        };
                      };
                    })
                    ;
                    description = ''
                      Postconditions that must be met after applying changes.
                    '';
                  };
                  destroy = mkUnsetOption {
                    type = types.bool;
                    description = ''
                      When `false`, OpenTofu will "forget" the resource instead of destroying it.
                    '';
                  };
                  enabled = mkUnsetOption {
                    type = types.either referenceType types.bool;
                    description = ''
                      Controls whether a resource is created and managed by OpenTofu.
                      When `false`, the resource is excluded as if it did not exist.
                    '';
                  };
                };
              };
              description = ''
                Lifecycle customizations for this resource.
              '';
            };

            "authentication_profile" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "compute_driver" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "context" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "environment" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "generation" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "id" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "kubeconfig_env" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "name" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "namespace" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "oidc" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "owner" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "running" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };


          };
        }));
        description = "empty";
      };
      "openshell_kubernetes_storage" = mkUnsetOption {
        type = types.attrsOf (types.submodule ({ name, ... }: {
          _file = "generated openshell provider";
          options = {
            _name = mkOption {
              internal = true;
              type = types.str;
              default = name;
            };
            count = mkUnsetOption {
              type = types.either referenceType types.int;
              description = ''
                Used to create multiple instances of this resource/data.
              '';
            };
            for_each = mkUnsetOption {
              type = types.oneOf [ referenceType (types.attrsOf types.str) (types.listOf types.str) ];
              description = ''
                Used to create multiple instances of this resource/data from a map or set.
              '';
            };
            depends_on = mkUnsetOption {
              type = types.listOf (types.coercedTo types.attrs builtins.toString types.str);
              description = ''
                Explicit dependency references. Use this to declare hidden dependencies that OpenTofu cannot automatically infer.
              '';
            };
            provider = mkUnsetOption {
              type = types.str;
              example = "aws.west";
              description = ''
                Provider reference for selecting a non-default provider configuration.
              '';
            };

            lifecycle = mkUnsetOption {
              type = types.submodule {
                options = {
                  create_before_destroy = mkUnsetOption {
                    type = types.bool;
                    description = ''
                      When `true`, the new replacement object is created first before destroying the old one.
                    '';
                  };
                  prevent_destroy = mkUnsetOption {
                    type = types.either referenceType types.bool;
                    description = ''
                      When `true`, OpenTofu will reject any plan that would destroy this resource.
                    '';
                  };
                  ignore_changes = mkUnsetOption {
                    type = types.either (types.enum [ "all" ]) (types.listOf types.str);
                    description = ''
                      List of attribute names to ignore during updates, or "all" to ignore all attributes.
                    '';
                  };
                  replace_triggered_by = mkUnsetOption {
                    type = types.listOf types.str;
                    description = ''
                      List of resource or attribute references that trigger replacement of this resource when changed.
                    '';
                  };
                  preconditions = mkUnsetOption {
                    type = types.listOf (types.submodule {
                      options = {
                        condition = mkOption {
                          type = types.either referenceType types.str;
                          description = ''
                            A condition expression that must evaluate to true for the check to pass.
                          '';
                        };
                        error_message = mkOption {
                          type = types.str;
                          description = ''
                            Error message displayed when the condition evaluates to false.
                          '';
                        };
                      };
                    })
                    ;
                    description = ''
                      Preconditions that must be met before applying changes.
                    '';
                  };
                  postconditions = mkUnsetOption {
                    type = types.listOf (types.submodule {
                      options = {
                        condition = mkOption {
                          type = types.either referenceType types.str;
                          description = ''
                            A condition expression that must evaluate to true for the check to pass.
                          '';
                        };
                        error_message = mkOption {
                          type = types.str;
                          description = ''
                            Error message displayed when the condition evaluates to false.
                          '';
                        };
                      };
                    })
                    ;
                    description = ''
                      Postconditions that must be met after applying changes.
                    '';
                  };
                  destroy = mkUnsetOption {
                    type = types.bool;
                    description = ''
                      When `false`, OpenTofu will "forget" the resource instead of destroying it.
                    '';
                  };
                  enabled = mkUnsetOption {
                    type = types.either referenceType types.bool;
                    description = ''
                      Controls whether a resource is created and managed by OpenTofu.
                      When `false`, the resource is excluded as if it did not exist.
                    '';
                  };
                };
              };
              description = ''
                Lifecycle customizations for this resource.
              '';
            };

            "authentication_profile" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "compute_driver" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "context" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "environment" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "generation" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "id" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "kubeconfig_env" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "name" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "namespace" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "oidc" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "owner" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "running" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };


          };
        }));
        description = "empty";
      };
      "openshell_podman_gateway" = mkUnsetOption {
        type = types.attrsOf (types.submodule ({ name, ... }: {
          _file = "generated openshell provider";
          options = {
            _name = mkOption {
              internal = true;
              type = types.str;
              default = name;
            };
            count = mkUnsetOption {
              type = types.either referenceType types.int;
              description = ''
                Used to create multiple instances of this resource/data.
              '';
            };
            for_each = mkUnsetOption {
              type = types.oneOf [ referenceType (types.attrsOf types.str) (types.listOf types.str) ];
              description = ''
                Used to create multiple instances of this resource/data from a map or set.
              '';
            };
            depends_on = mkUnsetOption {
              type = types.listOf (types.coercedTo types.attrs builtins.toString types.str);
              description = ''
                Explicit dependency references. Use this to declare hidden dependencies that OpenTofu cannot automatically infer.
              '';
            };
            provider = mkUnsetOption {
              type = types.str;
              example = "aws.west";
              description = ''
                Provider reference for selecting a non-default provider configuration.
              '';
            };

            lifecycle = mkUnsetOption {
              type = types.submodule {
                options = {
                  create_before_destroy = mkUnsetOption {
                    type = types.bool;
                    description = ''
                      When `true`, the new replacement object is created first before destroying the old one.
                    '';
                  };
                  prevent_destroy = mkUnsetOption {
                    type = types.either referenceType types.bool;
                    description = ''
                      When `true`, OpenTofu will reject any plan that would destroy this resource.
                    '';
                  };
                  ignore_changes = mkUnsetOption {
                    type = types.either (types.enum [ "all" ]) (types.listOf types.str);
                    description = ''
                      List of attribute names to ignore during updates, or "all" to ignore all attributes.
                    '';
                  };
                  replace_triggered_by = mkUnsetOption {
                    type = types.listOf types.str;
                    description = ''
                      List of resource or attribute references that trigger replacement of this resource when changed.
                    '';
                  };
                  preconditions = mkUnsetOption {
                    type = types.listOf (types.submodule {
                      options = {
                        condition = mkOption {
                          type = types.either referenceType types.str;
                          description = ''
                            A condition expression that must evaluate to true for the check to pass.
                          '';
                        };
                        error_message = mkOption {
                          type = types.str;
                          description = ''
                            Error message displayed when the condition evaluates to false.
                          '';
                        };
                      };
                    })
                    ;
                    description = ''
                      Preconditions that must be met before applying changes.
                    '';
                  };
                  postconditions = mkUnsetOption {
                    type = types.listOf (types.submodule {
                      options = {
                        condition = mkOption {
                          type = types.either referenceType types.str;
                          description = ''
                            A condition expression that must evaluate to true for the check to pass.
                          '';
                        };
                        error_message = mkOption {
                          type = types.str;
                          description = ''
                            Error message displayed when the condition evaluates to false.
                          '';
                        };
                      };
                    })
                    ;
                    description = ''
                      Postconditions that must be met after applying changes.
                    '';
                  };
                  destroy = mkUnsetOption {
                    type = types.bool;
                    description = ''
                      When `false`, OpenTofu will "forget" the resource instead of destroying it.
                    '';
                  };
                  enabled = mkUnsetOption {
                    type = types.either referenceType types.bool;
                    description = ''
                      Controls whether a resource is created and managed by OpenTofu.
                      When `false`, the resource is excluded as if it did not exist.
                    '';
                  };
                };
              };
              description = ''
                Lifecycle customizations for this resource.
              '';
            };

            "compute_driver" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "endpoint" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "engine" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "gateway_config" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "generation" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "id" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "image" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "image_pull_policy" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "name" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "network_cidr" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "openshell_telemetry" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "owner" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "running" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "storage_migration" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };


          };
        }));
        description = "empty";
      };
      "openshell_sandbox" = mkUnsetOption {
        type = types.attrsOf (types.submodule ({ name, ... }: {
          _file = "generated openshell provider";
          options = {
            _name = mkOption {
              internal = true;
              type = types.str;
              default = name;
            };
            count = mkUnsetOption {
              type = types.either referenceType types.int;
              description = ''
                Used to create multiple instances of this resource/data.
              '';
            };
            for_each = mkUnsetOption {
              type = types.oneOf [ referenceType (types.attrsOf types.str) (types.listOf types.str) ];
              description = ''
                Used to create multiple instances of this resource/data from a map or set.
              '';
            };
            depends_on = mkUnsetOption {
              type = types.listOf (types.coercedTo types.attrs builtins.toString types.str);
              description = ''
                Explicit dependency references. Use this to declare hidden dependencies that OpenTofu cannot automatically infer.
              '';
            };
            provider = mkUnsetOption {
              type = types.str;
              example = "aws.west";
              description = ''
                Provider reference for selecting a non-default provider configuration.
              '';
            };

            lifecycle = mkUnsetOption {
              type = types.submodule {
                options = {
                  create_before_destroy = mkUnsetOption {
                    type = types.bool;
                    description = ''
                      When `true`, the new replacement object is created first before destroying the old one.
                    '';
                  };
                  prevent_destroy = mkUnsetOption {
                    type = types.either referenceType types.bool;
                    description = ''
                      When `true`, OpenTofu will reject any plan that would destroy this resource.
                    '';
                  };
                  ignore_changes = mkUnsetOption {
                    type = types.either (types.enum [ "all" ]) (types.listOf types.str);
                    description = ''
                      List of attribute names to ignore during updates, or "all" to ignore all attributes.
                    '';
                  };
                  replace_triggered_by = mkUnsetOption {
                    type = types.listOf types.str;
                    description = ''
                      List of resource or attribute references that trigger replacement of this resource when changed.
                    '';
                  };
                  preconditions = mkUnsetOption {
                    type = types.listOf (types.submodule {
                      options = {
                        condition = mkOption {
                          type = types.either referenceType types.str;
                          description = ''
                            A condition expression that must evaluate to true for the check to pass.
                          '';
                        };
                        error_message = mkOption {
                          type = types.str;
                          description = ''
                            Error message displayed when the condition evaluates to false.
                          '';
                        };
                      };
                    })
                    ;
                    description = ''
                      Preconditions that must be met before applying changes.
                    '';
                  };
                  postconditions = mkUnsetOption {
                    type = types.listOf (types.submodule {
                      options = {
                        condition = mkOption {
                          type = types.either referenceType types.str;
                          description = ''
                            A condition expression that must evaluate to true for the check to pass.
                          '';
                        };
                        error_message = mkOption {
                          type = types.str;
                          description = ''
                            Error message displayed when the condition evaluates to false.
                          '';
                        };
                      };
                    })
                    ;
                    description = ''
                      Postconditions that must be met after applying changes.
                    '';
                  };
                  destroy = mkUnsetOption {
                    type = types.bool;
                    description = ''
                      When `false`, OpenTofu will "forget" the resource instead of destroying it.
                    '';
                  };
                  enabled = mkUnsetOption {
                    type = types.either referenceType types.bool;
                    description = ''
                      Controls whether a resource is created and managed by OpenTofu.
                      When `false`, the resource is excluded as if it did not exist.
                    '';
                  };
                };
              };
              description = ''
                Lifecycle customizations for this resource.
              '';
            };

            "cpu" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "driver_config" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "exited" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "gateway" = mkOption {
              type = (types.nullOr (types.either referenceType (types.submodule {
                options = {
                  credential_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  endpoint = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  kubernetes = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  tls_ca_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  tls_certificate_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  tls_key_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  type = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                };
              })));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "generation" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "gpu_count" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.number)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "id" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "image" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "launch_json" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "memory" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "name" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "owner" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "policy_authority" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "policy_hash" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "policy_provenance" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "providers" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.submodule {
                options = {
                  registration = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  type = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                };
              }))))));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "ref" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.submodule {
                options = {
                  generation = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  id = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  name = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  owner = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  type = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  workspace = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                };
              })));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "service_urls" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.attrsOf (types.nullOr (types.either referenceType (types.str))))));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "workspace" = mkOption {
              type = (types.nullOr (types.either referenceType (types.submodule {
                options = {
                  name = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  type = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                };
              })));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };

            "policy" = mkUnsetOption {
              type =
                let
                  mod = (types.submodule {
                    options = {
                      "cluster_grants" = mkUnsetOption {
                        type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                        description = "Managed rule names whose exact addresses must come from verified Services.";

                        apply = val: if val ? __toString then builtins.toString val else val;
                      };

                      "explicit" = mkUnsetOption {
                        type =
                          let
                            mod = (types.submodule {
                              options = {
                                "version" = mkOption {
                                  type = (types.nullOr (types.either referenceType (types.number)));
                                  description = "Policy format version; currently 1.";

                                  apply = val: if val ? __toString then builtins.toString val else val;
                                };

                                "filesystem_policy" = mkUnsetOption {
                                  type =
                                    let
                                      mod = (types.submodule {
                                        options = {
                                          "include_workdir" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.bool)));
                                            description = "Whether to include the working directory as writable; omitted means false in a declared filesystem policy.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };
                                          "read_only" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                                            description = "Absolute read-only paths.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };
                                          "read_write" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                                            description = "Absolute writable paths.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };


                                        };
                                      });
                                      block = mod;
                                    in
                                    types.either block (types.listOf block);
                                  description = "";
                                  apply = val:
                                    if isType "unset" val then val else
                                    let
                                      blocks = if builtins.isList val then val else [ val ];
                                      count = builtins.length blocks;
                                    in
                                    if count >= 0 && (1 == 0 || count <= 1)
                                    then val
                                    else throw ("Nested block 'filesystem_policy' expects 0..1 blocks; got " + toString count);
                                };
                                "landlock" = mkUnsetOption {
                                  type =
                                    let
                                      mod = (types.submodule {
                                        options = {
                                          "compatibility" = mkOption {
                                            type = (types.nullOr (types.either referenceType (types.str)));
                                            description = "best_effort or hard_requirement.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };


                                        };
                                      });
                                      block = mod;
                                    in
                                    types.either block (types.listOf block);
                                  description = "";
                                  apply = val:
                                    if isType "unset" val then val else
                                    let
                                      blocks = if builtins.isList val then val else [ val ];
                                      count = builtins.length blocks;
                                    in
                                    if count >= 0 && (1 == 0 || count <= 1)
                                    then val
                                    else throw ("Nested block 'landlock' expects 0..1 blocks; got " + toString count);
                                };
                                "network_middlewares" = mkUnsetOption {
                                  type =
                                    let
                                      mod = (types.submodule {
                                        options = {
                                          "config" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.str)));
                                            description = "Settings passed to the middleware, which defines and validates their format.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };
                                          "middleware" = mkOption {
                                            type = (types.nullOr (types.either referenceType (types.str)));
                                            description = "A built-in middleware, such as `openshell/regex`, or the `name` of a service registered with the gateway.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };
                                          "name" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.str)));
                                            description = "Display name; omission uses the attachment's key.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };
                                          "on_error" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.str)));
                                            description = "fail_closed blocks the affected traffic when the middleware fails; fail_open lets it continue. Omission selects fail_closed. A middleware denial blocks traffic either way.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };
                                          "order" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.number)));
                                            description = "Position among attachments that select the same host; lower values run first. Orders must be unique within the policy; omission means 0.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };

                                          "endpoints" = mkOption {
                                            type =
                                              let
                                                mod = (types.submodule {
                                                  options = {
                                                    "exclude" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                                                      description = "Hosts to skip; exclusions take precedence over inclusions.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };
                                                    "include" = mkOption {
                                                      type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                                                      description = "Hosts to run the middleware for; OpenShell requires at least one.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };


                                                  };
                                                });
                                                block = mod;
                                              in
                                              types.either block (types.listOf block);
                                            description = "";
                                            apply = val:
                                              if isType "unset" val then val else
                                              let
                                                blocks = if builtins.isList val then val else [ val ];
                                                count = builtins.length blocks;
                                              in
                                              if count >= 1 && (1 == 0 || count <= 1)
                                              then val
                                              else throw ("Nested block 'endpoints' expects 1..1 blocks; got " + toString count);
                                          };

                                        };
                                      });
                                      block = types.attrsOf mod;
                                    in
                                    types.either block (types.listOf block);
                                  description = "";
                                  apply = val:
                                    if isType "unset" val then val else
                                    let
                                      blocks = if builtins.isList val then val else [ val ];
                                      count = builtins.foldl' (total: item: total + builtins.length (builtins.attrNames item)) 0 blocks;
                                    in
                                    if count >= 0 && (0 == 0 || count <= 0)
                                    then val
                                    else throw ("Nested block 'network_middlewares' expects 0..unbounded blocks; got " + toString count);
                                };
                                "network_policies" = mkUnsetOption {
                                  type =
                                    let
                                      mod = (types.submodule {
                                        options = {
                                          "name" = mkOption {
                                            type = (types.nullOr (types.either referenceType (types.str)));
                                            description = "Human-readable rule name.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };

                                          "binaries" = mkUnsetOption {
                                            type =
                                              let
                                                mod = (types.submodule {
                                                  options = {
                                                    "path" = mkOption {
                                                      type = (types.nullOr (types.either referenceType (types.str)));
                                                      description = "Absolute executable path inside the sandbox.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };


                                                  };
                                                });
                                                block = mod;
                                              in
                                              types.either block (types.listOf block);
                                            description = "";
                                            apply = val:
                                              if isType "unset" val then val else
                                              let
                                                blocks = if builtins.isList val then val else [ val ];
                                                count = builtins.length blocks;
                                              in
                                              if count >= 0 && (9223372036854775807 == 0 || count <= 9223372036854775807)
                                              then val
                                              else throw ("Nested block 'binaries' expects 0..9223372036854775807 blocks; got " + toString count);
                                          };
                                          "endpoints" = mkUnsetOption {
                                            type =
                                              let
                                                mod = (types.submodule {
                                                  options = {
                                                    "access" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.str)));
                                                      description = "full or read-only preset; mutually exclusive with rules.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };
                                                    "allow_encoded_slash" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.bool)));
                                                      description = "Allow encoded slash path segments when required by the upstream API.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };
                                                    "allowed_ips" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                                                      description = "Resolved IP addresses or CIDRs allowed by OpenShell destination validation.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };
                                                    "enforcement" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.str)));
                                                      description = "enforce or audit; omission selects OpenShell's default, audit, which logs and forwards requests that break the endpoint's rules.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };
                                                    "host" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.str)));
                                                      description = "Destination hostname or DNS glob; may be omitted with allowed_ips.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };
                                                    "path" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.str)));
                                                      description = "HTTP path glob selecting the endpoint on a shared host.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };
                                                    "port" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.number)));
                                                      description = "Single TCP port; mutually exclusive with ports.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };
                                                    "ports" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.number))))));
                                                      description = "Nonempty unique TCP ports; mutually exclusive with port.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };
                                                    "protocol" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.str)));
                                                      description = "rest, websocket, json-rpc, or mcp; omit for TCP.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };
                                                    "request_body_credential_rewrite" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.bool)));
                                                      description = "Enable OpenShell placeholder rewriting in supported REST request bodies.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };
                                                    "tls" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.str)));
                                                      description = "Omit for automatic TLS handling, or use skip for a raw tunnel.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };
                                                    "websocket_credential_rewrite" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.bool)));
                                                      description = "Enable OpenShell placeholder rewriting in client WebSocket text messages; requires protocol websocket.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };

                                                    "deny_rules" = mkUnsetOption {
                                                      type =
                                                        let
                                                          mod = (types.submodule {
                                                            options = {
                                                              "method" = mkUnsetOption {
                                                                type = (types.nullOr (types.either referenceType (types.str)));
                                                                description = "HTTP or RPC method.";

                                                                apply = val: if val ? __toString then builtins.toString val else val;
                                                              };
                                                              "path" = mkUnsetOption {
                                                                type = (types.nullOr (types.either referenceType (types.str)));
                                                                description = "HTTP path glob.";

                                                                apply = val: if val ? __toString then builtins.toString val else val;
                                                              };

                                                              "params" = mkUnsetOption {
                                                                type =
                                                                  let
                                                                    mod = (types.submodule {
                                                                      options = {
                                                                        "any" = mkUnsetOption {
                                                                          type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                                                                          description = "Nonempty list of nonempty glob strings.";

                                                                          apply = val: if val ? __toString then builtins.toString val else val;
                                                                        };
                                                                        "value" = mkUnsetOption {
                                                                          type = (types.nullOr (types.either referenceType (types.str)));
                                                                          description = "The value itself, instead of the other attributes.";

                                                                          apply = val: if val ? __toString then builtins.toString val else val;
                                                                        };


                                                                      };
                                                                    });
                                                                    block = types.attrsOf mod;
                                                                  in
                                                                  types.either block (types.listOf block);
                                                                description = "";
                                                                apply = val:
                                                                  if isType "unset" val then val else
                                                                  let
                                                                    blocks = if builtins.isList val then val else [ val ];
                                                                    count = builtins.foldl' (total: item: total + builtins.length (builtins.attrNames item)) 0 blocks;
                                                                  in
                                                                  if count >= 0 && (0 == 0 || count <= 0)
                                                                  then val
                                                                  else throw ("Nested block 'params' expects 0..unbounded blocks; got " + toString count);
                                                              };
                                                              "tool" = mkUnsetOption {
                                                                type =
                                                                  let
                                                                    mod = (types.submodule {
                                                                      options = {
                                                                        "any" = mkUnsetOption {
                                                                          type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                                                                          description = "Nonempty list of nonempty glob strings.";

                                                                          apply = val: if val ? __toString then builtins.toString val else val;
                                                                        };
                                                                        "value" = mkUnsetOption {
                                                                          type = (types.nullOr (types.either referenceType (types.str)));
                                                                          description = "The value itself, instead of the other attributes.";

                                                                          apply = val: if val ? __toString then builtins.toString val else val;
                                                                        };


                                                                      };
                                                                    });
                                                                    block = mod;
                                                                  in
                                                                  types.either block (types.listOf block);
                                                                description = "";
                                                                apply = val:
                                                                  if isType "unset" val then val else
                                                                  let
                                                                    blocks = if builtins.isList val then val else [ val ];
                                                                    count = builtins.length blocks;
                                                                  in
                                                                  if count >= 0 && (1 == 0 || count <= 1)
                                                                  then val
                                                                  else throw ("Nested block 'tool' expects 0..1 blocks; got " + toString count);
                                                              };

                                                            };
                                                          });
                                                          block = mod;
                                                        in
                                                        types.either block (types.listOf block);
                                                      description = "";
                                                      apply = val:
                                                        if isType "unset" val then val else
                                                        let
                                                          blocks = if builtins.isList val then val else [ val ];
                                                          count = builtins.length blocks;
                                                        in
                                                        if count >= 0 && (9223372036854775807 == 0 || count <= 9223372036854775807)
                                                        then val
                                                        else throw ("Nested block 'deny_rules' expects 0..9223372036854775807 blocks; got " + toString count);
                                                    };
                                                    "json_rpc" = mkUnsetOption {
                                                      type =
                                                        let
                                                          mod = (types.submodule {
                                                            options = {
                                                              "max_body_bytes" = mkUnsetOption {
                                                                type = (types.nullOr (types.either referenceType (types.number)));
                                                                description = "Maximum buffered request bytes, 1 through 1048576.";

                                                                apply = val: if val ? __toString then builtins.toString val else val;
                                                              };


                                                            };
                                                          });
                                                          block = mod;
                                                        in
                                                        types.either block (types.listOf block);
                                                      description = "";
                                                      apply = val:
                                                        if isType "unset" val then val else
                                                        let
                                                          blocks = if builtins.isList val then val else [ val ];
                                                          count = builtins.length blocks;
                                                        in
                                                        if count >= 0 && (1 == 0 || count <= 1)
                                                        then val
                                                        else throw ("Nested block 'json_rpc' expects 0..1 blocks; got " + toString count);
                                                    };
                                                    "mcp" = mkUnsetOption {
                                                      type =
                                                        let
                                                          mod = (types.submodule {
                                                            options = {
                                                              "allow_all_known_mcp_methods" = mkUnsetOption {
                                                                type = (types.nullOr (types.either referenceType (types.bool)));
                                                                description = "Allow known MCP methods, subject to tool restrictions; defaults to false.";

                                                                apply = val: if val ? __toString then builtins.toString val else val;
                                                              };
                                                              "max_body_bytes" = mkUnsetOption {
                                                                type = (types.nullOr (types.either referenceType (types.number)));
                                                                description = "Maximum buffered request bytes, 1 through 1048576.";

                                                                apply = val: if val ? __toString then builtins.toString val else val;
                                                              };
                                                              "strict_tool_names" = mkUnsetOption {
                                                                type = (types.nullOr (types.either referenceType (types.bool)));
                                                                description = "Enforce standard MCP tool-name syntax; defaults to true.";

                                                                apply = val: if val ? __toString then builtins.toString val else val;
                                                              };
                                                              "versions" = mkUnsetOption {
                                                                type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                                                                description = "Supported MCP protocol revisions; omission uses the pinned OpenShell default.";

                                                                apply = val: if val ? __toString then builtins.toString val else val;
                                                              };


                                                            };
                                                          });
                                                          block = mod;
                                                        in
                                                        types.either block (types.listOf block);
                                                      description = "";
                                                      apply = val:
                                                        if isType "unset" val then val else
                                                        let
                                                          blocks = if builtins.isList val then val else [ val ];
                                                          count = builtins.length blocks;
                                                        in
                                                        if count >= 0 && (1 == 0 || count <= 1)
                                                        then val
                                                        else throw ("Nested block 'mcp' expects 0..1 blocks; got " + toString count);
                                                    };
                                                    "rules" = mkUnsetOption {
                                                      type =
                                                        let
                                                          mod = (types.submodule {
                                                            options = {

                                                              "allow" = mkOption {
                                                                type =
                                                                  let
                                                                    mod = (types.submodule {
                                                                      options = {
                                                                        "method" = mkUnsetOption {
                                                                          type = (types.nullOr (types.either referenceType (types.str)));
                                                                          description = "HTTP or RPC method.";

                                                                          apply = val: if val ? __toString then builtins.toString val else val;
                                                                        };
                                                                        "path" = mkUnsetOption {
                                                                          type = (types.nullOr (types.either referenceType (types.str)));
                                                                          description = "HTTP path glob.";

                                                                          apply = val: if val ? __toString then builtins.toString val else val;
                                                                        };

                                                                        "params" = mkUnsetOption {
                                                                          type =
                                                                            let
                                                                              mod = (types.submodule {
                                                                                options = {
                                                                                  "any" = mkUnsetOption {
                                                                                    type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                                                                                    description = "Nonempty list of nonempty glob strings.";

                                                                                    apply = val: if val ? __toString then builtins.toString val else val;
                                                                                  };
                                                                                  "value" = mkUnsetOption {
                                                                                    type = (types.nullOr (types.either referenceType (types.str)));
                                                                                    description = "The value itself, instead of the other attributes.";

                                                                                    apply = val: if val ? __toString then builtins.toString val else val;
                                                                                  };


                                                                                };
                                                                              });
                                                                              block = types.attrsOf mod;
                                                                            in
                                                                            types.either block (types.listOf block);
                                                                          description = "";
                                                                          apply = val:
                                                                            if isType "unset" val then val else
                                                                            let
                                                                              blocks = if builtins.isList val then val else [ val ];
                                                                              count = builtins.foldl' (total: item: total + builtins.length (builtins.attrNames item)) 0 blocks;
                                                                            in
                                                                            if count >= 0 && (0 == 0 || count <= 0)
                                                                            then val
                                                                            else throw ("Nested block 'params' expects 0..unbounded blocks; got " + toString count);
                                                                        };
                                                                        "tool" = mkUnsetOption {
                                                                          type =
                                                                            let
                                                                              mod = (types.submodule {
                                                                                options = {
                                                                                  "any" = mkUnsetOption {
                                                                                    type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                                                                                    description = "Nonempty list of nonempty glob strings.";

                                                                                    apply = val: if val ? __toString then builtins.toString val else val;
                                                                                  };
                                                                                  "value" = mkUnsetOption {
                                                                                    type = (types.nullOr (types.either referenceType (types.str)));
                                                                                    description = "The value itself, instead of the other attributes.";

                                                                                    apply = val: if val ? __toString then builtins.toString val else val;
                                                                                  };


                                                                                };
                                                                              });
                                                                              block = mod;
                                                                            in
                                                                            types.either block (types.listOf block);
                                                                          description = "";
                                                                          apply = val:
                                                                            if isType "unset" val then val else
                                                                            let
                                                                              blocks = if builtins.isList val then val else [ val ];
                                                                              count = builtins.length blocks;
                                                                            in
                                                                            if count >= 0 && (1 == 0 || count <= 1)
                                                                            then val
                                                                            else throw ("Nested block 'tool' expects 0..1 blocks; got " + toString count);
                                                                        };

                                                                      };
                                                                    });
                                                                    block = mod;
                                                                  in
                                                                  types.either block (types.listOf block);
                                                                description = "";
                                                                apply = val:
                                                                  if isType "unset" val then val else
                                                                  let
                                                                    blocks = if builtins.isList val then val else [ val ];
                                                                    count = builtins.length blocks;
                                                                  in
                                                                  if count >= 1 && (1 == 0 || count <= 1)
                                                                  then val
                                                                  else throw ("Nested block 'allow' expects 1..1 blocks; got " + toString count);
                                                              };

                                                            };
                                                          });
                                                          block = mod;
                                                        in
                                                        types.either block (types.listOf block);
                                                      description = "";
                                                      apply = val:
                                                        if isType "unset" val then val else
                                                        let
                                                          blocks = if builtins.isList val then val else [ val ];
                                                          count = builtins.length blocks;
                                                        in
                                                        if count >= 0 && (9223372036854775807 == 0 || count <= 9223372036854775807)
                                                        then val
                                                        else throw ("Nested block 'rules' expects 0..9223372036854775807 blocks; got " + toString count);
                                                    };

                                                  };
                                                });
                                                block = mod;
                                              in
                                              types.either block (types.listOf block);
                                            description = "";
                                            apply = val:
                                              if isType "unset" val then val else
                                              let
                                                blocks = if builtins.isList val then val else [ val ];
                                                count = builtins.length blocks;
                                              in
                                              if count >= 0 && (9223372036854775807 == 0 || count <= 9223372036854775807)
                                              then val
                                              else throw ("Nested block 'endpoints' expects 0..9223372036854775807 blocks; got " + toString count);
                                          };

                                        };
                                      });
                                      block = types.attrsOf mod;
                                    in
                                    types.either block (types.listOf block);
                                  description = "";
                                  apply = val:
                                    if isType "unset" val then val else
                                    let
                                      blocks = if builtins.isList val then val else [ val ];
                                      count = builtins.foldl' (total: item: total + builtins.length (builtins.attrNames item)) 0 blocks;
                                    in
                                    if count >= 0 && (0 == 0 || count <= 0)
                                    then val
                                    else throw ("Nested block 'network_policies' expects 0..unbounded blocks; got " + toString count);
                                };
                                "process" = mkUnsetOption {
                                  type =
                                    let
                                      mod = (types.submodule {
                                        options = {
                                          "run_as_group" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.str)));
                                            description = "sandbox or a numeric non-root sandbox GID accepted by OpenShell.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };
                                          "run_as_user" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.str)));
                                            description = "sandbox or a numeric non-root sandbox UID accepted by OpenShell.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };


                                        };
                                      });
                                      block = mod;
                                    in
                                    types.either block (types.listOf block);
                                  description = "";
                                  apply = val:
                                    if isType "unset" val then val else
                                    let
                                      blocks = if builtins.isList val then val else [ val ];
                                      count = builtins.length blocks;
                                    in
                                    if count >= 0 && (1 == 0 || count <= 1)
                                    then val
                                    else throw ("Nested block 'process' expects 0..1 blocks; got " + toString count);
                                };

                              };
                            });
                            block = mod;
                          in
                          types.either block (types.listOf block);
                        description = "";
                        apply = val:
                          if isType "unset" val then val else
                          let
                            blocks = if builtins.isList val then val else [ val ];
                            count = builtins.length blocks;
                          in
                          if count >= 0 && (1 == 0 || count <= 1)
                          then val
                          else throw ("Nested block 'explicit' expects 0..1 blocks; got " + toString count);
                      };
                      "managed" = mkUnsetOption {
                        type =
                          let
                            mod = (types.submodule {
                              options = {
                                "name" = mkOption {
                                  type = (types.nullOr (types.either referenceType (types.str)));
                                  description = "Human-readable rule name.";

                                  apply = val: if val ? __toString then builtins.toString val else val;
                                };

                                "binaries" = mkUnsetOption {
                                  type =
                                    let
                                      mod = (types.submodule {
                                        options = {
                                          "path" = mkOption {
                                            type = (types.nullOr (types.either referenceType (types.str)));
                                            description = "Absolute executable path inside the sandbox.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };


                                        };
                                      });
                                      block = mod;
                                    in
                                    types.either block (types.listOf block);
                                  description = "";
                                  apply = val:
                                    if isType "unset" val then val else
                                    let
                                      blocks = if builtins.isList val then val else [ val ];
                                      count = builtins.length blocks;
                                    in
                                    if count >= 0 && (9223372036854775807 == 0 || count <= 9223372036854775807)
                                    then val
                                    else throw ("Nested block 'binaries' expects 0..9223372036854775807 blocks; got " + toString count);
                                };
                                "endpoints" = mkUnsetOption {
                                  type =
                                    let
                                      mod = (types.submodule {
                                        options = {
                                          "access" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.str)));
                                            description = "full or read-only preset; mutually exclusive with rules.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };
                                          "allow_encoded_slash" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.bool)));
                                            description = "Allow encoded slash path segments when required by the upstream API.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };
                                          "allowed_ips" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                                            description = "Resolved IP addresses or CIDRs allowed by OpenShell destination validation.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };
                                          "enforcement" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.str)));
                                            description = "enforce or audit; omission selects OpenShell's default, audit, which logs and forwards requests that break the endpoint's rules.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };
                                          "host" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.str)));
                                            description = "Destination hostname or DNS glob; may be omitted with allowed_ips.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };
                                          "path" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.str)));
                                            description = "HTTP path glob selecting the endpoint on a shared host.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };
                                          "port" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.number)));
                                            description = "Single TCP port; mutually exclusive with ports.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };
                                          "ports" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.number))))));
                                            description = "Nonempty unique TCP ports; mutually exclusive with port.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };
                                          "protocol" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.str)));
                                            description = "rest, websocket, json-rpc, or mcp; omit for TCP.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };
                                          "request_body_credential_rewrite" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.bool)));
                                            description = "Enable OpenShell placeholder rewriting in supported REST request bodies.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };
                                          "tls" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.str)));
                                            description = "Omit for automatic TLS handling, or use skip for a raw tunnel.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };
                                          "websocket_credential_rewrite" = mkUnsetOption {
                                            type = (types.nullOr (types.either referenceType (types.bool)));
                                            description = "Enable OpenShell placeholder rewriting in client WebSocket text messages; requires protocol websocket.";

                                            apply = val: if val ? __toString then builtins.toString val else val;
                                          };

                                          "deny_rules" = mkUnsetOption {
                                            type =
                                              let
                                                mod = (types.submodule {
                                                  options = {
                                                    "method" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.str)));
                                                      description = "HTTP or RPC method.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };
                                                    "path" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.str)));
                                                      description = "HTTP path glob.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };

                                                    "params" = mkUnsetOption {
                                                      type =
                                                        let
                                                          mod = (types.submodule {
                                                            options = {
                                                              "any" = mkUnsetOption {
                                                                type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                                                                description = "Nonempty list of nonempty glob strings.";

                                                                apply = val: if val ? __toString then builtins.toString val else val;
                                                              };
                                                              "value" = mkUnsetOption {
                                                                type = (types.nullOr (types.either referenceType (types.str)));
                                                                description = "The value itself, instead of the other attributes.";

                                                                apply = val: if val ? __toString then builtins.toString val else val;
                                                              };


                                                            };
                                                          });
                                                          block = types.attrsOf mod;
                                                        in
                                                        types.either block (types.listOf block);
                                                      description = "";
                                                      apply = val:
                                                        if isType "unset" val then val else
                                                        let
                                                          blocks = if builtins.isList val then val else [ val ];
                                                          count = builtins.foldl' (total: item: total + builtins.length (builtins.attrNames item)) 0 blocks;
                                                        in
                                                        if count >= 0 && (0 == 0 || count <= 0)
                                                        then val
                                                        else throw ("Nested block 'params' expects 0..unbounded blocks; got " + toString count);
                                                    };
                                                    "tool" = mkUnsetOption {
                                                      type =
                                                        let
                                                          mod = (types.submodule {
                                                            options = {
                                                              "any" = mkUnsetOption {
                                                                type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                                                                description = "Nonempty list of nonempty glob strings.";

                                                                apply = val: if val ? __toString then builtins.toString val else val;
                                                              };
                                                              "value" = mkUnsetOption {
                                                                type = (types.nullOr (types.either referenceType (types.str)));
                                                                description = "The value itself, instead of the other attributes.";

                                                                apply = val: if val ? __toString then builtins.toString val else val;
                                                              };


                                                            };
                                                          });
                                                          block = mod;
                                                        in
                                                        types.either block (types.listOf block);
                                                      description = "";
                                                      apply = val:
                                                        if isType "unset" val then val else
                                                        let
                                                          blocks = if builtins.isList val then val else [ val ];
                                                          count = builtins.length blocks;
                                                        in
                                                        if count >= 0 && (1 == 0 || count <= 1)
                                                        then val
                                                        else throw ("Nested block 'tool' expects 0..1 blocks; got " + toString count);
                                                    };

                                                  };
                                                });
                                                block = mod;
                                              in
                                              types.either block (types.listOf block);
                                            description = "";
                                            apply = val:
                                              if isType "unset" val then val else
                                              let
                                                blocks = if builtins.isList val then val else [ val ];
                                                count = builtins.length blocks;
                                              in
                                              if count >= 0 && (9223372036854775807 == 0 || count <= 9223372036854775807)
                                              then val
                                              else throw ("Nested block 'deny_rules' expects 0..9223372036854775807 blocks; got " + toString count);
                                          };
                                          "json_rpc" = mkUnsetOption {
                                            type =
                                              let
                                                mod = (types.submodule {
                                                  options = {
                                                    "max_body_bytes" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.number)));
                                                      description = "Maximum buffered request bytes, 1 through 1048576.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };


                                                  };
                                                });
                                                block = mod;
                                              in
                                              types.either block (types.listOf block);
                                            description = "";
                                            apply = val:
                                              if isType "unset" val then val else
                                              let
                                                blocks = if builtins.isList val then val else [ val ];
                                                count = builtins.length blocks;
                                              in
                                              if count >= 0 && (1 == 0 || count <= 1)
                                              then val
                                              else throw ("Nested block 'json_rpc' expects 0..1 blocks; got " + toString count);
                                          };
                                          "mcp" = mkUnsetOption {
                                            type =
                                              let
                                                mod = (types.submodule {
                                                  options = {
                                                    "allow_all_known_mcp_methods" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.bool)));
                                                      description = "Allow known MCP methods, subject to tool restrictions; defaults to false.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };
                                                    "max_body_bytes" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.number)));
                                                      description = "Maximum buffered request bytes, 1 through 1048576.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };
                                                    "strict_tool_names" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.bool)));
                                                      description = "Enforce standard MCP tool-name syntax; defaults to true.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };
                                                    "versions" = mkUnsetOption {
                                                      type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                                                      description = "Supported MCP protocol revisions; omission uses the pinned OpenShell default.";

                                                      apply = val: if val ? __toString then builtins.toString val else val;
                                                    };


                                                  };
                                                });
                                                block = mod;
                                              in
                                              types.either block (types.listOf block);
                                            description = "";
                                            apply = val:
                                              if isType "unset" val then val else
                                              let
                                                blocks = if builtins.isList val then val else [ val ];
                                                count = builtins.length blocks;
                                              in
                                              if count >= 0 && (1 == 0 || count <= 1)
                                              then val
                                              else throw ("Nested block 'mcp' expects 0..1 blocks; got " + toString count);
                                          };
                                          "rules" = mkUnsetOption {
                                            type =
                                              let
                                                mod = (types.submodule {
                                                  options = {

                                                    "allow" = mkOption {
                                                      type =
                                                        let
                                                          mod = (types.submodule {
                                                            options = {
                                                              "method" = mkUnsetOption {
                                                                type = (types.nullOr (types.either referenceType (types.str)));
                                                                description = "HTTP or RPC method.";

                                                                apply = val: if val ? __toString then builtins.toString val else val;
                                                              };
                                                              "path" = mkUnsetOption {
                                                                type = (types.nullOr (types.either referenceType (types.str)));
                                                                description = "HTTP path glob.";

                                                                apply = val: if val ? __toString then builtins.toString val else val;
                                                              };

                                                              "params" = mkUnsetOption {
                                                                type =
                                                                  let
                                                                    mod = (types.submodule {
                                                                      options = {
                                                                        "any" = mkUnsetOption {
                                                                          type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                                                                          description = "Nonempty list of nonempty glob strings.";

                                                                          apply = val: if val ? __toString then builtins.toString val else val;
                                                                        };
                                                                        "value" = mkUnsetOption {
                                                                          type = (types.nullOr (types.either referenceType (types.str)));
                                                                          description = "The value itself, instead of the other attributes.";

                                                                          apply = val: if val ? __toString then builtins.toString val else val;
                                                                        };


                                                                      };
                                                                    });
                                                                    block = types.attrsOf mod;
                                                                  in
                                                                  types.either block (types.listOf block);
                                                                description = "";
                                                                apply = val:
                                                                  if isType "unset" val then val else
                                                                  let
                                                                    blocks = if builtins.isList val then val else [ val ];
                                                                    count = builtins.foldl' (total: item: total + builtins.length (builtins.attrNames item)) 0 blocks;
                                                                  in
                                                                  if count >= 0 && (0 == 0 || count <= 0)
                                                                  then val
                                                                  else throw ("Nested block 'params' expects 0..unbounded blocks; got " + toString count);
                                                              };
                                                              "tool" = mkUnsetOption {
                                                                type =
                                                                  let
                                                                    mod = (types.submodule {
                                                                      options = {
                                                                        "any" = mkUnsetOption {
                                                                          type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
                                                                          description = "Nonempty list of nonempty glob strings.";

                                                                          apply = val: if val ? __toString then builtins.toString val else val;
                                                                        };
                                                                        "value" = mkUnsetOption {
                                                                          type = (types.nullOr (types.either referenceType (types.str)));
                                                                          description = "The value itself, instead of the other attributes.";

                                                                          apply = val: if val ? __toString then builtins.toString val else val;
                                                                        };


                                                                      };
                                                                    });
                                                                    block = mod;
                                                                  in
                                                                  types.either block (types.listOf block);
                                                                description = "";
                                                                apply = val:
                                                                  if isType "unset" val then val else
                                                                  let
                                                                    blocks = if builtins.isList val then val else [ val ];
                                                                    count = builtins.length blocks;
                                                                  in
                                                                  if count >= 0 && (1 == 0 || count <= 1)
                                                                  then val
                                                                  else throw ("Nested block 'tool' expects 0..1 blocks; got " + toString count);
                                                              };

                                                            };
                                                          });
                                                          block = mod;
                                                        in
                                                        types.either block (types.listOf block);
                                                      description = "";
                                                      apply = val:
                                                        if isType "unset" val then val else
                                                        let
                                                          blocks = if builtins.isList val then val else [ val ];
                                                          count = builtins.length blocks;
                                                        in
                                                        if count >= 1 && (1 == 0 || count <= 1)
                                                        then val
                                                        else throw ("Nested block 'allow' expects 1..1 blocks; got " + toString count);
                                                    };

                                                  };
                                                });
                                                block = mod;
                                              in
                                              types.either block (types.listOf block);
                                            description = "";
                                            apply = val:
                                              if isType "unset" val then val else
                                              let
                                                blocks = if builtins.isList val then val else [ val ];
                                                count = builtins.length blocks;
                                              in
                                              if count >= 0 && (9223372036854775807 == 0 || count <= 9223372036854775807)
                                              then val
                                              else throw ("Nested block 'rules' expects 0..9223372036854775807 blocks; got " + toString count);
                                          };

                                        };
                                      });
                                      block = mod;
                                    in
                                    types.either block (types.listOf block);
                                  description = "";
                                  apply = val:
                                    if isType "unset" val then val else
                                    let
                                      blocks = if builtins.isList val then val else [ val ];
                                      count = builtins.length blocks;
                                    in
                                    if count >= 0 && (9223372036854775807 == 0 || count <= 9223372036854775807)
                                    then val
                                    else throw ("Nested block 'endpoints' expects 0..9223372036854775807 blocks; got " + toString count);
                                };

                              };
                            });
                            block = mod;
                          in
                          types.either block (types.listOf block);
                        description = "";
                        apply = val:
                          if isType "unset" val then val else
                          let
                            blocks = if builtins.isList val then val else [ val ];
                            count = builtins.length blocks;
                          in
                          if count >= 0 && (9223372036854775807 == 0 || count <= 9223372036854775807)
                          then val
                          else throw ("Nested block 'managed' expects 0..9223372036854775807 blocks; got " + toString count);
                      };

                    };
                  });
                  block = mod;
                in
                types.either block (types.listOf block);
              description = "";
              apply = val:
                if isType "unset" val then val else
                let
                  blocks = if builtins.isList val then val else [ val ];
                  count = builtins.length blocks;
                in
                if count >= 0 && (1 == 0 || count <= 1)
                then val
                else throw ("Nested block 'policy' expects 0..1 blocks; got " + toString count);
            };
            "service" = mkUnsetOption {
              type =
                let
                  mod = (types.submodule {
                    options = {
                      "authorization_mode" = mkUnsetOption {
                        type = (types.nullOr (types.either referenceType (types.str)));
                        description = "STRIP or BEARER_PASSTHROUGH; OpenShell uses STRIP when omitted.";

                        apply = val: if val ? __toString then builtins.toString val else val;
                      };
                      "name" = mkOption {
                        type = (types.nullOr (types.either referenceType (types.str)));
                        description = "Service name within the sandbox; empty is OpenShell's unnamed endpoint.";

                        apply = val: if val ? __toString then builtins.toString val else val;
                      };
                      "target_port" = mkOption {
                        type = (types.nullOr (types.either referenceType (types.number)));
                        description = "Loopback TCP port the service listens on inside the sandbox.";

                        apply = val: if val ? __toString then builtins.toString val else val;
                      };


                    };
                  });
                  block = mod;
                in
                types.either block (types.listOf block);
              description = "";
              apply = val:
                if isType "unset" val then val else
                let
                  blocks = if builtins.isList val then val else [ val ];
                  count = builtins.length blocks;
                in
                if count >= 0 && (9223372036854775807 == 0 || count <= 9223372036854775807)
                then val
                else throw ("Nested block 'service' expects 0..9223372036854775807 blocks; got " + toString count);
            };

          };
        }));
        description = "empty";
      };
      "openshell_workspace" = mkUnsetOption {
        type = types.attrsOf (types.submodule ({ name, ... }: {
          _file = "generated openshell provider";
          options = {
            _name = mkOption {
              internal = true;
              type = types.str;
              default = name;
            };
            count = mkUnsetOption {
              type = types.either referenceType types.int;
              description = ''
                Used to create multiple instances of this resource/data.
              '';
            };
            for_each = mkUnsetOption {
              type = types.oneOf [ referenceType (types.attrsOf types.str) (types.listOf types.str) ];
              description = ''
                Used to create multiple instances of this resource/data from a map or set.
              '';
            };
            depends_on = mkUnsetOption {
              type = types.listOf (types.coercedTo types.attrs builtins.toString types.str);
              description = ''
                Explicit dependency references. Use this to declare hidden dependencies that OpenTofu cannot automatically infer.
              '';
            };
            provider = mkUnsetOption {
              type = types.str;
              example = "aws.west";
              description = ''
                Provider reference for selecting a non-default provider configuration.
              '';
            };

            lifecycle = mkUnsetOption {
              type = types.submodule {
                options = {
                  create_before_destroy = mkUnsetOption {
                    type = types.bool;
                    description = ''
                      When `true`, the new replacement object is created first before destroying the old one.
                    '';
                  };
                  prevent_destroy = mkUnsetOption {
                    type = types.either referenceType types.bool;
                    description = ''
                      When `true`, OpenTofu will reject any plan that would destroy this resource.
                    '';
                  };
                  ignore_changes = mkUnsetOption {
                    type = types.either (types.enum [ "all" ]) (types.listOf types.str);
                    description = ''
                      List of attribute names to ignore during updates, or "all" to ignore all attributes.
                    '';
                  };
                  replace_triggered_by = mkUnsetOption {
                    type = types.listOf types.str;
                    description = ''
                      List of resource or attribute references that trigger replacement of this resource when changed.
                    '';
                  };
                  preconditions = mkUnsetOption {
                    type = types.listOf (types.submodule {
                      options = {
                        condition = mkOption {
                          type = types.either referenceType types.str;
                          description = ''
                            A condition expression that must evaluate to true for the check to pass.
                          '';
                        };
                        error_message = mkOption {
                          type = types.str;
                          description = ''
                            Error message displayed when the condition evaluates to false.
                          '';
                        };
                      };
                    })
                    ;
                    description = ''
                      Preconditions that must be met before applying changes.
                    '';
                  };
                  postconditions = mkUnsetOption {
                    type = types.listOf (types.submodule {
                      options = {
                        condition = mkOption {
                          type = types.either referenceType types.str;
                          description = ''
                            A condition expression that must evaluate to true for the check to pass.
                          '';
                        };
                        error_message = mkOption {
                          type = types.str;
                          description = ''
                            Error message displayed when the condition evaluates to false.
                          '';
                        };
                      };
                    })
                    ;
                    description = ''
                      Postconditions that must be met after applying changes.
                    '';
                  };
                  destroy = mkUnsetOption {
                    type = types.bool;
                    description = ''
                      When `false`, OpenTofu will "forget" the resource instead of destroying it.
                    '';
                  };
                  enabled = mkUnsetOption {
                    type = types.either referenceType types.bool;
                    description = ''
                      Controls whether a resource is created and managed by OpenTofu.
                      When `false`, the resource is excluded as if it did not exist.
                    '';
                  };
                };
              };
              description = ''
                Lifecycle customizations for this resource.
              '';
            };

            "gateway" = mkOption {
              type = (types.nullOr (types.either referenceType (types.submodule {
                options = {
                  credential_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  endpoint = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  kubernetes = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  tls_ca_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  tls_certificate_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  tls_key_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  type = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                };
              })));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "generation" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "id" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "name" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "owner" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "ref" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.submodule {
                options = {
                  generation = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  id = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  name = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  owner = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  type = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                };
              })));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };


          };
        }));
        description = "empty";
      };

    };
    data = {
      "openshell_docker_gateway_readiness" = mkUnsetOption {
        type = types.attrsOf (types.submodule ({ name, ... }: {
          _file = "generated openshell provider";
          options = {
            _name = mkOption {
              internal = true;
              type = types.str;
              default = name;
            };
            count = mkUnsetOption {
              type = types.either referenceType types.int;
              description = ''
                Used to create multiple instances of this resource/data.
              '';
            };
            for_each = mkUnsetOption {
              type = types.oneOf [ referenceType (types.attrsOf types.str) (types.listOf types.str) ];
              description = ''
                Used to create multiple instances of this resource/data from a map or set.
              '';
            };
            depends_on = mkUnsetOption {
              type = types.listOf (types.coercedTo types.attrs builtins.toString types.str);
              description = ''
                Explicit dependency references. Use this to declare hidden dependencies that OpenTofu cannot automatically infer.
              '';
            };
            provider = mkUnsetOption {
              type = types.str;
              example = "aws.west";
              description = ''
                Provider reference for selecting a non-default provider configuration.
              '';
            };


            "container_id" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "ID of the gateway container.";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "endpoint" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "Gateway API origin, called without credentials.";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "engine" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "Docker engine endpoint that runs the gateway container.";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "name" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "Expected name of the gateway container.";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "owner" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "Expected value of the container's nemoclaw.nvidia.com/uid label.";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "read_trigger" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.bool)));
              description = "Defers the read until apply while unknown.";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "ready" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.bool)));
              description = "True once the running gateway answers its health call.";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "wait_timeout_seconds" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.number)));
              description = "Seconds to wait, from 0 to 300; omission checks once.";

              apply = val: if val ? __toString then builtins.toString val else val;
            };


          };
        }));
        description = "Waits for a managed Docker gateway container to run and answer its health call.";
      };
      "openshell_docker_gateway_runtime" = mkUnsetOption {
        type = types.attrsOf (types.submodule ({ name, ... }: {
          _file = "generated openshell provider";
          options = {
            _name = mkOption {
              internal = true;
              type = types.str;
              default = name;
            };
            count = mkUnsetOption {
              type = types.either referenceType types.int;
              description = ''
                Used to create multiple instances of this resource/data.
              '';
            };
            for_each = mkUnsetOption {
              type = types.oneOf [ referenceType (types.attrsOf types.str) (types.listOf types.str) ];
              description = ''
                Used to create multiple instances of this resource/data from a map or set.
              '';
            };
            depends_on = mkUnsetOption {
              type = types.listOf (types.coercedTo types.attrs builtins.toString types.str);
              description = ''
                Explicit dependency references. Use this to declare hidden dependencies that OpenTofu cannot automatically infer.
              '';
            };
            provider = mkUnsetOption {
              type = types.str;
              example = "aws.west";
              description = ''
                Provider reference for selecting a non-default provider configuration.
              '';
            };


            "apf_ca" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "APF's CA certificate, copied into the gateway's storage; empty without one.";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "apf_ca_env" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "Caller environment variable naming the CA certificate file that verifies APF.";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "apf_endpoint" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "APF's gRPC origin, when NemoClaw registers APF as the gateway's interceptor and provider-profile source.";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "command" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
              description = "The container's command.";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "config" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "Authored OpenShell gateway tables as JSON, in the chart's gatewayConfig format.";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "config_file" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "The gateway's OpenShell configuration file.";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "data_path" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "Absolute data path returned by the gateway's storage.";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "endpoint" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "Gateway HTTP origin with a loopback address and an unprivileged port.";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "entrypoint" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
              description = "The container's entrypoint.";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "env" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
              description = "The container's environment.";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "name" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "Gateway name: nc-, 16 lowercase hexadecimal characters, a hyphen, and a lowercase name.";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "openshell_telemetry" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "Whether the gateway sends OpenShell telemetry, true or false, as the deployment decided when it was compiled; omitted, the container keeps OpenShell's default.";

              apply = val: if val ? __toString then builtins.toString val else val;
            };


          };
        }));
        description = "Computes a Docker gateway container's launch from typed settings without contacting any host.";
      };
      "openshell_gateway" = mkUnsetOption {
        type = types.attrsOf (types.submodule ({ name, ... }: {
          _file = "generated openshell provider";
          options = {
            _name = mkOption {
              internal = true;
              type = types.str;
              default = name;
            };
            count = mkUnsetOption {
              type = types.either referenceType types.int;
              description = ''
                Used to create multiple instances of this resource/data.
              '';
            };
            for_each = mkUnsetOption {
              type = types.oneOf [ referenceType (types.attrsOf types.str) (types.listOf types.str) ];
              description = ''
                Used to create multiple instances of this resource/data from a map or set.
              '';
            };
            depends_on = mkUnsetOption {
              type = types.listOf (types.coercedTo types.attrs builtins.toString types.str);
              description = ''
                Explicit dependency references. Use this to declare hidden dependencies that OpenTofu cannot automatically infer.
              '';
            };
            provider = mkUnsetOption {
              type = types.str;
              example = "aws.west";
              description = ''
                Provider reference for selecting a non-default provider configuration.
              '';
            };


            "compatible" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.bool)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "compute_driver_count" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.number)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "compute_drivers" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "credential_env" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "endpoint" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "gateway_version" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "incompatibility" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "kubernetes" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "observation_json" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "read_trigger" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.bool)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "ref" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.submodule {
                options = {
                  credential_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  endpoint = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  kubernetes = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  tls_ca_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  tls_certificate_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  tls_key_env = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                  type = mkUnsetOption { type = (types.nullOr (types.either referenceType (types.str))); };
                };
              })));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "required_compute_drivers" = mkOption {
              type = (types.nullOr (types.either referenceType (types.listOf (types.nullOr (types.either referenceType (types.str))))));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "status" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "tls_ca_env" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "tls_certificate_env" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "tls_key_env" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "wait_timeout_seconds" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.number)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };


          };
        }));
        description = "empty";
      };
      "openshell_gateway_prerequisites" = mkUnsetOption {
        type = types.attrsOf (types.submodule ({ name, ... }: {
          _file = "generated openshell provider";
          options = {
            _name = mkOption {
              internal = true;
              type = types.str;
              default = name;
            };
            count = mkUnsetOption {
              type = types.either referenceType types.int;
              description = ''
                Used to create multiple instances of this resource/data.
              '';
            };
            for_each = mkUnsetOption {
              type = types.oneOf [ referenceType (types.attrsOf types.str) (types.listOf types.str) ];
              description = ''
                Used to create multiple instances of this resource/data from a map or set.
              '';
            };
            depends_on = mkUnsetOption {
              type = types.listOf (types.coercedTo types.attrs builtins.toString types.str);
              description = ''
                Explicit dependency references. Use this to declare hidden dependencies that OpenTofu cannot automatically infer.
              '';
            };
            provider = mkUnsetOption {
              type = types.str;
              example = "aws.west";
              description = ''
                Provider reference for selecting a non-default provider configuration.
              '';
            };


            "available" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.bool)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "compute_driver" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "endpoint" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "engine" = mkOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "name" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "observation_json" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "owner" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";

              apply = val: if val ? __toString then builtins.toString val else val;
            };
            "status" = mkUnsetOption {
              type = (types.nullOr (types.either referenceType (types.str)));
              description = "empty";
              readOnly = true;
              apply = val: if val ? __toString then builtins.toString val else val;
            };


          };
        }));
        description = "empty";
      };

    };
  };
  # hacky unfortunately
  options = {
    inherit (config.generated) resource data provider;
  };
}

