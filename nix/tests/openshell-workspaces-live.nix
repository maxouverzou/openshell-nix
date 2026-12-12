{ pkgs, openshellModule }:
pkgs.testers.runNixOSTest {
  name = "openshell-workspaces-live";
  nodes.machine = { lib, ... }: {
    imports = [ openshellModule ];
    system.stateVersion = "24.11";
    virtualisation.podman.enable = true;
    users.users.alice = {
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
    services.openshell.gateways.personal = {
      user = "alice";
      workspaces.example = {
        credentials.api.bookings = {
          endpoints = [ "https://api.example.invalid" ];
          binaries = [ "/usr/bin/curl" ];
          credentialFile = "/run/openshell-test-credentials/api";
        };
        credentials.inference.model = {
          api = "openai-completions";
          binaries = [ "/usr/bin/agent" ];
          server.endpoint = "https://model.example.invalid/v1";
          credentialFile = "/run/openshell-test-credentials/model";
        };
      };
    };
    specialisation.empty.configuration.services.openshell.gateways.personal.workspaces =
      lib.mkForce
        { };
    system.activationScripts.openshell-test-credentials = {
      deps = [ "users" ];
      text = ''
        install -d -m 0755 /run/openshell-test-credentials
        for name in api model; do
          if ! test -f /run/openshell-test-credentials/$name; then
            cat /proc/sys/kernel/random/uuid > /run/openshell-test-credentials/$name
          fi
          chown alice:users /run/openshell-test-credentials/$name
          chmod 0400 /run/openshell-test-credentials/$name
        done
      '';
    };
    virtualisation.memorySize = 4096;
    virtualisation.cores = 2;
  };
  testScript = ''
    import json
    import shlex

    def user(command):
        return "su - alice -c " + shlex.quote("export XDG_RUNTIME_DIR=/run/user/1000; " + command)

    machine.start()
    machine.wait_for_unit("user@1000.service")
    machine.wait_until_succeeds(user("systemctl --user is-active openshell-personal-workspaces || systemctl --user is-failed openshell-personal-workspaces"), timeout=240)
    machine.succeed(user("systemctl --user is-active openshell-personal-workspaces"))
    state_path = "/var/lib/openshell-nix/personal/terraform.tfstate"
    state = json.loads(machine.succeed("cat " + state_path))
    workspaces = [r for r in state["resources"] if r["type"] == "openshell_workspace"]
    assert len(workspaces) == 1, workspaces
    attrs = workspaces[0]["instances"][0]["attributes"]
    assert attrs["name"] == "example", attrs
    assert attrs["id"], attrs
    assert attrs["owner"], attrs
    assert attrs["generation"], attrs
    registrations = [r for r in state["resources"] if r["type"] in ("openshell_api", "openshell_inference")]
    assert len(registrations) == 2, registrations
    api = next(r for r in registrations if r["type"] == "openshell_api")["instances"][0]["attributes"]
    inference = next(r for r in registrations if r["type"] == "openshell_inference")["instances"][0]["attributes"]
    assert api["name"] == "bookings" and inference["name"] == "model"
    for name in ("api", "model"):
        secret = machine.succeed("cat /run/openshell-test-credentials/" + name).strip()
        assert secret not in machine.succeed("cat " + state_path)
        assert secret not in machine.succeed("cat /var/lib/openshell-nix/personal/main.tf.json")
    before = machine.succeed("sha256sum " + state_path)
    machine.succeed(user("systemctl --user restart openshell-personal-workspaces"))
    assert machine.succeed("sha256sum " + state_path) == before
    # Atomic replacement exercises the real user path unit and LoadCredential refresh.
    machine.succeed("cat /proc/sys/kernel/random/uuid > /run/openshell-test-credentials/api.next; chown alice:users /run/openshell-test-credentials/api.next; chmod 0400 /run/openshell-test-credentials/api.next; mv /run/openshell-test-credentials/api.next /run/openshell-test-credentials/api")
    old_digest = api["credential_digest"]
    machine.wait_until_succeeds("test \"$(sha256sum " + state_path + ")\" != " + shlex.quote(before.strip()), timeout=60)
    observed = json.loads(machine.succeed("cat " + state_path))
    updated = next(r for r in observed["resources"] if r["type"] == "openshell_api")["instances"][0]["attributes"]
    assert updated["id"] == api["id"], updated
    assert updated["credential_digest"] != old_digest
    secret = machine.succeed("cat /run/openshell-test-credentials/api").strip()
    assert secret not in machine.succeed("cat " + state_path)
    assert secret not in machine.succeed("journalctl --user-unit=openshell-personal-workspaces --no-pager")
    machine.wait_until_succeeds(user("systemctl --user is-active openshell-personal-workspaces"), timeout=60)
    # Missing secrets must fail before OpenTofu can mutate state, and path
    # activation must recover once the secret is available again.
    stable = machine.succeed("sha256sum " + state_path)
    machine.succeed("mv /run/openshell-test-credentials/model /run/openshell-test-credentials/model.saved")
    machine.wait_until_succeeds(user("systemctl --user is-failed openshell-personal-workspaces"), timeout=60)
    assert machine.succeed("sha256sum " + state_path) == stable
    machine.succeed("mv /run/openshell-test-credentials/model.saved /run/openshell-test-credentials/model")
    machine.wait_until_succeeds(user("systemctl --user is-active openshell-personal-workspaces"), timeout=60)
    assert machine.succeed("sha256sum " + state_path) == stable
    machine.execute("/run/current-system/specialisation/empty/bin/switch-to-configuration test")
    machine.wait_until_succeeds(user("systemctl --user is-failed openshell-personal-workspaces"), timeout=60)
    state = json.loads(machine.succeed("cat " + state_path))
    assert [r for r in state.get("resources", []) if r["type"] == "openshell_workspace"], state
    machine.succeed("test ! -e /var/lib/openshell-nix/personal/.applied-config")
  '';
}
