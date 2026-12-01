"""No-network tests of public build configuration using a temporary mock SDK."""
import base64
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


def fixture_key(role):
    payload = base64.urlsafe_b64encode(json.dumps({'role': role}).encode()).decode().rstrip('=')
    return 'fixture.' + payload + '.signature'


class VercelBuildTests(unittest.TestCase):
    def run_build(self, overrides):
        with tempfile.TemporaryDirectory(prefix='alta-build-test-', dir=ROOT / '.vercel') as directory:
            folder = Path(directory)
            sdk = folder / 'sdk/bin'
            sdk.mkdir(parents=True)
            binary = sdk / 'flutter'
            binary.write_text('''#!/usr/bin/env bash
if [[ "$*" == "--version --machine" ]]; then
  echo '{"frameworkVersion":"3.47.7"}'
else
  printf '%s\\n' "$*" >> "$TEST_BUILD_LOG"
fi
''')
            binary.chmod(0o755)
            log = folder / 'calls.log'
            env = {**os.environ, 'FLUTTER_SDK': str(sdk.parent), 'TEST_BUILD_LOG': str(log), 'SUPABASE_URL': '', 'SUPABASE_ANON_KEY': '', **overrides}
            result = subprocess.run(['bash', str(ROOT / 'scripts/vercel_build.sh')], cwd=folder, env=env, text=True, capture_output=True)
            return result, log.read_text() if log.exists() else ''

    def test_missing_config_cannot_publish_a_silent_demo(self):
        result, calls = self.run_build({})
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(calls, '')

    def test_service_role_key_is_rejected_before_compilation(self):
        result, calls = self.run_build({'SUPABASE_URL':'https://example.supabase.co', 'SUPABASE_ANON_KEY':fixture_key('service_role')})
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(calls, '')

    def test_public_config_and_review_provider_flags_are_compiled(self):
        result, calls = self.run_build({'SUPABASE_URL':'https://example.supabase.co', 'SUPABASE_ANON_KEY':fixture_key('anon'), 'INVENTORY_REVIEW_MODE':'true', 'OAUTH_GOOGLE_ENABLED':'false', 'SERVICE_ROLE_KEY':'not-a-client-setting'})
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('--pwa-strategy=none', calls)
        self.assertIn('--dart-define=INVENTORY_REVIEW_MODE=true', calls)
        self.assertIn('--dart-define=OAUTH_GOOGLE_ENABLED=false', calls)
        self.assertNotIn('not-a-client-setting', calls)

    def test_nonfingerprinted_assets_are_not_immutable(self):
        config = json.loads((ROOT / 'vercel.json').read_text())
        self.assertEqual(config['outputDirectory'], 'build/web')
        self.assertEqual(config['framework'], None)
        self.assertFalse(any('immutable' in h['value'] for rule in config['headers'] for h in rule['headers']))


if __name__ == '__main__':
    (ROOT / '.vercel').mkdir(exist_ok=True)
    unittest.main(verbosity=2)
