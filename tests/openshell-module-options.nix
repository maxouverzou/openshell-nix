{ pkgs, openshellModule }:
let
  lib = pkgs.lib;
  evalConfig = pkgs.path + "/nixos/lib/eval-config.nix";
  base = {
    imports = [ openshellModule ];
    virtualisation.podman.enable = true;
    fileSystems."/" = {
      device = "nodev";
      fsType = "tmpfs";
    };
    boot.loader.grub.devices = [ "nodev" ];
    system.stateVersion = "24.11";
    users.users.alice = {
      isNormalUser = true;
      uid = 1000;
    };
    users.users.bob = {
      isNormalUser = true;
      uid = 1001;
    };
  };
  eval =
    extra:
    import evalConfig {
      system = "x86_64-linux";
      modules = [
        base
        extra
      ];
    };
  force = system: builtins.deepSeq system.config.system.build.toplevel.drvPath true;
  accepted = extra: (builtins.tryEval (force (eval extra))).success;
  rejected = extra: !(builtins.tryEval (force (eval extra))).success;
  noGateways = eval { };
  one = eval { services.openshell.gateways.alpha.user = "alice"; };
  disabled = eval {
    services.openshell.gateways.alpha = {
      user = "missing";
      enable = false;
    };
  };
  noEnrollment = eval {
    services.openshell.gateways.alpha = {
      user = "alice";
      enrollment.enable = false;
    };
  };
  policyDocument = {
    version = 1;
    filesystem_policy = {
      read_only = [ "/bin" ];
    };
    extension = {
      nested = [
        true
        42
        null
      ];
    };
  };
  policySystems = eval {
    services.openshell.gateways = {
      alpha = {
        user = "alice";
        policies.example = policyDocument;
      };
      beta = {
        user = "bob";
        port = 17671;
        policies.example = {
          version = 2;
        };
      };
      disabled = {
        user = "missing";
        enable = false;
        policies.example = policyDocument;
      };
    };
  };
  alphaPolicy =
    policySystems.config.environment.etc."openshell/gateways/alpha/policies/example.yaml".source;
  betaPolicy =
    policySystems.config.environment.etc."openshell/gateways/beta/policies/example.yaml".source;
  valid =
    builtins.deepSeq noGateways.config.system.build.toplevel.drvPath true
    && builtins.attrNames noGateways.config.systemd.user.services == [ ]
    && !(builtins.hasAttr "openshell/gateways/alpha/metadata.json" noGateways.config.environment.etc)
    && one.config.services.openshell.gateways.alpha.port == 17670
    && builtins.hasAttr "openshell-alpha-gateway" one.config.systemd.user.services
    && !(builtins.hasAttr "openshell/gateways/alpha/metadata.json" noEnrollment.config.environment.etc)
    && !(builtins.hasAttr "openshell-alpha-enrollment" noEnrollment.config.systemd.user.services)
    && builtins.attrNames disabled.config.systemd.user.services == [ ]
    && !(builtins.hasAttr "openshell/gateways/alpha/metadata.json" disabled.config.environment.etc)
    && accepted {
      services.openshell.gateways = {
        alpha = {
          user = "alice";
          port = 17670;
        };
        beta = {
          user = "bob";
          port = 17671;
        };
      };
    }
    && rejected {
      services.openshell.gateways = {
        alpha = {
          user = "alice";
          port = 17670;
        };
        beta = {
          user = "bob";
          port = 17670;
        };
      };
    }
    && rejected {
      services.openshell.gateways = {
        alpha = {
          user = "alice";
          port = 17670;
        };
        beta = {
          user = "alice";
          port = 17671;
        };
      };
    }
    && rejected { services.openshell.gateways.alpha.user = "root"; }
    && rejected { services.openshell.gateways.alpha.user = "missing"; };
in
assert builtins.deepSeq noGateways.config.system.build.toplevel.drvPath true;
assert
  builtins.filter (name: lib.hasPrefix "openshell-" name) (
    builtins.attrNames noGateways.config.systemd.user.services
  ) == [ ];
assert
  !(builtins.hasAttr "openshell/gateways/alpha/metadata.json" noGateways.config.environment.etc);
assert one.config.services.openshell.gateways.alpha.port == 17670;
assert builtins.hasAttr "openshell-alpha-gateway" one.config.systemd.user.services;
assert lib.all
  (
    name:
    builtins.elem name one.config.systemd.user.services.openshell-alpha-gateway.serviceConfig.UnsetEnvironment
  )
  [
    "OPENSHELL_BIND_ADDRESS"
    "OPENSHELL_SERVER_PORT"
    "OPENSHELL_DISABLE_TLS"
    "OPENSHELL_COMPUTE_DRIVER"
    "OPENSHELL_COMPUTE_DRIVER_SOCKET"
    "OPENSHELL_TLS_CERT"
    "OPENSHELL_TLS_KEY"
    "OPENSHELL_TLS_CLIENT_CA"
  ];
assert
  !(builtins.hasAttr "openshell/gateways/alpha/metadata.json" noEnrollment.config.environment.etc);
assert !(builtins.hasAttr "openshell-alpha-enrollment" noEnrollment.config.systemd.user.services);
assert
  builtins.filter (name: lib.hasPrefix "openshell-" name) (
    builtins.attrNames disabled.config.systemd.user.services
  ) == [ ];
assert !(builtins.hasAttr "openshell/gateways/alpha/metadata.json" disabled.config.environment.etc);
assert accepted {
  services.openshell.gateways = {
    alpha = {
      user = "alice";
      port = 17670;
    };
    beta = {
      user = "bob";
      port = 17671;
    };
  };
};
assert rejected {
  services.openshell.gateways = {
    alpha = {
      user = "alice";
      port = 17670;
    };
    beta = {
      user = "bob";
      port = 17670;
    };
  };
};
assert rejected {
  services.openshell.gateways = {
    alpha = {
      user = "alice";
      port = 17670;
    };
    beta = {
      user = "alice";
      port = 17671;
    };
  };
};
assert accepted {
  services.openshell.gateways.alpha = {
    user = "alice";
    enrollment.enable = true;
    providers.example = {
      type = "openai";
      credentialFiles.OPENAI_API_KEY = "/run/secrets/example";
    };
    profiles.custom = {
      id = "custom";
      display_name = "Example";
    };
  };
};
assert accepted {
  services.openshell.gateways.alpha = {
    user = "alice";
    enrollment.enable = true;
    providers.example = {
      type = "openai";
      credentialFiles.KEY = "/run/secrets/key";
      config.region = " ";
    };
  };
};
assert rejected {
  services.openshell.gateways.alpha = {
    user = "alice";
    enrollment.enable = true;
    providers.example = {
      type = "openai";
      credentialFiles.KEY = "/run/secrets/key";
      config.region = "";
    };
  };
};
assert rejected {
  services.openshell.gateways.alpha = {
    user = "alice";
    providers.example = {
      type = "openai";
      credentialFiles.KEY = "/run/secrets/key";
    };
  };
};
assert rejected {
  services.openshell.gateways.alpha = {
    user = "alice";
    enrollment.enable = true;
    providers.example = {
      type = "openai";
      credentialFiles.KEY = "/nix/store/secret";
    };
  };
};
assert rejected {
  services.openshell.gateways.alpha = {
    user = "alice";
    enrollment.enable = true;
    profiles.custom = {
      id = "different";
    };
  };
};
assert builtins.hasAttr "openshell/gateways/alpha/policies/example.yaml"
  policySystems.config.environment.etc;
assert builtins.hasAttr "openshell/gateways/beta/policies/example.yaml"
  policySystems.config.environment.etc;
assert
  !(builtins.hasAttr "openshell/gateways/disabled/policies/example.yaml" policySystems.config.environment.etc);
assert
  !(builtins.hasAttr "openshell/gateways/alpha/metadata.json" policySystems.config.environment.etc);
assert
  !(builtins.hasAttr "openshell/gateways/alpha/policies/example.yaml" one.config.environment.etc);
assert accepted {
  services.openshell.gateways.alpha = {
    user = "alice";
    policies.example = policyDocument;
  };
};
assert rejected {
  services.openshell.gateways.alpha = {
    user = "alice";
    policies."../bad" = { };
  };
};
assert rejected {
  services.openshell.gateways.alpha = {
    user = "alice";
    policies.example = "bad";
  };
};
assert rejected {
  services.openshell.gateways.alpha = {
    user = "alice";
    policies.example.bad = _: true;
  };
};
assert rejected { services.openshell.gateways.alpha.user = "root"; };
assert rejected { services.openshell.gateways.alpha.user = "missing"; };
pkgs.runCommand "openshell-module-options"
  { nativeBuildInputs = [ (pkgs.python3.withPackages (p: [ p.pyyaml ])) ]; }
  ''
    python - <<'PY'
    import yaml
    with open('${alphaPolicy}') as f:
        assert yaml.safe_load(f) == {"version": 1, "filesystem_policy": {"read_only": ["/bin"]}, "extension": {"nested": [True, 42, None]}}
    with open('${betaPolicy}') as f:
        assert yaml.safe_load(f) == {"version": 2}
    PY
    touch "$out"
  ''
