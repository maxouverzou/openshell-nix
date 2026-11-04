#!/usr/bin/env python3
"""Focused reconciliation tests with a synthetic CLI and disposable files."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

RECONCILER = Path(os.environ.get("OPENSHELL_RECONCILER", Path(__file__).resolve().parents[1] / "modules/reconcile-providers.py"))
FAKE = r'''#!/usr/bin/env python3
import json, os, sys
from pathlib import Path
root = Path(os.environ['HOME'])
state_path = root / 'fake.json'
s = json.loads(state_path.read_text()) if state_path.exists() else {'providers': {}, 'profiles': {}, 'calls': []}
a = sys.argv[1:]
assert a[:6] == ['--gateway', 'test', '--gateway-endpoint', 'https://127.0.0.1:17670', '--workspace', 'default']
assert 'OPENSHELL_GATEWAY_INSECURE' not in os.environ and 'OPENSHELL_GATEWAY_ENDPOINT' not in os.environ
a = a[6:]
s['calls'].append(a[:2])
def save(): state_path.write_text(json.dumps(s))
def value(flag): return a[a.index(flag)+1]
if a[0] == 'status':
 print(json.dumps({'status':'connected','server':'https://127.0.0.1:17670','authentication':{'status':'authenticated'}}))
elif a[:2] == ['provider','list']:
 print(json.dumps({'providers':list(s['providers'].values()),'next_page_token':''}))
elif a[:2] == ['profile','list']:
 print(json.dumps(list(s['profiles'].values())))
elif a[:2] == ['profile','export']:
 print(json.dumps(s['profiles'][a[2]]))
elif a[:2] in (['profile','import'], ['profile','update']):
 p = json.loads(Path(value('--file')).read_text()); ident = p['id']
 if a[1] == 'update':
  assert p['resource_version'] == s['profiles'][ident]['resource_version']
 p['resource_version'] = s['profiles'].get(ident, {}).get('resource_version', 0) + 1
 s['profiles'][ident] = p
elif a[:2] in (['provider','create'], ['provider','update']):
 name = value('--name') if a[1] == 'create' else a[2]
 files = [a[i+1].split('=',1) for i,x in enumerate(a) if x == '--credential-file']
 for _, path in files:
  if not Path(path).is_file() or not Path(path).read_bytes():
   print('synthetic secret must not be logged', file=sys.stderr); sys.exit(1)
 configs = [a[i+1].split('=',1) for i,x in enumerate(a) if x == '--config']
 old = s['providers'].get(name, {})
 config_keys = set(old.get('config_keys', [])) if a[1] == 'update' else set()
 for key, val in configs:
  if val == '' and a[1] == 'update': config_keys.discard(key)
  else: config_keys.add(key)
 s['providers'][name] = {'name':name,'id':old.get('id','id-'+name),'type':value('--type') if a[1] == 'create' else old['type'],'credential_keys':[k for k,_ in files],'config_keys':sorted(config_keys)}
else: raise Exception(a)
save()
'''


class ReconcileTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.cli = self.root / "cli"
        self.cli.write_text(FAKE.replace('#!/usr/bin/env python3', '#!' + sys.executable))
        self.cli.chmod(0o755)
        self.secret = self.root / "secret"
        self.secret.write_text("synthetic-secret\n")
        self.config = self.root / "desired.json"
        self.desired = {"providers": {"p": {"type": "openai", "adopt": False, "config": {"region": "test"}, "credentialFiles": {"KEY": str(self.secret)}}}, "profiles": {}}
        self.env = dict(os.environ, HOME=str(self.root), OPENSHELL_GATEWAY_ENDPOINT="https://evil", OPENSHELL_GATEWAY_INSECURE="true", XDG_RUNTIME_DIR=str(self.root))
        self.env.pop("XDG_CONFIG_HOME", None)

    def state(self):
        return json.loads((self.root / "fake.json").read_text())

    def run_reconcile(self, success=True):
        self.config.write_text(json.dumps(self.desired))
        r = subprocess.run(["python3", str(RECONCILER), "test", "17670", str(self.cli), str(self.config)], env=self.env, capture_output=True, text=True)
        self.assertEqual(r.returncode == 0, success, r.stderr)
        self.assertNotIn("synthetic-secret", r.stdout + r.stderr)
        return r

    def test_create_refresh_and_retention(self):
        self.run_reconcile()
        self.run_reconcile()
        calls = self.state()['calls']
        self.assertEqual(calls.count(['provider', 'create']), 1)
        self.assertEqual(calls.count(['provider', 'update']), 1)
        owner = self.root / '.local/state/openshell-instances/test/providers-owner.json'
        self.assertNotIn('synthetic-secret', owner.read_text())
        self.desired['providers'] = {}
        self.run_reconcile()
        self.assertIn('p', self.state()['providers'])

    def test_empty_config_preflight_preserves_create_update_and_ownership(self):
        owner = self.root / '.local/state/openshell-instances/test/providers-owner.json'
        # A late invalid provider must block profile import and earlier creation.
        self.desired['providers']['z'] = dict(self.desired['providers']['p'], config={'region': ''})
        self.desired['profiles'] = {'custom': {'id': 'custom'}}
        self.assertIn('config values must not be empty', self.run_reconcile(False).stderr)
        self.assertEqual(self.state()['providers'], {})
        self.assertEqual(self.state()['profiles'], {})
        self.assertFalse(owner.exists())
        del self.desired['providers']['z']
        self.run_reconcile()
        before = self.state()
        owner_before = owner.read_bytes()
        self.desired['providers']['p']['config']['region'] = ''
        self.desired['profiles']['custom']['display_name'] = 'changed'
        self.assertIn('config values must not be empty', self.run_reconcile(False).stderr)
        after = self.state()
        self.assertEqual(after['providers'], before['providers'])
        self.assertEqual(after['profiles'], before['profiles'])
        self.assertEqual(after['calls'][len(before['calls']):], [['status', '--output']])
        self.assertEqual(owner.read_bytes(), owner_before)
        self.desired['providers']['p']['config']['region'] = ' '
        self.run_reconcile()
        self.assertEqual(self.state()['providers']['p']['config_keys'], ['region'])

    def test_fake_cli_empty_update_deletes_config_key(self):
        self.run_reconcile()
        subprocess.run([str(self.cli), '--gateway', 'test', '--gateway-endpoint',
                        'https://127.0.0.1:17670', '--workspace', 'default',
                        'provider', 'update', 'p', '--credential-file',
                        'KEY=' + str(self.secret), '--config', 'region='],
                       env={k: v for k, v in self.env.items() if k not in ('OPENSHELL_GATEWAY_ENDPOINT', 'OPENSHELL_GATEWAY_INSECURE')},
                       check=True, capture_output=True)
        self.assertEqual(self.state()['providers']['p']['config_keys'], [])

    def test_adoption_and_conflict(self):
        existing = {'p': {'id':'foreign','name':'p','type':'openai','credential_keys':['KEY'],'config_keys':['region']}}
        (self.root / 'fake.json').write_text(json.dumps({'providers':existing,'profiles':{},'calls':[]}))
        self.assertIn('unmanaged', self.run_reconcile(False).stderr)
        self.desired['providers']['p']['adopt'] = True
        self.run_reconcile()
        s = self.state(); s['providers']['p']['id'] = 'replaced'
        (self.root / 'fake.json').write_text(json.dumps(s))
        self.assertIn('identity', self.run_reconcile(False).stderr)

    def test_missing_or_empty_file_fails_without_output(self):
        self.secret.unlink()
        self.assertIn('missing or unreadable', self.run_reconcile(False).stderr)
        self.secret.touch()
        self.assertIn('empty', self.run_reconcile(False).stderr)
        self.secret.unlink()
        self.secret.mkdir()
        self.assertIn('not a regular file', self.run_reconcile(False).stderr)
        self.assertEqual(self.state()['providers'], {})

    def test_key_conflict_and_profile_takeover_refused(self):
        self.run_reconcile()
        self.desired['providers']['p']['credentialFiles'] = {'OTHER': str(self.secret)}
        self.assertIn('key conflict', self.run_reconcile(False).stderr)
        self.desired['providers'] = {}
        s = self.state()
        s['profiles']['custom'] = {'id': 'custom', 'display_name': 'unmanaged', 'resource_version': 1}
        (self.root / 'fake.json').write_text(json.dumps(s))
        self.desired['profiles'] = {'custom': {'id': 'custom', 'display_name': 'desired'}}
        self.assertIn('unmanaged profile', self.run_reconcile(False).stderr)

    def test_profile_version_and_drift(self):
        self.desired['profiles'] = {'custom': {'id':'custom','display_name':'One'}}
        self.run_reconcile()
        self.run_reconcile()
        self.assertEqual(self.state()['profiles']['custom']['resource_version'], 1)
        self.desired['profiles']['custom']['display_name'] = 'Two'
        self.run_reconcile()
        s = self.state()
        self.assertEqual(s['profiles']['custom']['resource_version'], 2)
        s['profiles']['custom']['display_name'] = 'external'
        (self.root / 'fake.json').write_text(json.dumps(s))
        self.assertIn('externally', self.run_reconcile(False).stderr)


if __name__ == '__main__':
    unittest.main()
