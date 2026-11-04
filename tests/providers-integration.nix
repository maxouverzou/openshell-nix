{ pkgs, openshell, openshell-gateway, openshellModule }:
let
  nixosLib = import (pkgs.path + "/nixos/lib") { };
in
nixosLib.runTest {
  name = "openshell-providers-integration";
  hostPkgs = pkgs;
  nodes.machine = { lib, ... }: {
    imports = [ (import ./podman-node.nix { inherit pkgs openshell openshell-gateway openshellModule; }) ];
    services.openshell.gateways.personal = {
      providers.managed = {
        type = "synthetic";
        credentialFiles.api_token = "/run/openshell-test-credential";
      };
      profiles.synthetic = {
        id = "synthetic";
        display_name = "Synthetic profile";
        credentials = [ { name = "api_token"; description = "Test token"; required = true; auth_style = "bearer"; header_name = "Authorization"; } ];
        endpoints = [ { host = "example.invalid"; port = 443; protocol = "rest"; tls = "skip"; allow_uninspected_credentials = true; access = "read-write"; enforcement = "enforce"; } ];
        binaries = [ "/bin/curl" ];
      };
    };
    environment.systemPackages = [ pkgs.python3 ];
    environment.etc."openshell-reconcile-test.py".source = ../modules/reconcile-providers.py;
    environment.etc."openshell-profile-test.json".text = builtins.toJSON {
      id = "synthetic"; display_name = "Synthetic profile";
      credentials = [ { name = "api_token"; description = "Test token"; required = true; auth_style = "bearer"; header_name = "Authorization"; } ];
      endpoints = [ { host = "example.invalid"; port = 443; protocol = "rest"; tls = "skip"; allow_uninspected_credentials = true; access = "read-write"; enforcement = "enforce"; } ];
      binaries = [ "/bin/curl" ];
    };
    systemd.tmpfiles.rules = [ "f /run/openshell-test-credential 0600 operator users - -" ];
    systemd.user.services.openshell-personal-providers.wantedBy = lib.mkForce [ ];
  };
  testScript = builtins.readFile ./providers-integration.py;
}
