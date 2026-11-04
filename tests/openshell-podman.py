from datetime import timedelta
import json
import shlex

machine.start(allow_reboot=True)
machine.wait_for_unit("user@1000.service")
machine.succeed("test -r /etc/openshell/gateways/personal/policies/export-test.yaml")
machine.succeed("grep -q '/bin' /etc/openshell/gateways/personal/policies/export-test.yaml")


def user(command):
    return "su - operator -c " + shlex.quote(
        "set -euo pipefail; export XDG_RUNTIME_DIR=/run/user/1000; " + command
    )


def assert_selection_preserved(expected):
    current = machine.succeed(
        "cd /home/operator/.config/openshell; "
        "sha256sum active_gateway gateways/independent/metadata.json; "
        "stat -c '%n %a %u %s' active_gateway gateways/independent/metadata.json"
    )
    assert current == expected, (expected, current)
    machine.succeed("test ! -e /etc/openshell/active_gateway")


def managed_bundle_snapshot():
    # Include user metadata and all credential fixtures: hashes and stat only,
    # never private credential bytes.
    return machine.succeed(
        "cd /home/operator/.config/openshell/gateways/personal; "
        "find . -mindepth 1 -type d -exec stat -c 'dir %P %a %u' {} \\; | sort; "
        "find . -type f -exec stat -c 'file %P %a %u %s' {} \\; | sort; "
        "find . -type f -exec sha256sum {} \\; | sort"
    )


def assert_rootless_runtime():
    machine.fail("systemctl is-active --quiet podman.socket podman.service")
    machine.succeed("test ! -S /run/podman/podman.sock; test ! -S /run/docker.sock")
    machine.fail("command -v docker")
    info = json.loads(machine.succeed(user("podman info --format json")))
    assert info["host"]["security"]["rootless"] is True, info["host"]
    assert info["host"]["cgroupVersion"] == "v2", info["host"]
    pid = int(
        machine.succeed(
            user(
                "systemctl --user show openshell-personal-gateway --property MainPID --value"
            )
        ).strip()
    )
    assert pid > 0
    machine.succeed(f"test $(stat -c %u /proc/{pid}) -eq 1000")


def assert_container_security():
    containers = json.loads(
        machine.succeed(
            user(
                "podman inspect $(podman ps -aq --filter label=openshell.ai/sandbox-name=isolated)"
            )
        )
    )
    assert len(containers) == 2, containers
    roles = set()
    for container in containers:
        role = container["Config"]["Labels"]["openshell.ai/isolation-role"]
        roles.add(role)
        host = container["HostConfig"]
        assert host["Privileged"] is False, host
        # Podman serializes a nil capability list as JSON null.
        assert container["EffectiveCaps"] in (None, []), container["EffectiveCaps"]
        assert any(
            option.startswith("no-new-privileges") for option in host["SecurityOpt"]
        ), host
        if role == "sandbox":
            assert host["NetworkMode"] == "none", host
    assert roles == {"sandbox", "supervisor"}, roles


try:
    with subtest("CLI enrolls against a reachable TLS gateway"):
        machine.wait_for_open_port(17670, timeout=timedelta(seconds=90))
        machine.wait_until_succeeds(
            user("systemctl --user is-active openshell-personal-enrollment"),
            timeout=timedelta(seconds=90),
        )
        selection_before = machine.succeed(
            "cd /home/operator/.config/openshell; "
            "sha256sum active_gateway gateways/independent/metadata.json; "
            "stat -c '%n %a %u %s' active_gateway gateways/independent/metadata.json"
        )
        assert "independent" in machine.succeed(
            "cat /home/operator/.config/openshell/active_gateway"
        )
        status = json.loads(
            machine.succeed(user("openshell --gateway personal status --output json"))
        )
        assert_selection_preserved(selection_before)
        assert status["status"] == "connected", status
        assert status["authentication"]["status"] == "authenticated", status
        assert status["server"] == "https://127.0.0.1:17670", status
        assert_rootless_runtime()
        machine.wait_for_unit("user@1001.service")
        bob = "su - bob -c " + shlex.quote(
            "set -euo pipefail; export XDG_RUNTIME_DIR=/run/user/1001; openshell --gateway experiments status --output json"
        )
        bob_status = json.loads(machine.succeed(bob))
        assert bob_status["status"] == "connected", bob_status
        assert bob_status["authentication"]["status"] == "authenticated", bob_status
        assert bob_status["server"] == "https://127.0.0.1:17671", bob_status
        assert (
            machine.succeed(
                "stat -c %u /home/bob/.config/openshell/gateways/experiments/mtls/tls.key"
            ).strip()
            == "1001"
        )
        assert (
            machine.succeed(
                "stat -c %u /home/operator/.config/openshell/gateways/personal/mtls/tls.key"
            ).strip()
            == "1000"
        )
        assert (
            machine.succeed(
                "test -d /home/bob/.local/state/openshell-instances/experiments/state && echo yes"
            ).strip()
            == "yes"
        )
        before = machine.succeed(
            user(
                "cd $HOME; find .config/openshell/gateways/personal/mtls -type f -exec stat -c '%n %Y %s' {} \\; | sort; find .config/openshell/gateways/personal/mtls -type f -exec sha256sum {} \\; | sort"
            )
        )
        machine.succeed(user("systemctl --user restart openshell-personal-enrollment"))
        machine.succeed(
            user("systemctl --user is-active openshell-personal-enrollment")
        )
        after = machine.succeed(
            user(
                "cd $HOME; find .config/openshell/gateways/personal/mtls -type f -exec stat -c '%n %Y %s' {} \\; | sort; find .config/openshell/gateways/personal/mtls -type f -exec sha256sum {} \\; | sort"
            )
        )
        assert after == before, (before, after)
        assert_selection_preserved(selection_before)
        control = json.loads(
            machine.succeed(
                user("openshell --gateway independent status --output json")
            )
        )
        assert control["status"] == "connected", control
        assert control["authentication"]["status"] == "authenticated", control

        with subtest(
            "gateway SAN rotation automatically reconciles managed enrollment"
        ):
            source = "/home/operator/.local/state/openshell-instances/personal/tls"
            client = "/home/operator/.config/openshell/gateways/personal/mtls"
            jwt_before = machine.succeed(
                f"cd {source}/jwt; sha256sum signing.pem public.pem kid"
            )
            source_before = machine.succeed(
                f"cd {source}; find . -type f -exec sha256sum {{}} \\; | sort"
            )
            client_before = managed_bundle_snapshot()
            machine.succeed(
                user(
                    "systemctl --user stop openshell-personal-gateway; "
                    "export XDG_CONFIG_HOME=$HOME/.local/state/openshell-instances/personal/config "
                    "XDG_STATE_HOME=$HOME/.local/state/openshell-instances/personal/state "
                    "XDG_DATA_HOME=$HOME/.local/state/openshell-instances/personal/data; "
                    "openshell-gateway generate-certs --output-dir $HOME/.local/state/openshell-instances/personal/tls "
                    "--server-san host.openshell.internal --server-san rotation.openshell.internal"
                )
            )
            source_after = machine.succeed(
                f"cd {source}; find . -type f -exec sha256sum {{}} \\; | sort"
            )
            assert source_after != source_before, (
                "certgen did not rotate source identity"
            )
            assert (
                machine.succeed(
                    f"cd {source}/jwt; sha256sum signing.pem public.pem kid"
                )
                == jwt_before
            )
            machine.succeed(user("systemctl --user start openshell-personal-gateway"))
            machine.wait_until_succeeds(
                user("systemctl --user is-active openshell-personal-enrollment"),
                timeout=timedelta(seconds=90),
            )
            client_after = managed_bundle_snapshot()
            assert client_after != client_before, (
                "managed enrollment bundle did not refresh"
            )
            # The independent fixture intentionally held the old CA/client cert;
            # refresh only its credentials so subsequent conflict controls remain usable.
            machine.succeed(
                user(
                    "cp $HOME/.local/state/openshell-instances/personal/tls/ca.crt $HOME/.config/openshell/gateways/independent/mtls/ca.crt; "
                    "cp $HOME/.local/state/openshell-instances/personal/tls/client/tls.crt $HOME/.config/openshell/gateways/independent/mtls/tls.crt; "
                    "cp $HOME/.local/state/openshell-instances/personal/tls/client/tls.key $HOME/.config/openshell/gateways/independent/mtls/tls.key; "
                    "chmod 0600 $HOME/.config/openshell/gateways/independent/mtls/*"
                )
            )
            assert_selection_preserved(selection_before)
            status = json.loads(
                machine.succeed(
                    user("openshell --gateway personal status --output json")
                )
            )
            assert status["status"] == "connected", status
            assert status["authentication"]["status"] == "authenticated", status
            assert status["server"] == "https://127.0.0.1:17670", status
            machine.succeed(
                user(
                    "test $(stat -c %a $HOME/.config/openshell/gateways/personal/mtls/tls.key) = 600; "
                    "test -z \"$(find $HOME/.local/state/openshell-instances/personal/tls -type f -name '*.key' -perm /077 -print -quit)\""
                )
            )
            rotated_source = machine.succeed(
                f"cd {source}; find . -type f -exec sha256sum {{}} \\; | sort"
            )
            rotated_client = managed_bundle_snapshot()
            machine.succeed(user("systemctl --user restart openshell-personal-gateway"))
            machine.wait_until_succeeds(
                user("systemctl --user is-active openshell-personal-enrollment"),
                timeout=timedelta(seconds=90),
            )
            assert (
                machine.succeed(
                    f"cd {source}; find . -type f -exec sha256sum {{}} \\; | sort"
                )
                == rotated_source
            )
            assert managed_bundle_snapshot() == rotated_client
            assert_selection_preserved(selection_before)

        baseline = "/home/operator/.local/state/enrollment-test-baseline"
        machine.succeed(
            user(
                f"rm -rf {baseline}; cp -a $HOME/.config/openshell/gateways/personal/mtls {baseline}; "
                f"chmod 0700 {baseline}"
            )
        )

        def conflict(label, setup, diagnostic, remove_metadata=False):
            with subtest(label):
                machine.succeed(user(setup))
                unchanged = managed_bundle_snapshot()
                machine.fail(
                    user("systemctl --user restart openshell-personal-enrollment"),
                    timeout=timedelta(seconds=30),
                )
                machine.succeed(
                    user("systemctl --user is-failed openshell-personal-enrollment")
                )
                logs = machine.succeed(
                    user(
                        "journalctl --user -u openshell-personal-enrollment "
                        "--since=-2min --no-pager -o cat"
                    )
                )
                assert diagnostic in logs, logs
                assert managed_bundle_snapshot() == unchanged
                control = json.loads(
                    machine.succeed(
                        user("openshell --gateway independent status --output json")
                    )
                )
                assert control["status"] == "connected", control
                assert control["authentication"]["status"] == "authenticated", control
                machine.succeed(
                    user(
                        f"rm -rf $HOME/.config/openshell/gateways/personal/mtls; "
                        f"cp -a {baseline} $HOME/.config/openshell/gateways/personal/mtls; "
                        + (
                            "rm -f $HOME/.config/openshell/gateways/personal/metadata.json; "
                            if remove_metadata
                            else ""
                        )
                        + "systemctl --user reset-failed openshell-personal-enrollment; "
                        "systemctl --user restart openshell-personal-enrollment"
                    )
                )
                machine.succeed(
                    user("systemctl --user is-active openshell-personal-enrollment")
                )
                machine.succeed(
                    user("openshell --gateway personal status --output json")
                )
                assert_selection_preserved(selection_before)

        conflict(
            "refuses existing user registration metadata even for matching endpoint",
            "mkdir -p $HOME/.config/openshell/gateways/personal; "
            'printf \'%s\\n\' \'{"name":"personal","gateway_endpoint":"https://127.0.0.1:17670","is_remote":false,"gateway_port":17670,"auth_mode":"mtls"}\' > $HOME/.config/openshell/gateways/personal/metadata.json; '
            "chmod 0600 $HOME/.config/openshell/gateways/personal/metadata.json",
            "user registration already exists",
            remove_metadata=True,
        )
        conflict(
            "refuses unmanaged credential directory",
            "rm -rf $HOME/.config/openshell/gateways/personal/mtls; "
            "mkdir -m 0700 $HOME/.config/openshell/gateways/personal/mtls; "
            "printf fixture > $HOME/.config/openshell/gateways/personal/mtls/unmanaged",
            "unmanaged credential bundle",
        )
        conflict(
            "refuses malformed ownership marker",
            "printf '{not-json\\n' > $HOME/.config/openshell/gateways/personal/mtls/.openshell-nix-owner.json",
            "malformed ownership metadata",
        )
        conflict(
            "refuses modified managed credential bytes",
            "printf x >> $HOME/.config/openshell/gateways/personal/mtls/tls.crt",
            "was modified",
        )
        conflict(
            "refuses modified managed credential mode",
            "chmod 0644 $HOME/.config/openshell/gateways/personal/mtls/tls.key",
            "was modified",
        )

    with subtest("public CLI creates, executes, stops, starts and deletes a workload"):
        machine.succeed(
            user(
                "openshell --gateway personal sandbox create --name smoke --from localhost/openshell-alpine:3.22.2 --detach -- /bin/sh -c 'sleep 86400'"
            ),
            timeout=timedelta(seconds=180),
        )
        machine.wait_until_succeeds(
            user(
                "openshell --gateway personal sandbox exec smoke --no-tty -- /bin/sh -c 'echo lifecycle-ok > /sandbox/marker; cat /sandbox/marker' | grep -Fx lifecycle-ok"
            ),
            timeout=timedelta(seconds=120),
        )
        machine.succeed(
            user("openshell --gateway personal sandbox stop smoke"),
            timeout=timedelta(seconds=120),
        )
        machine.fail(
            user(
                "openshell --gateway personal sandbox exec smoke --no-tty -- /bin/true"
            )
        )
        machine.succeed(
            user("openshell --gateway personal sandbox start smoke"),
            timeout=timedelta(seconds=180),
        )
        machine.wait_until_succeeds(
            user(
                "openshell --gateway personal sandbox exec smoke --no-tty -- cat /sandbox/marker | grep -Fx lifecycle-ok"
            ),
            timeout=timedelta(seconds=120),
        )
        machine.succeed(
            user("openshell --gateway personal sandbox delete smoke"),
            timeout=timedelta(seconds=120),
        )
        machine.wait_until_succeeds(
            user(
                "names=$(openshell --gateway personal sandbox list --names) && ! printf '%s\n' \"$names\" | grep -Fx smoke"
            ),
            timeout=timedelta(seconds=60),
        )

    with subtest("filesystem policy denies operations that ordinary DAC permits"):
        # Baseline uses the identical OCI identity and files, without OpenShell.
        machine.succeed(
            user(
                "podman run --rm --network=none --cap-drop=all --security-opt=no-new-privileges localhost/openshell-fixture:1 /bin/sh -ec 'cat /policy-hidden/value; echo changed > /policy-readonly/value'"
            )
        )
        machine.succeed(
            user(
                "openshell --gateway personal sandbox create --name isolated --from localhost/openshell-fixture:1 --policy /etc/openshell/gateways/personal/policies/export-test.yaml --detach -- /bin/sh -c 'sleep 86400'"
            ),
            timeout=timedelta(seconds=180),
        )
        assert "readable-control" in machine.succeed(
            user(
                "openshell --gateway personal sandbox exec isolated --no-tty -- cat /policy-readonly/value"
            )
        )
        machine.succeed(
            user(
                "openshell --gateway personal sandbox exec isolated --no-tty -- /bin/sh -ec 'if cat /policy-hidden/value > /sandbox/read-out 2>/sandbox/read-error; then exit 1; fi; grep -i \"permission denied\" /sandbox/read-error'"
            )
        )
        machine.succeed(
            user(
                "openshell --gateway personal sandbox exec isolated --no-tty -- /bin/sh -ec 'if (echo changed > /policy-readonly/value) 2>/sandbox/write-error; then exit 1; fi; grep -i \"permission denied\" /sandbox/write-error'"
            )
        )

    with subtest("real workload containers retain rootless isolation"):
        assert_container_security()
        assert (
            machine.succeed(
                user(
                    "openshell --gateway personal sandbox exec isolated --no-tty -- id -u"
                )
            ).strip()
            == "1000"
        )

    with subtest("network policy denies a reachable controlled destination"):
        machine.wait_for_unit("openshell-http-allowed.service")
        machine.wait_for_unit("openshell-http-denied.service")
        # Same rootless runtime and image can reach both fixture ports without
        # OpenShell; the negative check cannot pass merely because the VM is offline.
        for port in [18080, 18081]:
            assert "network-control" in machine.succeed(
                user(
                    f"podman run --rm --network=host --cap-drop=all --security-opt=no-new-privileges localhost/openshell-fixture:1 wget -qO- -T 5 http://192.168.1.1:{port}/"
                )
            )
        assert "network-control" in machine.succeed(
            user(
                "openshell --gateway personal sandbox exec isolated --no-tty -- wget -qO- -T 5 http://192.168.1.1:18080/"
            )
        )
        denial = machine.fail(
            user(
                "openshell --gateway personal sandbox exec isolated --no-tty -- wget -O- -T 5 http://192.168.1.1:18081/ 2>&1"
            )
        )
        assert "permission denied" in denial.lower(), denial
        # A positive check after denial guards against a dead workload/proxy.
        assert "network-control" in machine.succeed(
            user(
                "openshell --gateway personal sandbox exec isolated --no-tty -- wget -qO- -T 5 http://192.168.1.1:18080/"
            )
        )

    with subtest("declarative disable and re-enable retain private state and workload"):
        machine.succeed(
            user(
                "openshell --gateway personal sandbox exec isolated --no-tty -- "
                "/bin/sh -ec 'echo retention-control > /sandbox/retention-marker'"
            )
        )
        machine.succeed(user("openshell --gateway personal sandbox stop isolated"))
        identity_command = (
            "cd $HOME; find .local/state/openshell-instances/personal/tls "
            ".config/openshell/gateways/personal/mtls -type f -print0 | sort -z | xargs -0 sha256sum"
        )
        retained_identity = machine.succeed(user(identity_command))
        machine.succeed(
            "test -n \"$(find /home/operator/.local/state/openshell-instances/personal -type f -name '*.db' -print -quit)\""
        )
        enabled_system = machine.succeed("readlink -f /run/current-system").strip()
        disabled_system = machine.succeed(
            "readlink -f /run/current-system/specialisation/without-personal"
        ).strip()
        assert enabled_system != disabled_system, (enabled_system, disabled_system)
        machine.succeed(
            f"{shlex.quote(disabled_system)}/bin/switch-to-configuration test",
            timeout=timedelta(seconds=180),
        )
        assert (
            machine.succeed("readlink -f /run/current-system").strip()
            == disabled_system
        )
        machine.succeed("test ! -e /etc/openshell/gateways/personal/metadata.json")
        machine.succeed(
            "test ! -e /etc/systemd/user/openshell-personal-gateway.service"
        )
        machine.succeed(user("systemctl --user daemon-reload"))
        machine.succeed(
            bob.replace(
                "openshell --gateway experiments status --output json",
                "systemctl --user daemon-reload",
            )
        )
        machine.wait_until_succeeds(
            bob.replace(
                "openshell --gateway experiments status --output json",
                "systemctl --user is-active openshell-experiments-gateway",
            ),
            timeout=timedelta(seconds=60),
        )
        machine.succeed(
            "test -d /home/operator/.local/state/openshell-instances/personal/tls; "
            "test -n \"$(find /home/operator/.local/state/openshell-instances/personal -type f -name '*.db' -print -quit)\"; "
            "test -f /home/operator/.config/openshell/gateways/personal/mtls/tls.key"
        )
        machine.succeed(
            f"{shlex.quote(enabled_system)}/bin/switch-to-configuration test",
            timeout=timedelta(seconds=180),
        )
        assert (
            machine.succeed("readlink -f /run/current-system").strip() == enabled_system
        )
        machine.succeed("test -f /etc/openshell/gateways/personal/metadata.json")
        machine.succeed("test -e /etc/systemd/user/openshell-personal-gateway.service")
        machine.succeed(user("systemctl --user daemon-reload"))
        machine.succeed(
            bob.replace(
                "openshell --gateway experiments status --output json",
                "systemctl --user daemon-reload",
            )
        )
        machine.wait_for_open_port(17670, timeout=timedelta(seconds=90))
        assert machine.succeed(user(identity_command)) == retained_identity
        assert (
            json.loads(
                machine.succeed(
                    user("openshell --gateway personal status --output json")
                )
            )["authentication"]["status"]
            == "authenticated"
        )
        machine.succeed(user("openshell --gateway personal sandbox start isolated"))
        machine.wait_until_succeeds(
            user(
                "openshell --gateway personal sandbox exec isolated --no-tty -- "
                "cat /sandbox/retention-marker | grep -Fx retention-control"
            ),
            timeout=timedelta(seconds=120),
        )

    with subtest(
        "reboot preserves enrollment, identity, sandbox state and explicit recovery"
    ):
        machine.succeed(
            user(
                "openshell --gateway personal sandbox exec isolated --no-tty -- /bin/sh -ec 'echo reboot-control > /sandbox/reboot-marker'"
            )
        )
        before = json.loads(
            machine.succeed(
                user("openshell --gateway personal sandbox get isolated --output json")
            )
        )
        policy_before = machine.succeed(
            user("openshell --gateway personal sandbox get isolated --policy-only")
        )
        identity_command = (
            "cd $HOME; find .local/state/openshell-instances/personal/tls .config/openshell/gateways/personal/mtls "
            "-type f -print0 | sort -z | xargs -0 sha256sum"
        )
        identity_before = machine.succeed(user(identity_command))
        assert "jwt/signing.pem" in identity_before, identity_before
        assert "ca.crt" in identity_before, identity_before
        machine.reboot()
        machine.wait_for_unit("user@1000.service")
        machine.wait_for_open_port(17670, timeout=timedelta(seconds=90))
        # No gateway add/login after reboot: persisted client identity must work.
        status = json.loads(
            machine.succeed(user("openshell --gateway personal status --output json"))
        )
        assert status["status"] == "connected", status
        assert status["authentication"]["status"] == "authenticated", status
        assert status["gateway"] == "personal", status
        assert_selection_preserved(selection_before)
        assert_rootless_runtime()
        assert machine.succeed(user(identity_command)) == identity_before
        after = json.loads(
            machine.succeed(
                user("openshell --gateway personal sandbox get isolated --output json")
            )
        )
        assert before["id"] == after["id"], (before, after)
        assert (
            machine.succeed(
                user("openshell --gateway personal sandbox get isolated --policy-only")
            )
            == policy_before
        )
        # Accept either stopped or auto-recovered workloads. Normalize via public
        # CLI stop/start, not podman start or a private gateway database update.
        machine.succeed(
            user("openshell --gateway personal sandbox stop isolated"),
            timeout=timedelta(seconds=120),
        )
        machine.succeed(
            user("openshell --gateway personal sandbox start isolated"),
            timeout=timedelta(seconds=180),
        )
        machine.wait_until_succeeds(
            user(
                "openshell --gateway personal sandbox exec isolated --no-tty -- cat /sandbox/reboot-marker | grep -Fx reboot-control"
            ),
            timeout=timedelta(seconds=120),
        )
        assert_container_security()
        denial = machine.fail(
            user(
                "openshell --gateway personal sandbox exec isolated --no-tty -- cat /policy-hidden/value 2>&1"
            )
        )
        assert "permission denied" in denial.lower(), denial
        assert "network-control" in machine.succeed(
            user(
                "openshell --gateway personal sandbox exec isolated --no-tty -- wget -qO- -T 5 http://192.168.1.1:18080/"
            )
        )
        denial = machine.fail(
            user(
                "openshell --gateway personal sandbox exec isolated --no-tty -- wget -O- -T 5 http://192.168.1.1:18081/ 2>&1"
            )
        )
        assert "permission denied" in denial.lower(), denial
        machine.succeed(
            user("openshell --gateway personal sandbox delete isolated"),
            timeout=timedelta(seconds=120),
        )
        machine.wait_until_succeeds(
            user(
                "names=$(openshell --gateway personal sandbox list --names) && ! printf '%s\\n' \"$names\" | grep -Fx isolated"
            ),
            timeout=timedelta(seconds=60),
        )


except Exception:
    # Keep useful diagnostics in the derivation log without dumping private keys
    # or container environments (which contain short-lived gateway tokens).
    try:
        print(
            machine.execute(
                user(
                    "journalctl --user --no-pager -b -u openshell-personal-gateway -u openshell-personal-enrollment -u openshell-personal-images -u podman"
                ),
                timeout=timedelta(seconds=30),
            )[1]
        )
        print(
            machine.execute(
                user(
                    "for id in $(podman ps -aq --filter label=openshell.managed=true); "
                    'do echo "--- container $id"; podman logs "$id"; done'
                ),
                timeout=timedelta(seconds=30),
            )[1]
        )
    except Exception as diagnostic_error:
        print(f"Diagnostic collection failed: {diagnostic_error}")
    raise
