#!/usr/bin/env python3
"""Reconcile explicitly owned providers using only runtime credential file inputs."""
import fcntl
import hashlib
import json
import os
from pathlib import Path
import stat
import subprocess
import sys
import tempfile


def fail(message):
    raise RuntimeError(message)


def fingerprint(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def main():
    name, port, cli, config_path = sys.argv[1:]
    desired = json.loads(Path(config_path).read_text())
    endpoint = f"https://127.0.0.1:{int(port)}"
    home = Path.home()
    # Do not pass inherited OpenShell overrides, tokens, or tracing settings.
    env = {"HOME": str(home), "PATH": "/usr/bin:/bin"}
    if os.environ.get("XDG_CONFIG_HOME"):
        env["XDG_CONFIG_HOME"] = os.environ["XDG_CONFIG_HOME"]
    base = [cli, "--gateway", name, "--gateway-endpoint", endpoint, "--workspace", "default"]

    def call(*args, json_output=False):
        try:
            result = subprocess.run(base + list(args), env=env, capture_output=True, timeout=120, check=False)
        except (OSError, subprocess.TimeoutExpired):
            fail("CLI unavailable or timed out; outcome may be uncertain")
        # Never forward CLI output, including server errors, into the journal.
        if result.returncode:
            fail("CLI command failed; outcome may be uncertain")
        if json_output:
            try:
                return json.loads(result.stdout)
            except (ValueError, UnicodeDecodeError):
                fail("CLI returned invalid JSON")

    status = call("status", "--output", "json", json_output=True)
    if not isinstance(status, dict) or status.get("status") != "connected" or status.get("server") != endpoint or status.get("authentication", {}).get("status") != "authenticated":
        fail("managed loopback gateway is not authenticated")

    # Preflight all declared sources before making any mutation. The patched CLI
    # independently validates and opens them again when transmitting credentials.
    for spec in desired["providers"].values():
        # Gateway updates interpret an empty value as deletion, not a value.
        if any(value == "" for value in spec["config"].values()):
            fail("provider config values must not be empty")
        for path in spec["credentialFiles"].values():
            try:
                resolved = os.path.realpath(path)
                if not os.path.isabs(path) or resolved == "/nix/store" or resolved.startswith("/nix/store/"):
                    fail("credential file must be an absolute non-store runtime path")
                fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK)
                try:
                    if not stat.S_ISREG(os.fstat(fd).st_mode):
                        fail("credential file is not a regular file")
                    if not os.read(fd, 1):
                        fail("credential file is empty")
                finally:
                    os.close(fd)
            except OSError:
                fail("credential file is missing or unreadable")

    root = home / ".local/state/openshell-instances" / name
    root.mkdir(mode=0o700, parents=True, exist_ok=True)
    state_path = root / "providers-owner.json"
    lock_path = root / "providers-owner.lock"
    lock_fd = os.open(lock_path, os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW, 0o600)
    with os.fdopen(lock_fd, "r+") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if state_path.is_symlink():
            fail("unsafe ownership state")
        if state_path.exists():
            state = json.loads(state_path.read_text())
            if state.get("version") != 1 or not isinstance(state.get("providers"), dict) or not isinstance(state.get("profiles"), dict):
                fail("invalid ownership state")
        else:
            state = {"version": 1, "providers": {}, "profiles": {}}

        def save():
            fd, path = tempfile.mkstemp(prefix=".providers-owner-", dir=root)
            try:
                with os.fdopen(fd, "w") as stream:
                    json.dump(state, stream, sort_keys=True)
                    stream.write("\n")
                    stream.flush()
                    os.fsync(stream.fileno())
                os.replace(path, state_path)
            finally:
                if os.path.exists(path):
                    os.unlink(path)

        def profiles():
            result = call("profile", "list", "--type", "provider", "--output", "json", json_output=True)
            if not isinstance(result, list):
                fail("unexpected profile catalog")
            return result

        def exported(profile_id):
            result = call("profile", "export", profile_id, "--output", "json", json_output=True)
            if not isinstance(result, dict) or result.get("id") != profile_id:
                fail("unexpected profile export")
            return result

        for profile_id, definition in sorted(desired["profiles"].items()):
            if not isinstance(definition, dict) or definition.get("id") != profile_id or "resource_version" in definition:
                fail("profile ID mismatch or manually supplied resource_version")
            matches = [p for p in profiles() if p.get("id") == profile_id]
            record = state["profiles"].get(profile_id)
            if matches and not record:
                fail("refusing to take over an unmanaged profile")
            if record and not matches:
                fail("owned profile disappeared")
            if len(matches) > 1:
                fail("ambiguous profile scope")
            current = exported(profile_id) if matches else None
            if record and fingerprint(current) != record["observed"]:
                fail("owned profile changed externally")
            wanted = fingerprint(definition)
            if not record or wanted != record["desired"]:
                data = dict(definition)
                if record:
                    version = current.get("resource_version")
                    if not isinstance(version, int) or version <= 0:
                        fail("profile has no usable resource version")
                    data["resource_version"] = version
                # Only nonsecret profile definitions are written to this temporary file.
                with tempfile.NamedTemporaryFile(mode="w", suffix=".json", dir=os.environ.get("XDG_RUNTIME_DIR")) as stream:
                    json.dump(data, stream)
                    stream.flush()
                    if record:
                        call("profile", "update", profile_id, "--file", stream.name)
                    else:
                        call("profile", "import", "--file", stream.name)
                current = exported(profile_id)
                state["profiles"][profile_id] = {"desired": wanted, "observed": fingerprint(current)}
                save()

        def providers():
            result = []
            token = ""
            seen = set()
            while True:
                page = call("provider", "list", "--output", "json", "--page-size", "100", "--page-token", token, json_output=True)
                if not isinstance(page, dict) or not isinstance(page.get("providers"), list):
                    fail("unexpected provider listing")
                result.extend(page["providers"])
                token = page.get("next_page_token") or ""
                if not token:
                    return result
                if token in seen:
                    fail("repeated provider page token")
                seen.add(token)

        existing = {p["name"]: p for p in providers()}
        for provider_name, spec in sorted(desired["providers"].items()):
            current = existing.get(provider_name)
            record = state["providers"].get(provider_name)
            keys = sorted(spec["credentialFiles"])
            config_keys = sorted(spec["config"])
            if current:
                if not record and not spec["adopt"]:
                    fail("refusing to take over an unmanaged provider")
                if (current.get("type") != spec["type"] or sorted(current.get("credential_keys", [])) != keys or sorted(current.get("config_keys", [])) != config_keys):
                    fail("provider type or key conflict")
                if record and (current.get("id") != record["id"] or record["type"] != spec["type"] or record["keys"] != keys or record["config_keys"] != config_keys):
                    fail("owned provider identity or key conflict")
            elif record:
                fail("owned provider disappeared")
            args = []
            for key, path in sorted(spec["credentialFiles"].items()):
                args += ["--credential-file", key + "=" + path]
            for key, value in sorted(spec["config"].items()):
                args += ["--config", key + "=" + value]
            if current:
                # Explicit service invocation refreshes credentials even when metadata is unchanged.
                call("provider", "update", provider_name, *args)
            else:
                call("provider", "create", "--name", provider_name, "--type", spec["type"], *args)
            refreshed = {p["name"]: p for p in providers()}.get(provider_name)
            if not refreshed or not refreshed.get("id") or (current and refreshed.get("id") != current.get("id")) or refreshed.get("type") != spec["type"] or sorted(refreshed.get("credential_keys", [])) != keys or sorted(refreshed.get("config_keys", [])) != config_keys:
                fail("provider result could not be verified; ownership not recorded")
            state["providers"][provider_name] = {"id": refreshed["id"], "type": spec["type"], "keys": keys, "config_keys": config_keys, "config": spec["config"]}
            save()


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, OSError, ValueError, KeyError, TypeError, AttributeError) as exc:
        # Filesystem and JSON exceptions can contain paths or input: do not print them.
        message = str(exc) if isinstance(exc, RuntimeError) else "invalid state or inaccessible input"
        print("openshell providers: " + message, file=sys.stderr)
        sys.exit(1)
