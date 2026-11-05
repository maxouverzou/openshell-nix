{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.openshell;
  toml = pkgs.formats.toml { };
  yaml = pkgs.formats.yaml { };
  enabledNames = builtins.attrNames (lib.filterAttrs (_: g: g.enable) cfg.gateways);
  ports = map (n: cfg.gateways.${n}.port) enabledNames;
  users = map (n: cfg.gateways.${n}.user) enabledNames;
  safeName = n: builtins.match "[a-zA-Z0-9][a-zA-Z0-9_-]*" n != null;
  runtimePath = [
    "/run/wrappers"
    config.virtualisation.podman.package
    pkgs.coreutils
  ];
  runtimeUnits = [
    "podman.socket"
    "podman.service"
  ];
  mkGateway =
    name: g:
    let
      effectiveSettings = lib.recursiveUpdate {
        openshell = {
          version = 2;
          gateway = {
            bind_address = "127.0.0.1:${toString g.port}";
            compute_driver = "podman";
          };
          drivers.podman = {
            sandbox_runtime_image = "ghcr.io/nvidia/openshell/sandbox@sha256:e9adf9ecde328122414ad2ee8c6fc5d5b389e4cf168daf4357c46f5a77d55851";
            supervisor_image = "ghcr.io/nvidia/openshell/supervisor@sha256:fabcd01f656e9d23df4386f82e80b4f48b90f3452d7d5c58889007643a069161";
          };
        };
      } g.settings;
      cfgFile = toml.generate "openshell-${name}-gateway.toml" effectiveSettings;
      base = "openshell-${name}";
      xdg = {
        HOME = "%h";
        XDG_CONFIG_HOME = "%h/.local/state/openshell-instances/${name}/config";
        XDG_STATE_HOME = "%h/.local/state/openshell-instances/${name}/state";
        XDG_DATA_HOME = "%h/.local/state/openshell-instances/${name}/data";
        XDG_RUNTIME_DIR = "%t";
      };
      account = config.users.users.${g.user} or { };
      hasImages = g.imageArchives != [ ];
      hasProviders = g.providers != { } || g.profiles != { };
      providerConfig = pkgs.writeText "openshell-${name}-providers.json" (
        builtins.toJSON {
          inherit (g) providers profiles;
        }
      );
      metadata = pkgs.writeText "openshell-${name}-metadata.json" (
        builtins.toJSON {
          inherit name;
          gateway_endpoint = "https://127.0.0.1:${toString g.port}";
          is_remote = false;
          gateway_port = g.port;
          auth_mode = "mtls";
        }
      );
    in
    {
      assertions = [
        {
          assertion = (g.providers == { } && g.profiles == { }) || g.enrollment.enable;
          message = "OpenShell declarative providers and profiles require enrollment.enable.";
        }
        {
          assertion = lib.all safeName (builtins.attrNames g.providers ++ builtins.attrNames g.profiles);
          message = "OpenShell provider and profile names must be safe components.";
        }
        {
          assertion = lib.all (
            p:
            lib.all (
              v:
              lib.hasPrefix "/" v
              && v != "/nix/store"
              && !(lib.hasPrefix "/nix/store/" v)
              && !(builtins.hasContext v)
            ) (builtins.attrValues p.credentialFiles)
          ) (builtins.attrValues g.providers);
          message = "OpenShell credentialFiles must be absolute runtime string paths outside /nix/store.";
        }
        {
          assertion = lib.all (
            p:
            p.credentialFiles != { }
            && p.type != ""
            && lib.all (k: builtins.match "[A-Za-z_][A-Za-z0-9_]*" k != null) (
              builtins.attrNames p.credentialFiles ++ builtins.attrNames p.config
            )
          ) (builtins.attrValues g.providers);
          message = "OpenShell providers require a type, credential files, and identifier-shaped keys.";
        }
        {
          assertion = lib.all (p: lib.all (v: v != "") (builtins.attrValues p.config)) (
            builtins.attrValues g.providers
          );
          message = "OpenShell provider config values must not be empty strings.";
        }
        {
          assertion = lib.all (
            id: (g.profiles.${id}.id or null) == id && !(g.profiles.${id} ? resource_version)
          ) (builtins.attrNames g.profiles);
          message = "OpenShell profile id must match its attribute name; resource_version is managed at runtime.";
        }
        {
          assertion = lib.all safeName (builtins.attrNames g.policies);
          message = "OpenShell policy names must be safe unit/path components.";
        }
        {
          assertion = safeName name;
          message = "services.openshell.gateways names must be safe unit/path components.";
        }
        {
          assertion = g.user != "root" && (account.isNormalUser or false) && (account.uid or null) != 0;
          message = "services.openshell.gateways.${name}.user must name an existing normal, non-root user.";
        }
        {
          assertion = config.virtualisation.podman.enable;
          message = "services.openshell requires virtualisation.podman.enable = true.";
        }
        {
          assertion =
            (lib.attrByPath [ "openshell" "version" ] null effectiveSettings) == 2
            && (lib.attrByPath [ "openshell" "gateway" "compute_driver" ] null effectiveSettings) == "podman"
            &&
              (lib.attrByPath [ "openshell" "gateway" "bind_address" ] null effectiveSettings)
              == "127.0.0.1:${toString g.port}"
            && !(lib.attrByPath [ "openshell" "gateway" "disable_tls" ] false effectiveSettings)
            && (lib.attrByPath [ "openshell" "drivers" "podman" "socket_path" ] null effectiveSettings) == null;
          message = "OpenShell instance ${name} settings cannot override managed endpoint, TLS, backend or socket.";
        }
      ];
      users.users.${g.user}.linger = true;
      environment.systemPackages = [
        g.package
        pkgs.openssh
        pkgs.git
      ];
      systemd.user.services."${base}-gateway" = {
        description = "OpenShell gateway instance ${name}";
        wantedBy = [ "default.target" ];
        wants = lib.optional g.enrollment.enable "${base}-enrollment.service";
        requires = runtimeUnits ++ lib.optional hasImages "${base}-images.service";
        after = runtimeUnits ++ lib.optional hasImages "${base}-images.service";
        unitConfig.ConditionUser = g.user;
        path = runtimePath;
        environment = xdg // {
          OPENSHELL_GATEWAY_CONFIG = toString cfgFile;
          OPENSHELL_LOCAL_TLS_DIR = "%h/.local/state/openshell-instances/${name}/tls";
          OPENSHELL_PODMAN_SOCKET = "%t/podman/podman.sock";
        };
        serviceConfig = {
          ExecStartPre = [
            "${g.gatewayPackage}/bin/openshell-gateway config preflight"
            "${g.gatewayPackage}/bin/openshell-gateway generate-certs --output-dir %h/.local/state/openshell-instances/${name}/tls --server-san host.openshell.internal"
          ];
          ExecStart = "${g.gatewayPackage}/bin/openshell-gateway";
          UMask = "0077";
          Restart = "on-failure";
          RestartSec = 2;
          UnsetEnvironment = [
            "CONTAINER_HOST"
            "CONTAINER_CONNECTION"
            "DOCKER_HOST"

            # Upstream environment overrides take precedence over the generated
            # TOML. Keep the endpoint, TLS identity and backend module-controlled.
            "OPENSHELL_BIND_ADDRESS"
            "OPENSHELL_SERVER_PORT"
            "OPENSHELL_DISABLE_TLS"
            "OPENSHELL_COMPUTE_DRIVER"
            "OPENSHELL_COMPUTE_DRIVER_SOCKET"
            "OPENSHELL_TLS_CERT"
            "OPENSHELL_TLS_KEY"
            "OPENSHELL_TLS_CLIENT_CA"
          ];
        };
      };
      environment.etc = lib.mkMerge [
        (lib.mkIf g.enrollment.enable {
          "openshell/gateways/${name}/metadata.json".source = metadata;
        })
        (lib.mapAttrs' (
          policyName: policy:
          lib.nameValuePair "openshell/gateways/${name}/policies/${policyName}.yaml" {
            source = yaml.generate "openshell-${name}-${policyName}.yaml" policy;
          }
        ) g.policies)
      ];
      systemd.user.services."${base}-enrollment" = lib.mkIf g.enrollment.enable {
        description = "Enroll OpenShell CLI for gateway ${name}";
        wantedBy = [ "default.target" ];
        wants = [ "${base}-gateway.service" ];
        after = [ "${base}-gateway.service" ];
        partOf = [ "${base}-gateway.service" ];
        unitConfig.ConditionUser = g.user;
        environment.XDG_CONFIG_HOME = "%h/.config";
        path = [
          g.package
          pkgs.python3
          pkgs.coreutils
        ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          TimeoutStartSec = 125;
          UMask = "0077";
        };
        script = ''
          exec ${pkgs.python3}/bin/python ${./enroll-gateway.py} ${lib.escapeShellArg name} ${toString g.port} "$HOME/.local/state/openshell-instances/${name}/tls" ${g.package}/bin/openshell
        '';
      };
      # Explicit system-manager hook for secret provisioners. It is deliberately
      # not boot-activated: the provisioner must call it after publishing files.
      systemd.services."${base}-providers-refresh" = lib.mkIf hasProviders {
        description = "Refresh OpenShell providers for ${name} after credential provisioning";
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          User = g.user;
          TimeoutStartSec = 0;
        };
        script = ''
          uid="$(${pkgs.coreutils}/bin/id -u)"
          export XDG_RUNTIME_DIR="/run/user/$uid"
          export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
          exec ${pkgs.systemd}/bin/systemctl --user restart ${base}-providers.service
        '';
      };
      systemd.user.services."${base}-providers" = lib.mkIf hasProviders {
        description = "Reconcile OpenShell providers for ${name}";
        wantedBy = [ "default.target" ];
        requires = [ "${base}-enrollment.service" ];
        after = [ "${base}-enrollment.service" ];
        unitConfig.ConditionUser = g.user;
        environment.XDG_CONFIG_HOME = "%h/.config";
        restartIfChanged = false;
        serviceConfig = {
          Type = "oneshot";
          UMask = "0077";
        };
        script = ''
          exec ${pkgs.python3}/bin/python ${./reconcile-providers.py} ${lib.escapeShellArg name} ${toString g.port} ${g.package}/bin/openshell ${providerConfig}
        '';
      };
      systemd.user.services."${base}-images" = lib.mkIf hasImages {
        description = "Preload OpenShell instance ${name} images";
        requires = [ "podman.service" ];
        after = [ "podman.service" ];
        unitConfig.ConditionUser = g.user;
        path = runtimePath;
        # Load into the same default rootless store/config used by podman.service
        # and the gateway API; instance-specific XDG roots are gateway-only.
        environment = {
          HOME = "%h";
          XDG_RUNTIME_DIR = "%t";
        };
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          UMask = "0077";
          UnsetEnvironment = [
            "CONTAINER_HOST"
            "CONTAINER_CONNECTION"
            "DOCKER_HOST"
          ];
        };
        script = lib.concatMapStringsSep "\n" (
          archive: "podman load --input ${lib.escapeShellArg archive}"
        ) g.imageArchives;
      };
    };
  instanceOptions = { name, ... }: {
    options = {
      enable = lib.mkEnableOption "this OpenShell gateway instance" // {
        default = true;
      };
      user = lib.mkOption {
        type = lib.types.str;
        description = "Existing normal, non-root owner of this gateway and its distinct rootless Podman store; one owner cannot own multiple enabled instances.";
      };
      port = lib.mkOption {
        type = lib.types.port;
        default = 17670;
        description = "Unique loopback TLS port; defaults to 17670 and must not collide with another enabled instance.";
      };
      package = lib.mkOption {
        type = lib.types.package;
        default = pkgs.callPackage ../package.nix { };
        description = "OpenShell CLI package installed on the host and used for enrollment checks.";
      };
      gatewayPackage = lib.mkOption {
        type = lib.types.package;
        default = pkgs.callPackage ../package.nix {
          cargoPackage = "openshell-gateway";
          pname = "openshell-gateway";
          description = "OpenShell control-plane gateway";
        };
        description = "Native gateway package; keep its release compatible with the CLI and trusted runtime images.";
      };
      settings = lib.mkOption {
        type = toml.type;
        default = { };
        description = ''
          Nonsecret schema-v2 gateway TOML overrides. The managed loopback port,
          Podman backend, TLS requirement and user socket cannot be overridden.
          This configuration enters the world-readable Nix store: never put
          private keys or provider credentials here; use runtime secret paths.
        '';
      };
      enrollment.enable = lib.mkEnableOption "safe automatic owner CLI enrollment for this gateway (opt-in; never changes active gateway selection)";
      providers = lib.mkOption {
        default = { };
        description = "Gateway-scoped managed providers. Configuration and paths are public; never put secret values here.";
        type = lib.types.attrsOf (
          lib.types.submodule {
            options = {
              type = lib.mkOption {
                type = lib.types.str;
                description = "Provider profile ID.";
              };
              credentialFiles = lib.mkOption {
                type = lib.types.attrsOf lib.types.str;
                description = "Credential keys mapped to absolute runtime file paths, not Nix paths.";
              };
              config = lib.mkOption {
                type = lib.types.attrsOf lib.types.str;
                default = { };
                description = "Nonsecret provider configuration.";
              };
              adopt = lib.mkOption {
                type = lib.types.bool;
                default = false;
                description = "Explicitly allow adopting an existing provider with matching type and keys.";
              };
            };
          }
        );
      };
      profiles = lib.mkOption {
        default = { };
        description = "Nonsecret custom provider profiles, keyed by profile ID. Profile data is stored publicly in the Nix store.";
        type = lib.types.attrsOf (lib.types.attrsOf (pkgs.formats.json { }).type);
      };
      policies = lib.mkOption {
        type = lib.types.attrsOf (lib.types.attrsOf (pkgs.formats.json { }).type);
        default = { };
        description = ''
          Complete nonsecret upstream policy documents, exported as public YAML
          for explicit CLI selection. Only JSON-compatible structure is checked;
          OpenShell validates policy semantics when consuming a document.
        '';
      };
      imageArchives = lib.mkOption {
        type = lib.types.listOf lib.types.path;
        default = [ ];
        description = ''
          Optional image archives loaded into the owner's normal rootless
          Podman store before gateway startup. Configure matching image
          references in settings. Archives are reloaded after reboot; removing
          the instance never deletes images, workloads or private state.
        '';
      };
    };
  };
in
{
  options.services.openshell.gateways = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule instanceOptions);
    default = { };
    description = "Named isolated rootless OpenShell gateways: one distinct normal-user/Podman-store owner each, loopback TLS, unique ports defaulting to 17670, optional safe CLI enrollment, and retained state when disabled.";
  };
  config = {
    assertions = [
      {
        assertion = builtins.length ports == builtins.length (lib.unique ports);
        message = "OpenShell gateway instance ports must be unique.";
      }
      {
        assertion = builtins.length users == builtins.length (lib.unique users);
        message = "OpenShell gateway instances must not share a user/Podman store.";
      }
    ]
    ++ lib.concatMap (n: (mkGateway n cfg.gateways.${n}).assertions) enabledNames;
    users = lib.mkMerge (map (n: (mkGateway n cfg.gateways.${n}).users) enabledNames);
    environment.etc = lib.mkMerge (
      map (n: (mkGateway n cfg.gateways.${n}).environment.etc) enabledNames
    );
    environment.systemPackages = lib.concatMap (
      n: (mkGateway n cfg.gateways.${n}).environment.systemPackages
    ) enabledNames;
    systemd.services = lib.mkMerge (
      map (n: (mkGateway n cfg.gateways.${n}).systemd.services) enabledNames
    );
    systemd.user.services = lib.mkMerge (
      map (n: (mkGateway n cfg.gateways.${n}).systemd.user.services) enabledNames
    );
  };
}
