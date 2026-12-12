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
      workspaces.example = { };
    };
    specialisation.empty.configuration.services.openshell.gateways.personal.workspaces =
      lib.mkForce
        { };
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
    before = machine.succeed("sha256sum " + state_path)
    machine.succeed(user("systemctl --user restart openshell-personal-workspaces"))
    assert machine.succeed("sha256sum " + state_path) == before
    machine.execute("/run/current-system/specialisation/empty/bin/switch-to-configuration test")
    machine.wait_until_succeeds(user("systemctl --user is-failed openshell-personal-workspaces"), timeout=60)
    state = json.loads(machine.succeed("cat " + state_path))
    assert [r for r in state.get("resources", []) if r["type"] == "openshell_workspace"], state
    machine.succeed("test ! -e /var/lib/openshell-nix/personal/.applied-config")
  '';
}
