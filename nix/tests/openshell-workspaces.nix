{ pkgs, openshellModule }:
let
  # Fixtures exercise systemd and persistent apply semantics without pulling
  # container images or requiring a live registry/model server.
  gateway = pkgs.writeShellScriptBin "openshell-gateway" ''
    set -euo pipefail
    case "''${1:-}" in
      config) exit 0 ;;
      generate-certs)
        mkdir -p "$OPENSHELL_LOCAL_TLS_DIR/client"
        touch "$OPENSHELL_LOCAL_TLS_DIR/ca.crt" "$OPENSHELL_LOCAL_TLS_DIR/client/tls.crt" "$OPENSHELL_LOCAL_TLS_DIR/client/tls.key"
        exit 0 ;;
    esac
    touch "$HOME/gateway-started"
    exec ${pkgs.coreutils}/bin/sleep infinity
  '';
  tofu = pkgs.writeShellScriptBin "tofu" ''
    set -euo pipefail
    test -f "$HOME/gateway-started"
    test -r "$OPENSHELL_TOFU_CA"
    test -r "$OPENSHELL_TOFU_CERT"
    test -r "$OPENSHELL_TOFU_KEY"
    printf '%s\n' "$1" >> calls
    case "$1" in
      init) mkdir -p .terraform; touch .terraform.lock.hcl ;;
      apply)
        # Model the real provider's retained-workspace deletion guard.
        if test -f terraform.tfstate \
          && ${pkgs.jq}/bin/jq -e '(.openshell_workspace // [] | length) > 0' terraform.tfstate >/dev/null \
          && ${pkgs.jq}/bin/jq -e '(.resource.openshell_workspace // [] | length) == 0' main.tf.json >/dev/null; then
          exit 1
        fi
        if test -f terraform.tfstate; then cp terraform.tfstate terraform.tfstate.backup; fi
        ${pkgs.jq}/bin/jq '.resource // {}' main.tf.json > terraform.tfstate
        if test -e fail-next; then rm fail-next; exit 1; fi
        ;;
      *) exit 1 ;;
    esac
  '';
in
pkgs.testers.runNixOSTest {
  name = "openshell-workspaces";
  nodes.machine = { lib, ... }: {
    imports = [ openshellModule ];
    system.stateVersion = "24.11";
    virtualisation.podman.enable = true;
    environment.systemPackages = [ pkgs.jq ];
    services.openshell = {
      stateDir = "/var/lib/openshell-test";
      opentofuPackage = tofu;
      gateways = {
        alpha = {
          user = "alice";
          package = gateway;
          gatewayPackage = gateway;
          driverPackage = gateway;
          workspaces.first.credentials.api.late = {
            endpoints = [ "https://api.example.invalid" ];
            binaries = [ "/bin/sleep" ];
            credentialFile = "/var/lib/openshell-late-secrets/key";
          };
          workspaces.first.sandboxes.worker = {
            image = "fixture@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
            launch_json = builtins.toJSON {
              command = [
                "/bin/sleep"
                "infinity"
              ];
              environment = { };
              policy = {
                version = 1;
                network_policies = { };
              };
              binaries = [ "/bin/sleep" ];
              metadata = { };
            };
            policy.explicit = {
              version = 1;
              filesystem_policy.read_write = [ "/tmp" ];
            };
          };
        };
        beta = {
          user = "bob";
          port = 17671;
          package = gateway;
          gatewayPackage = gateway;
          driverPackage = gateway;
        };
      };
    };
    users.users.alice = {
      isNormalUser = true;
      uid = 1000;
    };
    users.users.bob = {
      isNormalUser = true;
      uid = 1001;
    };
    specialisation.added.configuration.services.openshell.gateways.alpha.workspaces.second = { };
    specialisation.empty.configuration.services.openshell.gateways.alpha.workspaces = lib.mkForce { };
    specialisation.disabled.configuration.services.openshell.gateways.alpha.enable = false;
    specialisation.new-state.configuration.services.openshell.stateDir =
      lib.mkForce "/var/lib/openshell-new-state";
    specialisation.new-state-without-sandbox.configuration = {
      services.openshell.stateDir = lib.mkForce "/var/lib/openshell-new-state";
      services.openshell.gateways.alpha.workspaces.first.sandboxes = lib.mkForce { };
    };
    virtualisation.memorySize = 2048;
  };
  testScript = builtins.readFile ./openshell-workspaces.py;
}
