#!/usr/bin/env python3
"""Safely provision one system-managed OpenShell CLI registration."""

import fcntl
import hashlib
import json
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import time

name, port, tls, cli = sys.argv[1], int(sys.argv[2]), Path(sys.argv[3]), sys.argv[4]
home = Path.home()
config = Path(os.environ.get("XDG_CONFIG_HOME", home / ".config"))
root = config / "openshell" / "gateways" / name
bundle = root / "mtls"
manifest_name = ".openshell-nix-owner.json"


def refuse(message):
    raise SystemExit("openshell enrollment: " + message)


def exists(path):
    return os.path.lexists(path)


def digest(path):
    flags = os.O_RDONLY | getattr(os, "O_NOFOLLOW", 0)
    fd = os.open(path, flags)
    try:
        h = hashlib.sha256()
        while chunk := os.read(fd, 65536):
            h.update(chunk)
        return h.hexdigest()
    finally:
        os.close(fd)


def check_components(paths):
    for path in paths:
        if exists(path) and path.is_symlink():
            refuse(f"refusing symlink path {path}")


# Reject symlink ancestors before mkdir/open can follow them. Never change modes
# on pre-existing shared or unmanaged directories.
lock = root.parent / (name + ".enrollment.lock")
check_components([config, config / "openshell", root.parent, lock])
for directory in (config / "openshell", root.parent):
    if not exists(directory):
        directory.mkdir(mode=0o700, parents=True)
fd = os.open(lock, os.O_CREAT | os.O_RDWR | getattr(os, "O_NOFOLLOW", 0), 0o600)
try:
    if not os.path.isfile(lock) or os.fstat(fd).st_uid != os.getuid():
        refuse("unsafe enrollment lock")
    deadline = time.monotonic() + 120
    while True:
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            break
        except BlockingIOError:
            if time.monotonic() >= deadline:
                refuse("timed out waiting for another enrollment attempt")
            time.sleep(0.2)
    if not exists(root):
        root.mkdir(mode=0o700)
    check_components([root, bundle, bundle / manifest_name])
    user_meta = root / "metadata.json"
    if exists(user_meta):
        refuse(
            f"user registration already exists at {user_meta}; refusing to shadow it"
        )

    sources = {
        "ca.crt": tls / "ca.crt",
        "tls.crt": tls / "client/tls.crt",
        "tls.key": tls / "client/tls.key",
    }
    for source in sources.values():
        check_components([tls, tls / "client", source])
        if source.is_symlink() or not source.is_file():
            refuse(f"missing or unsafe source credential {source}")
    expected = {key: digest(source) for key, source in sources.items()}
    owner = bundle / manifest_name
    old_files = None
    if exists(bundle):
        if bundle.is_symlink() or not bundle.is_dir():
            refuse("unmanaged or unsafe credential bundle")
        if not owner.is_file() or owner.is_symlink():
            refuse("unmanaged credential bundle; preserving existing files")
        if stat.S_IMODE(bundle.stat().st_mode) != 0o700:
            refuse("managed credential bundle permissions changed; preserving files")
        try:
            doc = json.loads(owner.read_text())
            if (
                doc.get("version") != 1
                or doc.get("name") != name
                or set(doc["files"]) != set(sources)
            ):
                raise ValueError()
            old_files = doc["files"]
        except (ValueError, KeyError, OSError, json.JSONDecodeError):
            refuse("malformed ownership metadata; preserving existing files")
        if set(os.listdir(bundle)) != set(sources) | {manifest_name}:
            refuse("unexpected contents in managed credential bundle; preserving files")
        for filename, expected_hash in old_files.items():
            path = bundle / filename
            if (
                path.is_symlink()
                or not path.is_file()
                or stat.S_IMODE(path.stat().st_mode) != 0o600
                or path.stat().st_uid != os.getuid()
                or digest(path) != expected_hash
            ):
                refuse(f"managed credential {path} was modified; preserving files")
        if (
            stat.S_IMODE(owner.stat().st_mode) != 0o600
            or owner.stat().st_uid != os.getuid()
        ):
            refuse("ownership metadata permissions changed; preserving files")

    stage = root / ".mtls-stage"
    backup = root / ".mtls-previous"
    if exists(stage) or exists(backup):
        refuse("interrupted credential transaction found; refusing ambiguous recovery")
    if old_files != expected:
        stage.mkdir(mode=0o700)
        try:
            for key, source in sources.items():
                target = stage / key
                with source.open("rb") as src, target.open("xb") as dst:
                    shutil.copyfileobj(src, dst)
                os.chmod(target, 0o600)
            owner_tmp = stage / (manifest_name + ".tmp")
            with owner_tmp.open("x", encoding="utf-8") as stream:
                json.dump(
                    {"version": 1, "name": name, "files": expected},
                    stream,
                    sort_keys=True,
                )
                stream.write("\n")
            os.chmod(owner_tmp, 0o600)
            os.replace(owner_tmp, stage / manifest_name)
            if exists(bundle):
                os.rename(bundle, backup)
            os.rename(stage, bundle)
            if exists(backup):
                shutil.rmtree(backup)
        except BaseException:
            if exists(stage):
                shutil.rmtree(stage)
            raise

    metadata = {
        "name": name,
        "gateway_endpoint": f"https://127.0.0.1:{port}",
        "is_remote": False,
        "gateway_port": port,
        "auth_mode": "mtls",
    }
    last_error = "no status response"
    for attempt in range(30):
        if time.monotonic() >= deadline:
            refuse("enrollment readiness deadline exceeded")
        try:
            # CLI endpoint and insecure environment variables otherwise override
            # the named registration, including when --gateway is supplied.
            cli_env = os.environ.copy()
            cli_env.pop("OPENSHELL_GATEWAY_ENDPOINT", None)
            cli_env.pop("OPENSHELL_GATEWAY_INSECURE", None)
            result = subprocess.run(
                [cli, "--gateway", name, "--gateway-endpoint", metadata["gateway_endpoint"], "status", "--output", "json"],
                env=cli_env,
                capture_output=True,
                text=True,
                timeout=min(15, max(1, deadline - time.monotonic())),
            )
            status = json.loads(result.stdout)
            if (
                result.returncode == 0
                and status.get("status") == "connected"
                and status.get("authentication", {}).get("status") == "authenticated"
                and status.get("server") == metadata["gateway_endpoint"]
            ):
                break
            last_error = (
                "gateway status is not connected/authenticated at configured endpoint"
            )
        except subprocess.TimeoutExpired:
            last_error = "gateway status command timed out"
        except (json.JSONDecodeError, AttributeError):
            last_error = "gateway returned invalid status JSON"
        if attempt < 29:
            time.sleep(min(2, max(0, deadline - time.monotonic())))
    else:
        refuse(last_error)
finally:
    os.close(fd)
