{ pkgs, openshellModule }:
let
  lib = pkgs.lib;
  evaluate =
    extra:
    import (pkgs.path + "/nixos/lib/eval-config.nix") {
      system = "x86_64-linux";
      modules = [
        openshellModule
        {
          system.stateVersion = "24.11";
          boot.loader.grub.devices = [ "nodev" ];
          fileSystems."/" = {
            device = "nodev";
            fsType = "tmpfs";
          };
          virtualisation.podman.enable = true;
          users.users.alice = {
            isNormalUser = true;
            uid = 1000;
          };
          users.users.bob = {
            isNormalUser = true;
            uid = 1001;
          };
        }
        extra
      ];
    };
  force = extra: builtins.deepSeq (evaluate extra).config.system.build.toplevel.drvPath true;
  rejects = extra: !(builtins.tryEval (force extra)).success;
  empty = (evaluate { }).config;
  instance = {
    services.openshell.gateways.alpha = {
      user = "alice";
      workspaces.example = { };
    };
  };
  one = (evaluate instance).config;
  disabled =
    (evaluate {
      services.openshell.gateways.alpha = {
        enable = false;
        user = "missing";
      };
    }).config;
  unit = one.systemd.user.services.openshell-alpha-workspaces;
  sandboxSpec = {
    image = "docker.io/library/alpine@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
    launch_json = builtins.toJSON {
      command = [ "/usr/bin/agent" ];
      environment = { };
      policy = {
        version = 1;
        network_policies = { };
      };
      binaries = [
        "/usr/bin/agent"
        "/usr/bin/curl"
      ];
      metadata = { };
    };
  };
  registrationConfig = {
    services.openshell.gateways.alpha = {
      user = "alice";
      workspaces.example = {
        sandboxes.agent = sandboxSpec // {
          credentials.api = [ "bookings" ];
          credentials.inference = [ "model" ];
          cpu = "1";
          memory = "512Mi";
          policy.explicit = {
            version = 1;
            filesystem_policy = {
              read_only = [ "/usr" ];
              read_write = [ "/tmp" ];
            };
          };
        };
        sandboxes.isolated = sandboxSpec;
        sandboxes.structured = {
          image = sandboxSpec.image;
          launch = {
            command = [ "/usr/bin/agent" ];
            environment.MODE = "safe";
            binaries = [ "/usr/bin/agent" ];
            policy.version = 1;
            metadata.team = "research";
          };
        };
        credentials.api.bookings = {
          endpoints = [ "https://api.example.invalid" ];
          binaries = [ "/usr/bin/curl" ];
          credentialFile = "/run/secrets/bookings";
        };
        credentials.inference.model = {
          api = "openai-completions";
          binaries = [ "/usr/bin/agent" ];
          server.endpoint = "https://model.example.invalid/v1";
          credentialFile = "/run/secrets/model";
        };
      };
    };
  };
  registrations = (evaluate registrationConfig).config;
  registeredWorkspace = registrations.services.openshell.gateways.alpha.workspaces.example;
  invalidApi =
    attributes:
    rejects {
      services.openshell.gateways.alpha = {
        user = "alice";
        workspaces.example.credentials.api.bookings = attributes;
      };
    };
  invalidSandbox =
    attributes:
    rejects {
      imports = [ registrationConfig ];
      services.openshell.gateways.alpha.workspaces.example.sandboxes.agent = attributes;
    };
  checks = [
    (force instance)
    (force registrationConfig)
    (registeredWorkspace.sandboxes.agent.name == "agent")
    (registeredWorkspace.sandboxes.agent.owner == "\${openshell_workspace.example.owner}")
    (registeredWorkspace.sandboxes.agent.workspace == "\${openshell_workspace.example.ref}")
    (
      registeredWorkspace.sandboxes.agent.providers == [
        "\${openshell_api.w7_example_bookings.ref}"
        "\${openshell_inference.w7_example_model.ref}"
      ]
    )
    (invalidSandbox { credentials.api = lib.mkForce [ "missing" ]; })
    (invalidSandbox { image = lib.mkForce 123; })
    (invalidSandbox { policy.explicit.version = lib.mkForce "not-a-number"; })
    (invalidSandbox { id = "computed-only"; })
    (invalidSandbox { unknown = true; })
    (invalidSandbox { count = 2; })
    (invalidSandbox { for_each = [ "one" ]; })
    (invalidSandbox { provider = "openshell.other"; })
    (invalidSandbox { launch = { command = [ "/bin/true" ]; }; launch_json = "{}"; })
    (registeredWorkspace.credentials.api.bookings.name == "bookings")
    (registeredWorkspace.credentials.api.bookings.workspace == "\${openshell_workspace.example.ref}")
    (lib.hasPrefix "OPENSHELL_CREDENTIAL_" registeredWorkspace.credentials.api.bookings.credential_env)
    (builtins.stringLength registeredWorkspace.credentials.api.bookings.credential_env <= 63)
    (lib.hasPrefix "OPENSHELL_CREDENTIAL_" registeredWorkspace.credentials.inference.model.server.credential_env)
    (registeredWorkspace.credentials.inference.model.server.type == "inference_server")
    (
      builtins.length registrations.systemd.user.services.openshell-alpha-workspaces.serviceConfig.LoadCredential
      == 2
    )
    (
      registrations.systemd.user.paths.openshell-alpha-credentials.pathConfig.PathChanged == [
        "/run/secrets/bookings"
        "/run/secrets/model"
      ]
    )
    (invalidApi { credentialFile = "/nix/store/plain-secret"; })
    (invalidApi { credentialFile = "relative-secret"; })
    (invalidApi { credentialFile = "/run/secrets/../secret"; })
    (invalidApi { credentialFile = "${pkgs.coreutils}/secret"; })
    (invalidApi { endpoints = 123; })
    (invalidApi { credential = "must-not-be-inline"; })
    (invalidApi { credential_digest = "computed-only"; })
    (invalidApi { count = 2; })
    (invalidApi { for_each = [ "one" ]; })
    (invalidApi { provider = "openshell.other"; })
    (lib.filter (lib.hasPrefix "openshell-") (builtins.attrNames empty.systemd.user.services) == [ ])
    (lib.filter (lib.hasPrefix "openshell-") (builtins.attrNames disabled.systemd.user.services) == [ ])
    (one.services.openshell.gateways.alpha.workspaces.example.name == "example")
    (
      one.services.openshell.gateways.alpha.workspaces.example.gateway
      == "\${data.openshell_gateway.current.ref}"
    )
    (unit.serviceConfig.Type == "oneshot")
    unit.serviceConfig.RemainAfterExit
    (unit.serviceConfig.WorkingDirectory == "/var/lib/openshell-nix/alpha")
    (unit.requires == [ "openshell-alpha-gateway.service" ])
    (unit.after == [ "openshell-alpha-gateway.service" ])
    (builtins.length unit.restartTriggers == 1)
    (
      builtins.attrNames (lib.filterAttrs (n: _: lib.hasPrefix "openshell-" n) one.systemd.user.services)
      == [
        "openshell-alpha-gateway"
        "openshell-alpha-workspaces"
      ]
    )
    (rejects {
      services.openshell.gateways.alpha = {
        user = "alice";
        enrollment.enable = true;
      };
    })
    (rejects {
      services.openshell.gateways.alpha = {
        user = "alice";
        providers.example = { };
      };
    })
    (rejects {
      services.openshell.gateways.alpha = {
        user = "alice";
        workspaces.example.name = 123;
      };
    })
    (rejects {
      services.openshell.gateways.alpha = {
        user = "alice";
        workspaces.example.unknown = true;
      };
    })
    (rejects {
      services.openshell.gateways.alpha = {
        user = "alice";
        workspaces.example.id = "computed";
      };
    })
    (rejects { services.openshell.gateways.alpha = { user = "alice"; workspaces.example.count = 2; }; })
    (rejects { services.openshell.gateways.alpha = { user = "alice"; workspaces.example.for_each = [ "one" ]; }; })
    (rejects { services.openshell.gateways.alpha = { user = "alice"; workspaces.example.provider = "openshell.other"; }; })
    (rejects { services.openshell.gateways.alpha.user = "root"; })
    (rejects { services.openshell.gateways.alpha.user = "missing"; })
    (rejects {
      services.openshell.gateways = {
        alpha.user = "alice";
        beta.user = "bob";
      };
    })
    (rejects {
      services.openshell.gateways = {
        alpha.user = "alice";
        beta = {
          user = "alice";
          port = 17671;
        };
      };
    })
    (rejects {
      services.openshell.stateDir = "/nix/store/state";
      services.openshell.gateways.alpha.user = "alice";
    })
    (rejects {
      services.openshell.stateDir = "/var/lib/../state";
      services.openshell.gateways.alpha.user = "alice";
    })
    (rejects {
      virtualisation.podman.enable = lib.mkForce false;
      services.openshell.gateways.alpha.user = "alice";
    })
    (rejects {
      services.openshell.gateways.alpha = {
        user = "alice";
        settings.openshell.gateway.disable_tls = true;
      };
    })
  ];
in
assert lib.all (check: check) checks;
pkgs.runCommand "openshell-module-options"
  {
    nativeBuildInputs = [
      registrations.services.openshell.opentofuPackage
      pkgs.jq
    ];
  }
  ''
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME" project
    export TF_IN_AUTOMATION=1
    cd project
    cp ${builtins.head registrations.systemd.user.services.openshell-alpha-workspaces.restartTriggers} main.tf.json
    tofu init -backend=false -input=false
    tofu validate
    jq -e '[.resource.openshell_sandbox[] | to_entries[] | .value] as $sandboxes |
      ($sandboxes | length == 3) and
      ($sandboxes | map(select(.name == "structured"))[0].launch_json | fromjson | .command == ["/usr/bin/agent"]) and
      ($sandboxes | map(select(.name == "agent"))[0].providers | length == 2) and
      ($sandboxes | map(select(.name == "isolated"))[0] | has("providers") | not)' main.tf.json
    mkdir -p "$out"
    cp main.tf.json "$out/"
  ''
