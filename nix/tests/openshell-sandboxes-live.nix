{ pkgs, openshellModule }:
let
  runtimeImage = "quay.io/ai-openshell/sandbox:openshell-0.1.12-runtime";
  supervisorImage = "quay.io/ai-openshell/supervisor:openshell-0.1.12-supervisor";
  images = import ./openshell-sandbox-images.nix { inherit pkgs; };
  fixtureImage = import ./openshell-sandbox-fixture-image.nix { inherit pkgs; };
  launch = builtins.toJSON {
    command = fixtureImage.command;
    environment = { };
    policy.version = 1;
    policy.network_policies = { };
    binaries = fixtureImage.binaries;
    metadata = { };
  };
in
pkgs.testers.runNixOSTest {
  name = "openshell-sandboxes-live";
  nodes.machine = { lib, config, ... }: {
    imports = [ openshellModule ];
    system.stateVersion = "24.11";
    virtualisation.podman.enable = true;
    # The supervisor's DNS policy needs a literal upstream nameserver. The
    # QEMU user-mode network exposes its local resolver at this address.
    networking.nameservers = [ "10.0.2.3" ];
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
    environment.systemPackages = [ pkgs.jq ];
    services.openshell.gateways.personal = {
      user = "alice";
      # Pin the packaged 0.1.12 runtime assets to locally loaded tags. Their
      # archive contents are fixed-output downloads selected from the upstream
      # pinned multi-platform index digests (see openshell-sandbox-images.nix).
      settings.openshell.drivers.podman = {
        sandbox_runtime_image = runtimeImage;
        supervisor_image = supervisorImage;
      };
      workspaces.example = {
        credentials.api.selected = {
          endpoints = [ "https://selected.invalid" ];
          binaries = fixtureImage.binaries;
          credentialFile = "/run/openshell-test-credentials/selected";
        };
        credentials.api.unselected = {
          endpoints = [ "https://unselected.invalid" ];
          binaries = fixtureImage.binaries;
          credentialFile = "/run/openshell-test-credentials/unselected";
        };
        credentials.inference.model = {
          api = "openai-completions";
          binaries = fixtureImage.binaries;
          server.endpoint = "https://model.invalid/v1";
          credentialFile = "/run/openshell-test-credentials/model";
        };
        sandboxes.agent = {
          image = "localhost/openshell-nix-sandbox-fixture:0.1.12";
          launch_json = launch;
          credentials.api = [ "selected" ];
          credentials.inference = [ "model" ];
          policy.explicit = {
            version = 1;
            filesystem_policy = {
              read_only = [
                "/usr"
                "/bin"
                "/etc"
                "/nix/store"
              ];
              read_write = [ "/tmp" ];
            };
          };
        };
      };
    };
    # User-scope image loading is deliberately test-only. The gateway cannot
    # see system Podman's image store, and runtime VMs never contact a registry.
    systemd.user.services.openshell-test-image-load = {
      description = "Load pinned OpenShell images for the integration test";
      wantedBy = [ "default.target" ];
      before = [ "openshell-personal-gateway.service" ];
      path = [
        config.virtualisation.podman.package
        pkgs.coreutils
      ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script = ''
        podman load --input ${images.runtime}
        podman load --input ${images.supervisor}
        podman load --input ${fixtureImage.image}
      '';
    };
    systemd.user.services.openshell-personal-gateway = {
      requires = [ "openshell-test-image-load.service" ];
      after = [ "openshell-test-image-load.service" ];
    };
    system.activationScripts.openshell-test-credentials = {
      deps = [ "users" ];
      text = ''
        install -d -m 0755 /run/openshell-test-credentials
        printf '%s\n' 'synthetic-selected-key' > /run/openshell-test-credentials/selected
        printf '%s\n' 'synthetic-unselected-key' > /run/openshell-test-credentials/unselected
        printf '%s\n' 'synthetic-model-key' > /run/openshell-test-credentials/model
        chown -R alice:users /run/openshell-test-credentials
        chmod 0400 /run/openshell-test-credentials/*
      '';
    };
    specialisation.without-sandbox.configuration.services.openshell.gateways.personal.workspaces.example.sandboxes =
      lib.mkForce { };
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
    machine.wait_until_succeeds(user("systemctl --user is-active openshell-personal-workspaces || systemctl --user is-failed openshell-personal-workspaces"), timeout=300)
    machine.succeed(user("systemctl --user is-active openshell-personal-workspaces"))
    machine.succeed(user("podman image exists ${runtimeImage}"))
    machine.succeed(user("podman image exists ${supervisorImage}"))

    state_path = "/var/lib/openshell-nix/personal/terraform.tfstate"
    config_path = "/var/lib/openshell-nix/personal/main.tf.json"
    state = json.loads(machine.succeed("cat " + state_path))
    resources = state["resources"]
    workspaces = [r for r in resources if r["type"] == "openshell_workspace"]
    assert len(workspaces) == 1, workspaces
    assert workspaces[0]["instances"][0]["attributes"]["name"] == "example"
    sandboxes = [r for r in resources if r["type"] == "openshell_sandbox"]
    assert len(sandboxes) == 1, sandboxes
    sandbox = sandboxes[0]["instances"][0]["attributes"]
    assert sandbox["name"] == "agent", sandbox
    assert sandbox["id"] and sandbox["owner"], sandbox

    # The exact provider references prove selected attachments are generated;
    # the unselected registration is intentionally absent from this sandbox.
    config = json.loads(machine.succeed("cat " + config_path))
    sandbox_resources = config["resource"]["openshell_sandbox"]
    assert len(sandbox_resources) == 1, sandbox_resources
    sandbox_config = sandbox_resources[0]["w7_example_agent"]
    refs = sandbox_config.get("providers", [])
    assert any("openshell_api.w7_example_selected.ref" in ref for ref in refs), refs
    assert any("openshell_inference.w7_example_model.ref" in ref for ref in refs), refs
    assert not any("unselected" in ref for ref in refs), refs
    for secret in ("synthetic-selected-key", "synthetic-unselected-key", "synthetic-model-key"):
        assert secret not in machine.succeed("cat " + state_path)
        assert secret not in machine.succeed("cat " + config_path)

    containers = machine.succeed(user("podman ps --filter label=openshell.ai/sandbox-id=" + sandbox["id"] + " --filter label=openshell.ai/isolation-role=sandbox --format '{{.Names}}'")).splitlines()
    assert len(containers) == 1, machine.succeed(user("podman ps -a --no-trunc"))
    container = containers[0]
    # This is a provisioning smoke check: the declared command must run.
    # Policy enforcement and credential injection are OpenShell's tests, not ours.
    machine.wait_until_succeeds(user("podman top " + shlex.quote(container) + " args | grep -F -- " + shlex.quote("${pkgs.coreutils}/bin/sleep infinity")), timeout=120)

    # Reconcile unchanged declarations without changing state or replacing the
    # running sandbox.
    before = machine.succeed("sha256sum " + state_path)
    marker_stat = "stat -c '%i:%y' /var/lib/openshell-nix/personal/.applied-config"
    before_marker = machine.succeed(marker_stat)
    inspect_id = user("podman inspect --format '{{.Id}}' " + shlex.quote(container))
    before_container_id = machine.succeed(inspect_id).strip()
    machine.succeed(user("systemctl --user restart openshell-personal-workspaces"))
    assert machine.succeed("sha256sum " + state_path) == before
    # A successful apply atomically replaces this marker, even for a no-op
    # provider plan. Its unchanged inode proves our runner took the skip branch.
    assert machine.succeed(marker_stat) == before_marker
    assert machine.succeed(inspect_id).strip() == before_container_id

    # Removing only the sandbox is a real provider deletion. Keep the workspace
    # and state directory, rather than using the module's fail-closed workspace
    # deletion guard as a proxy for sandbox lifecycle behavior.
    machine.execute("/run/current-system/specialisation/without-sandbox/bin/switch-to-configuration test")
    machine.wait_until_succeeds(user("systemctl --user is-active openshell-personal-workspaces"), timeout=300)
    after = json.loads(machine.succeed("cat " + state_path))
    assert any(r["type"] == "openshell_workspace" for r in after.get("resources", [])), after
    assert not any(r["type"] == "openshell_sandbox" for r in after.get("resources", [])), after
    assert container not in machine.succeed(user("podman ps -a --format '{{.Names}}'"))
    machine.succeed("test -d /var/lib/openshell-nix/personal")
  '';
}
