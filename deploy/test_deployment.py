"""Static contract checks only: these do not prove Compose/runtime readiness."""
import json
import re
import unittest
import tempfile
from types import SimpleNamespace
from unittest.mock import patch
from pathlib import Path
import yaml
import manage

HERE = Path(__file__).resolve().parent


class ComposeLoader(yaml.SafeLoader):
    pass


def sequence(loader, node):
    return loader.construct_sequence(node)


for tag in ['!reset', '!override']:
    ComposeLoader.add_constructor(tag, sequence)


def read(name):
    return yaml.load((HERE / name).read_text(), Loader=ComposeLoader)


def render_routes(tls):
    text = (HERE / 'traefik/routes.yml').read_text()
    values = {'SUPABASE_HOST':'api.example.com','N8N_HOST':'automation.example.com','N8N_ADMIN_ALLOWED_CIDRS_JSON':json.dumps(['127.0.0.1/32','::1/128'])}
    active, output, position = [], [], 0
    for match in re.finditer(r'\{\{\s*(.*?)\s*\}\}', text):
        if all(active):
            output.append(text[position:match.start()])
        command = match[1].strip()
        if command.startswith('if eq '):
            active.append(tls)
        elif command == 'else':
            active[-1] = not active[-1]
        elif command == 'end':
            active.pop()
        elif all(active):
            output.append(values[re.fullmatch(r'env "([A-Z0-9_]+)"', command)[1]])
        position = match.end()
    output.append(text[position:])
    return yaml.safe_load(''.join(output))


class DeploymentTests(unittest.TestCase):
    def test_service_images_pinned(self):
        for doc in [read('compose.yml'), read('vendor/supabase/docker-compose.yml')]:
            for service in doc['services'].values():
                self.assertIn(':', service['image'])
                self.assertNotIn(':latest', service['image'])

    def test_private_automation_database(self):
        doc = read('compose.yml')
        db = doc['services']['n8n-db']
        self.assertNotIn('ports', db)
        self.assertEqual(db['networks'], ['automation'])
        self.assertTrue(doc['networks']['automation']['internal'])
        self.assertEqual(doc['services']['n8n']['environment']['DB_POSTGRESDB_USER'], 'n8n')
        self.assertIn('NOSUPERUSER', (HERE / 'n8n-db-init.sh').read_text())

    def test_only_proxy_publishes_ports(self):
        for name, service in read('compose.yml')['services'].items():
            if name != 'traefik':
                self.assertNotIn('ports', service)
        overlay = (HERE / 'supabase.override.yml').read_text()
        for name in ['api-gw', 'supavisor']:
            self.assertEqual(read('supabase.override.yml')['services'][name]['ports'], [])
        self.assertEqual(overlay.count('ports: !reset []'), 2)

    def test_proxy_has_no_docker_socket_or_dashboard(self):
        proxy = read('compose.yml')['services']['traefik']
        self.assertFalse(any('docker.sock' in v for v in proxy['volumes']))
        self.assertIn('--api.dashboard=false', proxy['command'])
        self.assertTrue(all('127.0.0.1' in p for p in proxy['ports']))

    def test_health_and_persistence(self):
        doc = read('compose.yml')
        for service in doc['services'].values():
            self.assertIn('healthcheck', service)
            self.assertEqual(service['restart'], 'unless-stopped')
        self.assertTrue({'n8n-db','n8n-data','acme'} <= doc['volumes'].keys())

    def test_local_and_tls_routing(self):
        for tls in [False, True]:
            routers = render_routes(tls)['http']['routers']
            for router in routers.values():
                self.assertEqual(router['entryPoints'], ['websecure'] if tls else ['web'])
                self.assertEqual('tls' in router, tls)
            self.assertIn('PathPrefix(`/auth/v1`)', routers['supabase-api']['rule'])
            self.assertIn('admin-only', routers['n8n-editor']['middlewares'])
            self.assertIn('PathPrefix(`/webhook/`)', routers['n8n-webhooks']['rule'])
            self.assertNotIn('webhook-test', routers['n8n-webhooks']['rule'])

    def test_production_retains_static_proxy_configuration(self):
        command = read('compose.production.yml')['services']['traefik']['command']
        for flag in ['--providers.file.directory=/etc/traefik/dynamic', '--ping=true', '--api.dashboard=false']:
            self.assertIn(flag, command)
        self.assertTrue(any('acme.httpchallenge' in flag for flag in command))

    def test_n8n_sensitive_settings(self):
        env = read('compose.yml')['services']['n8n']['environment']
        self.assertEqual(env['N8N_BLOCK_ENV_ACCESS_IN_NODE'], 'true')
        self.assertEqual(env['N8N_ENFORCE_SETTINGS_FILE_PERMISSIONS'], 'true')
        self.assertNotIn('SUPABASE_SERVICE_ROLE_KEY', env)
        self.assertNotIn('N8N_BASIC_AUTH_ACTIVE', env)

    def test_pinned_upstream_integrity(self):
        lock = json.loads((HERE / 'supabase.lock.json').read_text())
        for name, digest in {**lock['files'], **lock['root_files']}.items():
            self.assertEqual(manage.blob_hash((HERE / 'vendor/supabase' / name).read_bytes()), digest, name)

    def test_upstream_bind_assets_exist(self):
        doc = read('vendor/supabase/docker-compose.yml')
        for service in doc['services'].values():
            for volume in service.get('volumes', []):
                source = volume.split(':')[0]
                if source.startswith('./'):
                    self.assertTrue((HERE / 'vendor/supabase' / source).exists(), source)

    def test_private_secrets_ignored(self):
        ignores = (HERE / '.gitignore').read_text()
        self.assertIn('.env', ignores)
        self.assertIn('backups/', ignores)
        self.assertIn('vendor/', ignores)

    def test_no_default_api_or_automation_activation(self):
        script = (HERE / 'manage.py').read_text()
        self.assertIn("'DISABLE_SIGNUP': 'true'", script)
        self.assertIn("'OPENAI_API_KEY': ''", script)
        self.assertIn("'FUNCTIONS_VERIFY_JWT': 'true'", script)
        self.assertIn('os.O_EXCL', script)

    def test_initialization_generates_private_distinct_secrets_without_overwrite(self):
        args = SimpleNamespace(production=False, api_host=None, n8n_host=None, site_url=None, admin_cidrs=None, acme_email=None)
        with tempfile.TemporaryDirectory(dir=HERE / 'vendor') as folder:
            target = Path(folder) / '.env'
            with patch.object(manage, 'ENV', target), patch('builtins.print'):
                manage.initialize(args)
                values = manage.read_env(target)
                self.assertEqual(target.stat().st_mode & 0o777, 0o600)
                self.assertNotEqual(values['POSTGRES_PASSWORD'], values['N8N_DB_PASSWORD'])
                self.assertNotEqual(values['N8N_DB_ADMIN_PASSWORD'], values['N8N_DB_PASSWORD'])
                self.assertEqual(values['OPENAI_API_KEY'], '')
                before = target.read_bytes()
                with self.assertRaises(RuntimeError):
                    manage.initialize(args)
                self.assertEqual(target.read_bytes(), before)

    def test_bad_initialization_does_not_leave_partial_credentials(self):
        args = SimpleNamespace(production=False, api_host='bad`hostname', n8n_host=None, site_url=None, admin_cidrs=None, acme_email=None)
        with tempfile.TemporaryDirectory(dir=HERE / 'vendor') as folder:
            target = Path(folder) / '.env'
            with patch.object(manage, 'ENV', target):
                with self.assertRaises(RuntimeError):
                    manage.initialize(args)
                self.assertFalse(target.exists())

    def test_missing_docker_is_reported_not_simulated(self):
        with patch.object(manage.shutil, 'which', return_value=None):
            with self.assertRaisesRegex(RuntimeError, 'Docker CLI is missing'):
                manage.require_docker()


if __name__ == '__main__':
    unittest.main(verbosity=2)
