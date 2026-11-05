# Consume the public module; only workload/network fixtures belong to this harness.
{
  pkgs,
  openshell,
  openshell-gateway,
  openshellModule,
}:
{ ... }:
let
  images = import ./images.nix { inherit pkgs; };
  fixtureImage = import ./fixture-image.nix { inherit pkgs; };
  httpRoot = pkgs.writeTextDir "index.html" "network-control\n";
  httpFixture = port: {
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" ];
    serviceConfig = {
      DynamicUser = true;
      ExecStart = "${pkgs.python3}/bin/python -m http.server ${toString port} --bind 192.168.1.1 --directory ${httpRoot}";
    };
  };
in
{
  imports = [ openshellModule ];

  services.openshell.gateways.experiments = {
    user = "bob";
    port = 17671;
    enrollment.enable = true;
    package = openshell;
    gatewayPackage = openshell-gateway;
  };
  specialisation.without-personal.configuration = {
    services.openshell.gateways.personal.enable = false;
    # The independent-registration fixture depends on personal gateway PKI.
    systemd.user.services.openshell-test-independent-registration.enable = false;
    systemd.user.services.openshell-personal-enrollment.enable = false;
  };
  services.openshell.gateways.personal = {
    user = "operator";
    enrollment.enable = true;
    package = openshell;
    gatewayPackage = openshell-gateway;
    policies.export-test = {
      version = 1;
      filesystem_policy = {
        include_workdir = true;
        read_only = [
          "/bin"
          "/nix/store"
          "/etc"
          "/proc"
          "/dev/urandom"
          "/policy-readonly"
        ];
        read_write = [
          "/sandbox"
          "/tmp"
          "/dev/null"
        ];
      };
      landlock.compatibility = "hard_requirement";
      process = {
        run_as_user = "sandbox";
        run_as_group = "sandbox";
      };
      network_policies.fixture = {
        name = "fixture";
        endpoints = [
          {
            host = "192.168.1.1";
            port = 18080;
            allowed_ips = [ "192.168.1.1/32" ];
          }
        ];
        binaries = [ { path = "/**"; } ];
      };
    };
    settings.openshell.drivers.podman = {
      sandbox_runtime_image = "localhost/openshell-sandbox:0.1.7";
      supervisor_image = "localhost/openshell-supervisor:0.1.7";
      default_image = "localhost/openshell-alpine:3.22.2";
      image_pull_policy = "never";
    };
    imageArchives = [
      images.sandbox
      images.supervisor
      images.alpine
      fixtureImage
    ];
  };

  users.users.bob = {
    isNormalUser = true;
    uid = 1001;
    subUidRanges = [
      {
        startUid = 200000;
        count = 65536;
      }
    ];
    subGidRanges = [
      {
        startGid = 200000;
        count = 65536;
      }
    ];
  };
  users.users.operator = {
    isNormalUser = true;
    uid = 1000;
    subUidRanges = [
      {
        startUid = 100000;
        count = 65536;
      }
    ];
    subGidRanges = [
      {
        startGid = 100000;
        count = 65536;
      }
    ];
  };
  # An offline VM still needs a literal resolver for supervisor qualification.
  # No public DNS or registry is required by the smoke workload.
  networking.nameservers = [ "127.0.0.1" ];
  # Used to invoke the actual release cert generator for the rotation scenario.
  environment.systemPackages = [ openshell-gateway ];
  virtualisation.podman.enable = true;
  virtualisation.docker.enable = false;
  virtualisation.podman.dockerCompat = false;
  virtualisation.podman.dockerSocket.enable = false;
  # The upstream module enables both scopes. Mask the rootful API explicitly.
  systemd.services.podman.enable = false;
  systemd.sockets.podman.enable = false;
  # Both destinations are genuinely reachable. Policy, not absent networking,
  # must explain denial of the second port. No Internet or DNS is involved.
  systemd.services.openshell-http-allowed = httpFixture 18080;
  systemd.services.openshell-http-denied = httpFixture 18081;
  # Test-only independent user registration, created after gateway PKI exists and
  # before managed enrollment. It points at the same local backend; it does not
  # provision another gateway or represent product-managed selection behavior.
  systemd.user.services.openshell-test-independent-registration = {
    description = "Test fixture: independent OpenShell user registration";
    requires = [ "openshell-personal-gateway.service" ];
    after = [ "openshell-personal-gateway.service" ];
    wantedBy = [ "default.target" ];
    unitConfig.ConditionUser = "operator";
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      UMask = "0077";
    };
    script = ''
      set -euo pipefail
      root="$HOME/.config/openshell"
      tls="$HOME/.local/state/openshell-instances/personal/tls"
      install -d -m 0700 "$root/gateways/independent/mtls"
      for file in ca.crt tls.crt tls.key; do
        if [ ! -e "$root/gateways/independent/mtls/$file" ]; then
          case "$file" in
            ca.crt) source="$tls/ca.crt" ;;
            *) source="$tls/client/$file" ;;
          esac
          cp "$source" "$root/gateways/independent/mtls/$file"
          chmod 0600 "$root/gateways/independent/mtls/$file"
        fi
      done
      if [ ! -e "$root/gateways/independent/metadata.json" ]; then
        printf '%s\n' '{"name":"independent","gateway_endpoint":"https://127.0.0.1:17670","is_remote":false,"gateway_port":17670,"auth_mode":"mtls"}' > "$root/gateways/independent/metadata.json"
        chmod 0600 "$root/gateways/independent/metadata.json"
      fi
      if [ ! -e "$root/active_gateway" ]; then
        printf 'independent\n' > "$root/active_gateway"
        chmod 0600 "$root/active_gateway"
      fi
    '';
  };
  systemd.user.services.openshell-personal-enrollment = {
    requires = [ "openshell-test-independent-registration.service" ];
    after = [ "openshell-test-independent-registration.service" ];
  };
  environment.etc."openshell-test-policy.yaml".source = ./policy.yaml;
  virtualisation.restrictNetwork = true;
  virtualisation.memorySize = 4096;
  virtualisation.diskSize = 8192;
  virtualisation.cores = 2;
}
