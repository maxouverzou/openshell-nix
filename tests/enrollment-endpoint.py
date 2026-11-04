#!/usr/bin/env python3
"""Exercise enrollment's CLI endpoint isolation with synthetic certificates."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


class EnrollmentEndpointTest(unittest.TestCase):
    def test_hostile_cli_environment_does_not_override_local_tls(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            tls = root / "tls"
            (tls / "client").mkdir(parents=True)
            for file in (tls / "ca.crt", tls / "client/tls.crt", tls / "client/tls.key"):
                file.write_text("synthetic certificate\n")
            cli = root / "fake-cli"
            cli.write_text('''#!/usr/bin/env python3
import json, os, sys
assert "OPENSHELL_GATEWAY_ENDPOINT" not in os.environ
assert "OPENSHELL_GATEWAY_INSECURE" not in os.environ
assert sys.argv[1:] == ["--gateway", "alpha", "--gateway-endpoint", "https://127.0.0.1:17670", "status", "--output", "json"]
print(json.dumps({"status": "connected", "authentication": {"status": "authenticated"}, "server": "https://127.0.0.1:17670"}))
''')
            cli.chmod(0o700)
            env = os.environ.copy()
            env.update(HOME=tmp, XDG_CONFIG_HOME=str(root / "config"),
                       OPENSHELL_GATEWAY_ENDPOINT="http://attacker.invalid",
                       OPENSHELL_GATEWAY_INSECURE="true")
            helper = Path(__file__).resolve().parents[1] / "modules/enroll-gateway.py"
            subprocess.run([sys.executable, str(helper), "alpha", "17670", str(tls), str(cli)],
                           env=env, check=True, timeout=10)
            manifest = root / "config/openshell/gateways/alpha/mtls/.openshell-nix-owner.json"
            self.assertEqual(json.loads(manifest.read_text())["name"], "alpha")


if __name__ == "__main__":
    unittest.main()
