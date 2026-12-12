import shlex

machine.start(allow_reboot=True)


def user(command, name="alice", uid=1000):
    return "su - " + name + " -c " + shlex.quote(
        f"export XDG_RUNTIME_DIR=/run/user/{uid}; " + command
    )


def switch(name):
    return machine.execute(
        f"/run/current-system/specialisation/{name}/bin/switch-to-configuration test"
    )


def calls():
    return machine.succeed("cat /var/lib/openshell-test/alpha/calls").splitlines()


machine.wait_for_unit("user@1000.service")
machine.wait_for_unit("user@1001.service")
with subtest("credentials first provisioned after boot trigger automatic recovery"):
    machine.wait_until_succeeds(user("systemctl --user is-failed openshell-alpha-workspaces"), timeout=60)
    machine.succeed("test ! -f /var/lib/openshell-test/alpha/terraform.tfstate")
    machine.succeed("install -d -m 0755 /var/lib/openshell-late-secrets; printf 'fixture-late-key\\n' > /var/lib/openshell-late-secrets/key; chown alice:users /var/lib/openshell-late-secrets/key; chmod 0400 /var/lib/openshell-late-secrets/key")
    machine.wait_until_succeeds(user("systemctl --user is-active openshell-alpha-workspaces"), timeout=60)
machine.wait_until_succeeds(user("systemctl --user is-active openshell-beta-workspaces", "bob", 1001))

with subtest("gateway ordering, private persistent state and typed workspace configuration"):
    assert calls() == ["init", "apply"]
    machine.succeed("jq -e '.openshell_sandbox[0].w5_first_worker.name == \"worker\"' /var/lib/openshell-test/alpha/terraform.tfstate")
    machine.succeed("test $(stat -c %a /var/lib/openshell-test/alpha) = 700")
    machine.succeed("test $(stat -c %U /var/lib/openshell-test/alpha) = alice")
    machine.fail(user("cat /var/lib/openshell-test/beta/terraform.tfstate"))
    machine.succeed("jq -e '.openshell_workspace[0].first.name == \"first\"' /var/lib/openshell-test/alpha/terraform.tfstate")
    machine.succeed("test ! -d /home/alice/.config/openshell/gateways")

with subtest("unchanged restarts and reboots do not apply"):
    machine.succeed(user("systemctl --user restart openshell-alpha-workspaces"))
    assert calls() == ["init", "apply"]
    machine.reboot()
    machine.wait_for_unit("user@1000.service")
    machine.wait_until_succeeds(user("systemctl --user is-active openshell-alpha-workspaces"))
    assert calls() == ["init", "apply"]

with subtest("a configuration change applies, failed changes retry without losing state"):
    machine.succeed("touch /var/lib/openshell-test/alpha/fail-next")
    switch("added")
    machine.wait_until_succeeds(user("systemctl --user is-failed openshell-alpha-workspaces"))
    assert calls() == ["init", "apply", "init", "apply"]
    machine.succeed("test -s /var/lib/openshell-test/alpha/terraform.tfstate.backup")
    machine.succeed("test ! -e /var/lib/openshell-test/alpha/.applied-config")
    machine.succeed(user("systemctl --user restart openshell-alpha-workspaces"))
    assert calls() == ["init", "apply"] * 3
    machine.succeed("jq -e '.openshell_workspace | length == 2' /var/lib/openshell-test/alpha/terraform.tfstate")
    machine.succeed(user("systemctl --user restart openshell-alpha-workspaces"))
    assert calls() == ["init", "apply"] * 3

with subtest("workspace removal fails closed and preserves bindings"):
    # Specialisations belong to the base generation, not to each other.
    machine.execute("/run/booted-system/specialisation/empty/bin/switch-to-configuration test")
    machine.wait_until_succeeds(user("systemctl --user is-failed openshell-alpha-workspaces"))
    assert calls() == ["init", "apply"] * 4
    machine.succeed("jq -e '.openshell_workspace | length == 2' /var/lib/openshell-test/alpha/terraform.tfstate")
    machine.succeed("test ! -e /var/lib/openshell-test/alpha/.applied-config")

with subtest("disabling a gateway retains state and stops its units"):
    machine.succeed("/run/booted-system/specialisation/disabled/bin/switch-to-configuration test")
    machine.fail(user("systemctl --user is-active openshell-alpha-gateway"))
    machine.fail(user("systemctl --user is-active openshell-alpha-workspaces"))
    machine.succeed("test -s /var/lib/openshell-test/alpha/terraform.tfstate")

with subtest("activation creates a new state path before reloading user units"):
    machine.succeed("/run/booted-system/specialisation/new-state/bin/switch-to-configuration test")
    machine.wait_until_succeeds(user("systemctl --user is-active openshell-alpha-workspaces"))
    new_calls = machine.succeed("cat /var/lib/openshell-new-state/alpha/calls").splitlines()
    assert new_calls == ["init", "apply"], new_calls
    machine.succeed("test $(stat -c %a /var/lib/openshell-new-state/alpha) = 700")
    machine.succeed("test -s /var/lib/openshell-test/alpha/terraform.tfstate")

with subtest("sandbox removal changes the configuration without deleting its workspace"):
    machine.succeed("/run/booted-system/specialisation/new-state-without-sandbox/bin/switch-to-configuration test")
    machine.wait_until_succeeds(user("systemctl --user is-active openshell-alpha-workspaces"))
    new_calls = machine.succeed("cat /var/lib/openshell-new-state/alpha/calls").splitlines()
    assert new_calls == ["init", "apply"] * 2, new_calls
    machine.succeed("jq -e 'has(\"openshell_sandbox\") | not' /var/lib/openshell-new-state/alpha/terraform.tfstate")
    machine.succeed("jq -e '.openshell_workspace | length == 1' /var/lib/openshell-new-state/alpha/terraform.tfstate")
