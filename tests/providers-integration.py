from datetime import timedelta
import json
import shlex

machine.start()
machine.wait_for_unit("user@1000.service")

def user(command):
    return "su - operator -c " + shlex.quote("set -eu; export XDG_RUNTIME_DIR=/run/user/1000; " + command)

def cli(command):
    return machine.succeed(user("openshell --gateway personal " + command))

def reconcile():
    machine.succeed(user("systemctl --user start openshell-personal-providers.service"))

def listing():
    return json.loads(cli("provider list --output json"))["providers"]

def profile():
    return json.loads(cli("profile export synthetic --output json"))

def identity():
    return {p['name']: p['id'] for p in listing()}

def desired(providers, profiles):
    data = json.dumps({"providers": providers, "profiles": profiles})
    machine.succeed(user("printf %s " + shlex.quote(data) + " > /tmp/provider-desired.json"))

def helper(success=True, overrides=""):
    command = user(overrides + " python3 /etc/openshell-reconcile-test.py personal 17670 $(command -v openshell) /tmp/provider-desired.json 2>&1")
    return machine.succeed(command) if success else machine.fail(command)

machine.wait_until_succeeds(user("systemctl --user is-active openshell-personal-enrollment"), timeout=timedelta(seconds=120))
# Random bytes are generated only in the guest; CLI receives a runtime filename.
machine.succeed("mkdir -p /run/rotation-initial; head -c 32 /dev/urandom | base64 > /run/rotation-initial/token; chown operator:users /run/rotation-initial/token; chmod 600 /run/rotation-initial/token; ln -sfn /run/rotation-initial/token /run/openshell-test-credential")
cli("profile lint --file /etc/openshell-profile-test.json")
reconcile()
# Compare inside the VM; neither the random value nor its hash is printed.
machine.succeed(user("systemctl --user cat openshell-personal-providers.service > /tmp/provider-unit; journalctl --user -u openshell-personal-providers.service --no-pager > /tmp/provider-journal; python3 -c " + shlex.quote("from pathlib import Path; s=Path('/run/openshell-test-credential').read_bytes().rstrip(b'\\n'); paths=['/tmp/provider-unit','/tmp/provider-journal',str(Path.home()/'.local/state/openshell-instances/personal/providers-owner.json')]; assert all(s not in Path(p).read_bytes() for p in paths)")))
first = identity()
assert list(first) == ['managed'], first
version = profile()['resource_version']
reconcile()
assert identity() == first
assert profile()['resource_version'] == version
# Keep an unmanaged provider present through rotation.
cli("provider create --name unrelated --type synthetic --credential-file api_token=/run/openshell-test-credential")
first = identity()
# Simulate a provisioner publishing an atomic symlink to a new generation,
# then invoking its system-manager hook. API acceptance is not byte fidelity.
updates_before = int(machine.succeed(user("journalctl --user -u openshell-personal-gateway --no-pager | grep -c '/UpdateProvider' || true")))
gateway_before = machine.succeed(user("systemctl --user show openshell-personal-gateway -p InvocationID"))
selection_before = machine.succeed(user("openshell gateway list --output json"))
machine.succeed("mkdir -p /run/rotation-generation; head -c 32 /dev/urandom | base64 > /run/rotation-generation/token; chown operator:users /run/rotation-generation/token; chmod 600 /run/rotation-generation/token; ln -s /run/rotation-generation/token /run/rotation-link; mv -Tf /run/rotation-link /run/openshell-test-credential")
machine.succeed("systemctl restart openshell-personal-providers-refresh.service")
updates_after = int(machine.succeed(user("journalctl --user -u openshell-personal-gateway --no-pager | grep -c '/UpdateProvider' || true")))
assert updates_after > updates_before
# Inspect without printing the credential or its digest.
machine.succeed("systemctl cat openshell-personal-providers-refresh.service > /tmp/refresh-unit; journalctl -u openshell-personal-providers-refresh.service --no-pager > /tmp/refresh-journal")
machine.succeed(user("python3 -c " + shlex.quote("from pathlib import Path; import hashlib; s=Path('/run/openshell-test-credential').read_bytes(); paths=['/tmp/refresh-unit','/tmp/refresh-journal',str(Path.home()/'.local/state/openshell-instances/personal/providers-owner.json')]; assert all(s not in Path(p).read_bytes() and hashlib.sha256(s).hexdigest().encode() not in Path(p).read_bytes() for p in paths)")))
assert identity() == first
assert profile()['resource_version'] == version
assert machine.succeed(user("systemctl --user show openshell-personal-gateway -p InvocationID")) == gateway_before
assert machine.succeed(user("openshell gateway list --output json")) == selection_before
machine.succeed("rm /run/openshell-test-credential")
machine.fail("systemctl restart openshell-personal-providers-refresh.service")
machine.succeed("ln -s /run/rotation-generation/token /run/openshell-test-credential")
machine.succeed("systemctl restart openshell-personal-providers-refresh.service")
assert identity() == first
# Later tests modify this file in place.
machine.succeed("rm /run/openshell-test-credential; install -m 600 -o operator -g users /run/rotation-generation/token /run/openshell-test-credential")

# Exercise actual API collision/adoption and preservation of unrelated providers.
cli("provider create --name foreign --type synthetic --credential-file api_token=/run/openshell-test-credential")
foreign = identity()
spec = {"type": "synthetic", "adopt": False, "config": {}, "credentialFiles": {"api_token": "/run/openshell-test-credential"}}
desired({"foreign": spec}, {})
assert 'unmanaged provider' in helper(False)
assert identity() == foreign
spec['adopt'] = True
desired({"foreign": spec}, {})
helper()
assert identity() == foreign
# Modify the owned profile using the current version (no version supplied in desired).
definition = json.loads(machine.succeed("cat /etc/openshell-profile-test.json"))
definition['display_name'] = 'Synthetic profile updated'
desired({}, {"synthetic": definition})
helper()
updated = profile()
assert updated['resource_version'] == version + 1, updated
helper()
assert profile()['resource_version'] == version + 1
# Removing declarations does not delete upstream state or owner records.
owner = '/home/operator/.local/state/openshell-instances/personal/providers-owner.json'
before = json.loads(machine.succeed('cat ' + owner))
desired({}, {})
helper()
assert json.loads(machine.succeed('cat ' + owner)) == before
assert identity() == foreign
assert profile()['resource_version'] == version + 1

# Reproduce the deployed profile at version 2, owned, with no provider yet.
pi = json.loads(machine.succeed('cat /etc/openshell-pi-profile-test.json'))
pi_initial = dict(pi, display_name='Initial Pi profile')
desired({}, {'pi-openrouter': pi_initial})
helper()
desired({}, {'pi-openrouter': pi})
helper()
assert json.loads(cli('profile export pi-openrouter --output json'))['resource_version'] == 2
assert 'pi-openrouter' not in identity()
pi_spec = {'type': 'pi-openrouter', 'adopt': False, 'config': {}, 'credentialFiles': {'api_key': '/run/openshell-test-credential'}}
machine.succeed('chmod 400 /run/openshell-test-credential')
desired({'pi-openrouter': pi_spec}, {'pi-openrouter': pi})
assert 'CLI command failed' in helper(False)
assert 'pi-openrouter' not in identity()
# Injectable credentials are stored under an env_vars alias, not the logical name.
pi_spec['credentialFiles'] = {'OPENROUTER_API_KEY': '/run/openshell-test-credential'}
desired({'pi-openrouter': pi_spec}, {'pi-openrouter': pi})
helper()
assert 'pi-openrouter' in identity()
assert next(p for p in listing() if p['name'] == 'pi-openrouter')['credential_keys'] == ['OPENROUTER_API_KEY']
foreign = identity()

# A late invalid provider must not update an earlier provider or the profile,
# nor change ownership state. The helper is also usable with non-Nix input.
owner_before = machine.succeed('cat ' + owner)
profile_before = profile()
invalid = dict(spec, config={'region': ''})
changed_profile = dict(definition, display_name='Must not be applied')
desired({'foreign': spec, 'z-invalid': invalid}, {'synthetic': changed_profile})
assert 'config values must not be empty' in helper(False)
assert identity() == foreign
assert profile() == profile_before
assert machine.succeed('cat ' + owner) == owner_before

# Inherited endpoint and insecure settings cannot redirect the helper.
desired({"foreign": spec}, {})
helper(overrides='OPENSHELL_GATEWAY_ENDPOINT=https://127.0.0.1:1 OPENSHELL_GATEWAY_INSECURE=true')
assert identity() == foreign
# Missing, empty and non-UTF8 credentials must fail without disclosing bytes.
machine.succeed("rm /run/openshell-test-credential")
assert 'missing or unreadable' in helper(False)
machine.succeed("install -m 600 -o operator -g users /dev/null /run/openshell-test-credential")
assert 'empty' in helper(False)
machine.succeed("printf '\\377\\376' > /run/openshell-test-credential")
assert 'CLI command failed' in helper(False)
assert identity() == foreign
