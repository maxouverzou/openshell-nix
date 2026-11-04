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
    # Match hactar's deployed public profile; the credential is synthetic.
    environment.etc."openshell-pi-profile-test.json".text = builtins.toJSON {
      id = "pi-openrouter";
      display_name = "Pi via OpenRouter";
      description = "OpenRouter access for sandboxed Pi";
      category = "inference";
      inference_capable = true;
      credentials = [{ name = "api_key"; description = "OpenRouter API key"; env_vars = [ "OPENROUTER_API_KEY" ]; required = true; auth_style = "bearer"; header_name = "authorization"; }];
      discovery.credentials = [ "api_key" ];
      endpoints = [{ host = "openrouter.ai"; port = 443; protocol = "rest"; access = "read-write"; enforcement = "enforce"; }];
      binaries = [ "/nix/store/fisi9algzl2pcxb2xfhgp2yw5mzjfdwg-nodejs-slim-24.21.0/bin/node" ];
    };
    systemd.tmpfiles.rules = [ "f /run/openshell-test-credential 0600 operator users - -" ];
    systemd.user.services.openshell-personal-providers.wantedBy = lib.mkForce [ ];
  };
  testScript = builtins.readFile ./providers-integration.py;
}
