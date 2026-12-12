{ tofunix }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.openshell;
  toml = pkgs.formats.toml { };
  packages = import ../packages/default.nix { inherit pkgs; };
  release = import ../releases.nix;
  tofunixLib = pkgs.callPackage tofunix { };
  schema = tofunixLib.mkModule {
    moduleConfig.imports = [ ../generated/openshell-provider.nix ];
  };
  workspaceModel = import ../lib/deployment.nix { inherit lib schema; };
  enabled = lib.filterAttrs (_: g: g.enable) cfg.gateways;
  names = builtins.attrNames enabled;
  safeName = name: builtins.match "[a-zA-Z0-9][a-zA-Z0-9_-]*" name != null;
  mkGateway =
    name: g:
    let
      base = "openshell-${name}";
      state = "${cfg.stateDir}/${name}";
      account = config.users.users.${g.user} or { };
      workspaceConfig = workspaceModel.render g.workspaces;
      credentials = workspaceConfig.credentials;
      credentialFiles = lib.unique (map (credential: credential.file) credentials);
      settings = import ../runtime/gateway.nix {
        inherit lib g;
        port = g.port;
        sandboxImage = release.openshell.images.sandbox;
        supervisorImage = release.openshell.images.supervisor;
      };
      gatewayConfig = toml.generate "${base}-gateway.toml" settings;
      terraform = tofunixLib.mkModule {
        moduleConfig = {
          imports = [ ../generated/openshell-provider.nix ];
          # NemoClaw's destructive mode forbids creation. Normal applies retain
          # workspace bindings and refuse deletion until explicit teardown.
          provider.openshell.default.destroy = false;
          data.openshell_gateway.current = {
            endpoint = "https://127.0.0.1:${toString g.port}";
            required_compute_drivers = [ "podman" ];
            tls_ca_env = "OPENSHELL_TOFU_CA";
            tls_certificate_env = "OPENSHELL_TOFU_CERT";
            tls_key_env = "OPENSHELL_TOFU_KEY";
            wait_timeout_seconds = 120;
          };
          resource = workspaceConfig.resources;
        };
      };
      tofuConfig = terraform.config.finalPackage;
      applyInputs = pkgs.writeText "${base}-apply-inputs.json" (
        builtins.toJSON {
          configuration = terraform.config.final;
          user = g.user;
          credentialFiles = map (credential: { inherit (credential) env file; }) credentials;
        }
      );
    in
    {
      assertions = [
        {
          assertion = safeName name;
          message = "OpenShell gateway names must be safe unit/path components.";
        }
        {
          assertion = g.user != "root" && (account.isNormalUser or false) && (account.uid or null) != 0;
          message = "OpenShell gateway ${name} requires an existing normal, non-root user.";
        }
        {
          assertion = config.virtualisation.podman.enable;
          message = "OpenShell gateways require virtualisation.podman.enable = true.";
        }
        {
          assertion = lib.all safeName (builtins.attrNames g.workspaces);
          message = "OpenShell workspace resource keys must be safe components.";
        }
        {
          assertion =
            lib.attrByPath [ "openshell" "version" ] null settings == 2
            && lib.attrByPath [ "openshell" "gateway" "compute_driver" ] null settings == "podman"
            && lib.attrByPath [ "openshell" "gateway" "driver_dir" ] null settings == "${g.driverPackage}/bin"
            &&
              lib.attrByPath [ "openshell" "gateway" "bind_address" ] null settings
              == "127.0.0.1:${toString g.port}"
            && !(lib.attrByPath [ "openshell" "gateway" "disable_tls" ] false settings)
            && lib.attrByPath [ "openshell" "drivers" "podman" "socket_path" ] null settings == null;
          message = "OpenShell gateway ${name} settings cannot override the managed endpoint, TLS, backend or socket.";
        }
      ]
      ++ workspaceConfig.assertions;
      users.users.${g.user}.linger = true;
      environment.systemPackages = [ g.package ];
      systemd.tmpfiles.rules = [ "d ${state} 0700 ${g.user} ${account.group or "users"} -" ];
      # User units share a manager, so Requires/After genuinely order the apply
      # after its rootless gateway. A system unit cannot depend on a user unit.
      systemd.user.services."${base}-gateway" = {
        description = "OpenShell gateway ${name}";
        wantedBy = [ "default.target" ];
        requires = [
          "podman.socket"
          "podman.service"
        ];
        after = [
          "podman.socket"
          "podman.service"
        ];
        unitConfig.ConditionUser = g.user;
        path = [
          "/run/wrappers"
          config.virtualisation.podman.package
          pkgs.coreutils
        ];
        environment = {
          HOME = "%h";
          XDG_CONFIG_HOME = "%h/.local/state/openshell-instances/${name}/config";
          XDG_STATE_HOME = "%h/.local/state/openshell-instances/${name}/state";
          XDG_DATA_HOME = "%h/.local/state/openshell-instances/${name}/data";
          XDG_RUNTIME_DIR = "%t";
          OPENSHELL_GATEWAY_CONFIG = toString gatewayConfig;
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
      systemd.user.services."${base}-workspaces" = {
        description = "Apply OpenShell workspace resources for ${name}";
        wantedBy = [ "default.target" ];
        requires = [ "${base}-gateway.service" ];
        after = [ "${base}-gateway.service" ];
        unitConfig.ConditionUser = g.user;
        restartTriggers = [ tofuConfig ];
        path = [
          cfg.opentofuPackage
          pkgs.coreutils
          pkgs.diffutils
          pkgs.util-linux
        ];
        environment = {
          HOME = "%h";
          TF_IN_AUTOMATION = "1";
          CHECKPOINT_DISABLE = "1";
          OPENSHELL_TOFU_CA = "%h/.local/state/openshell-instances/${name}/tls/ca.crt";
          OPENSHELL_TOFU_CERT = "%h/.local/state/openshell-instances/${name}/tls/client/tls.crt";
          OPENSHELL_TOFU_KEY = "%h/.local/state/openshell-instances/${name}/tls/client/tls.key";
        };
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          WorkingDirectory = state;
          UMask = "0077";
          TimeoutStartSec = 300;
          LoadCredential = map (credential: "${credential.env}:${credential.file}") credentials;
          UnsetEnvironment = [
            "TF_WORKSPACE"
            "TF_DATA_DIR"
            "TF_CLI_CONFIG_FILE"
            "TF_CLI_ARGS"
            "TF_CLI_ARGS_init"
            "TF_CLI_ARGS_apply"
          ];
        };
        script = import ../runtime/apply-runner.nix {
          inherit
            lib
            applyInputs
            tofuConfig
            credentials
            ;
        };
      };
      systemd.user.paths."${base}-credentials" = lib.mkIf (credentials != [ ]) {
        description = "Watch OpenShell credentials for ${name}";
        wantedBy = [ "default.target" ];
        unitConfig.ConditionUser = g.user;
        pathConfig = {
          PathChanged = credentialFiles;
          Unit = "${base}-credentials-refresh.service";
        };
      };
      systemd.user.services."${base}-credentials-refresh" = lib.mkIf (credentials != [ ]) {
        description = "Refresh OpenShell registrations after credential rotation for ${name}";
        unitConfig.ConditionUser = g.user;
        serviceConfig = {
          Type = "oneshot";
        };
        script = ''
          exec ${pkgs.systemd}/bin/systemctl --user restart ${base}-workspaces.service
        '';
      };
    };
  instances = map (name: mkGateway name enabled.${name}) names;
  stateRules =
    lib.optional (names != [ ]) "d ${cfg.stateDir} 0711 root root -"
    ++ lib.concatMap (instance: instance.systemd.tmpfiles.rules) instances;
in
{
  options.services.openshell = {
    stateDir = lib.mkOption {
      type = lib.types.strMatching "/[A-Za-z0-9_./-]+";
      default = "/var/lib/openshell-nix";
      description = "Persistent OpenTofu state root. Each gateway gets a private owner-user subdirectory. Changing this path does not migrate existing state.";
    };
    opentofuPackage = lib.mkOption {
      type = lib.types.package;
      default = pkgs.opentofu.withPlugins (_: [
        (pkgs.callPackage ../terraform-provider-openshell.nix { })
      ]);
      description = "OpenTofu package with the OpenShell provider installed in its filesystem mirror.";
    };
    gateways = lib.mkOption {
      default = { };
      description = "Named native OpenShell gateways with distinct rootless Podman owners and typed workspaces.";
      type = lib.types.attrsOf (
        lib.types.submodule (
          { ... }: {
            options = {
              enable = lib.mkEnableOption "this OpenShell gateway" // {
                default = true;
              };
              user = lib.mkOption {
                type = lib.types.str;
                description = "Existing normal, non-root gateway owner, unique among enabled gateways.";
              };
              port = lib.mkOption {
                type = lib.types.port;
                default = 17670;
                description = "Unique loopback TLS port.";
              };
              package = lib.mkOption {
                type = lib.types.package;
                default = packages.openshell;
                description = "OpenShell CLI installed on the host.";
              };
              gatewayPackage = lib.mkOption {
                type = lib.types.package;
                default = packages.openshell-gateway;
                description = "Native gateway package compatible with the packaged OpenTofu provider.";
              };
              driverPackage = lib.mkOption {
                type = lib.types.package;
                default = packages.openshell-driver-podman;
                description = "Podman compute-driver subprocess matching the gateway release.";
              };
              settings = lib.mkOption {
                type = toml.type;
                default = { };
                description = "Nonsecret gateway TOML overrides. Endpoint, TLS and rootless Podman topology are module-managed. Never put credentials in this public Nix-store configuration.";
              };
              workspaces = lib.mkOption {
                default = { };
                description = "OpenShell workspace resources using generated provider types. Names default to attribute keys; the gateway connection is supplied by this module. Removing a declaration fails closed until explicit destructive teardown.";
                type = workspaceModel.type;
              };
            };
          }
        )
      );
    };
  };
  config = {
    assertions = [
      {
        assertion =
          builtins.length names == builtins.length (lib.unique (map (n: enabled.${n}.port) names));
        message = "OpenShell gateway ports must be unique.";
      }
      {
        assertion =
          builtins.length names == builtins.length (lib.unique (map (n: enabled.${n}.user) names));
        message = "OpenShell gateways must not share a user/Podman store.";
      }
      {
        assertion =
          names == [ ]
          || (
            cfg.stateDir != "/nix/store"
            && !lib.hasPrefix "/nix/store/" cfg.stateDir
            && lib.all (part: part != ".." && part != "." && part != "") (
              lib.tail (lib.splitString "/" cfg.stateDir)
            )
          );
        message = "OpenShell stateDir must be a canonical absolute runtime path outside /nix/store.";
      }
    ]
    ++ lib.concatMap (instance: instance.assertions) instances;
    users = lib.mkMerge (map (instance: instance.users) instances);
    environment.systemPackages = lib.concatMap (
      instance: instance.environment.systemPackages
    ) instances;
    systemd.tmpfiles.rules = stateRules;
    # switch-to-configuration reloads user units before tmpfiles-resetup.
    # Create new state paths during activation, before those units can start.
    system.activationScripts.openshell-state = lib.mkIf (names != [ ]) {
      deps = [ "users" ];
      text = ''
        ${pkgs.systemd}/bin/systemd-tmpfiles --create ${pkgs.writeText "openshell-state.conf" (lib.concatStringsSep "\n" stateRules)}
      '';
    };
    systemd.user.services = lib.mkMerge (map (instance: instance.systemd.user.services) instances);
    systemd.user.paths = lib.mkMerge (map (instance: instance.systemd.user.paths) instances);
  };
}
