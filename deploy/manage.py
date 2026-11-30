"""Bootstrap locked Supabase sources and manage two local Compose projects.

No container start, secret generation or migration is performed without the
corresponding explicit command. Existing private files/data are preserved.
"""
import argparse
import base64
import hashlib
import hmac
import ipaddress
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import subprocess
import time
from urllib.request import urlopen

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
VENDOR = HERE / 'vendor/supabase'
ENV = HERE / '.env'
LOCAL_CIDRS = '127.0.0.1/32,::1/128,172.16.0.0/12,192.168.0.0/16,10.0.0.0/8'


def blob_hash(data):
    return hashlib.sha1(b'blob ' + str(len(data)).encode() + b'\0' + data).hexdigest()


def bootstrap():
    lock = json.loads((HERE / 'supabase.lock.json').read_text())
    sources = [(name, digest, 'docker/' + name) for name, digest in lock['files'].items()]
    sources += [(name, digest, name) for name, digest in lock.get('root_files', {}).items()]
    for name, expected, upstream in sources:
        target = VENDOR / name
        if target.exists():
            if blob_hash(target.read_bytes()) != expected:
                raise RuntimeError(f'Preserving modified vendor file: {target}')
            continue
        url = f"https://raw.githubusercontent.com/{lock['repository']}/{lock['revision']}/{upstream}"
        with urlopen(url, timeout=45) as response:
            data = response.read()
        if blob_hash(data) != expected:
            raise RuntimeError(f'Upstream integrity mismatch: {name}')
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
    for name in ['volumes/snippets', 'volumes/storage', 'volumes/db/data']:
        (VENDOR / name).mkdir(parents=True, exist_ok=True)
    sync_functions()
    (HERE / 'n8n-db-init.sh').chmod(0o755)
    print('Locked upstream Supabase configuration verified; Alta functions synchronized.')


def sync_functions():
    manifest = HERE / 'vendor/functions-manifest.json'
    old = json.loads(manifest.read_text()) if manifest.exists() else {}
    hashes = {}
    for source in sorted((ROOT / 'supabase/functions').rglob('*.ts')):
        name = str(source.relative_to(ROOT / 'supabase/functions'))
        target = VENDOR / 'volumes/functions' / name
        data = source.read_bytes()
        digest = hashlib.sha256(data).hexdigest()
        if target.exists():
            current = hashlib.sha256(target.read_bytes()).hexdigest()
            if current != digest and current != old.get(name):
                raise RuntimeError(f'Preserving modified deployed function: {name}')
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
        hashes[name] = digest
    manifest.parent.mkdir(parents=True, exist_ok=True)
    manifest.write_text(json.dumps(hashes, indent=2) + '\n')


def read_env(path=ENV):
    values = {}
    for line in path.read_text().splitlines():
        if re.match(r'^[A-Z][A-Z0-9_]*=', line):
            key, value = line.split('=', 1)
            values[key] = value.strip().strip('"').strip("'")
    return values


def token(role, secret):
    encode = lambda b: base64.urlsafe_b64encode(b).rstrip(b'=')
    now = int(time.time())
    header = encode(json.dumps({'alg': 'HS256', 'typ': 'JWT'}, separators=(',', ':')).encode())
    payload = encode(json.dumps({'role': role, 'iss': 'supabase', 'iat': now, 'exp': now + 315360000}, separators=(',', ':')).encode())
    data = header + b'.' + payload
    return (data + b'.' + encode(hmac.new(secret.encode(), data, hashlib.sha256).digest())).decode()


def initialize(args):
    if ENV.exists():
        raise RuntimeError('deploy/.env already exists; preserving credentials. Edit it deliberately instead.')
    if not (VENDOR / '.env.example').exists():
        raise RuntimeError('Run bootstrap first.')
    if args.production and (not args.api_host or not args.n8n_host or not args.site_url or not args.admin_cidrs or not args.acme_email):
        raise RuntimeError('Production init needs --api-host, --n8n-host, --site-url, --admin-cidrs and --acme-email.')
    api = args.api_host or 'api.localhost'
    n8n = args.n8n_host or 'n8n.localhost'
    protocol = 'https' if args.production else 'http'
    suffix = '' if args.production else ':8080'
    jwt = secrets.token_hex(32)
    values = read_env(VENDOR / '.env.example')
    values.pop('COMPOSE_FILE', None)
    values.update({
        'POSTGRES_PASSWORD': secrets.token_hex(24), 'JWT_SECRET': jwt,
        'ANON_KEY': token('anon', jwt), 'SERVICE_ROLE_KEY': token('service_role', jwt),
        'DASHBOARD_USERNAME': 'alta-admin', 'DASHBOARD_PASSWORD': secrets.token_hex(24),
        'SECRET_KEY_BASE': secrets.token_hex(64), 'VAULT_ENC_KEY': secrets.token_hex(16),
        'PG_META_CRYPTO_KEY': secrets.token_hex(32), 'REALTIME_DB_ENC_KEY': secrets.token_hex(8),
        'LOGFLARE_PUBLIC_ACCESS_TOKEN': secrets.token_hex(32), 'LOGFLARE_PRIVATE_ACCESS_TOKEN': secrets.token_hex(32),
        'S3_PROTOCOL_ACCESS_KEY_ID': secrets.token_hex(16), 'S3_PROTOCOL_ACCESS_KEY_SECRET': secrets.token_hex(32),
        'MINIO_ROOT_PASSWORD': secrets.token_hex(24), 'POOLER_TENANT_ID': 'alta',
        'OPENAI_API_KEY': '', 'OPENAI_MODEL': '', 'ELEVENLABS_API_KEY': '', 'ELEVENLABS_VOICE_ID': '',
        'ELEVENLABS_COMMERCIAL_USE_APPROVED': 'false',
        'SMTP_HOST': '', 'SMTP_USER': '', 'SMTP_PASS': '', 'SMTP_ADMIN_EMAIL': '',
        'ENABLE_EMAIL_SIGNUP': 'false', 'ENABLE_EMAIL_AUTOCONFIRM': 'false', 'DISABLE_SIGNUP': 'true',
        'ENABLE_PHONE_SIGNUP': 'false', 'ENABLE_PHONE_AUTOCONFIRM': 'false',
        'FUNCTIONS_VERIFY_JWT': 'true',
        'SUPABASE_HOST': api, 'N8N_HOST': n8n, 'PUBLIC_PROTOCOL': protocol,
        'SUPABASE_PUBLIC_URL': f'{protocol}://{api}{suffix}',
        'API_EXTERNAL_URL': f'{protocol}://{api}{suffix}/auth/v1',
        'N8N_PUBLIC_URL': f'{protocol}://{n8n}{suffix}/',
        'SITE_URL': args.site_url or 'http://127.0.0.1:8085',
        'ADDITIONAL_REDIRECT_URLS': f'{args.site_url or "http://127.0.0.1:8085"}/,in.altaliving.alta://login-callback',
        'ALLOWED_ORIGINS': args.site_url or 'http://127.0.0.1:8085,http://localhost:8085',
        'N8N_DB_ADMIN_PASSWORD': secrets.token_hex(24), 'N8N_DB_PASSWORD': secrets.token_hex(24),
        'N8N_ENCRYPTION_KEY': secrets.token_hex(32), 'N8N_ADMIN_ALLOWED_CIDRS': args.admin_cidrs or LOCAL_CIDRS,
        'N8N_SECURE_COOKIE': 'true' if args.production else 'false',
        'TRAEFIK_BIND_ADDRESS': '127.0.0.1', 'TRAEFIK_HTTP_PORT': '8080', 'TRAEFIK_HTTPS_PORT': '8443',
        'ACME_EMAIL': args.acme_email or '',
        **{f'{p}_{k}': 'false' if k == 'ENABLED' else '' for p in ['GOOGLE', 'APPLE', 'FACEBOOK'] for k in ['ENABLED', 'CLIENT_ID', 'SECRET']},
    })
    validate(values, args.production)
    for key, value in values.items():
        if any(c in value for c in ['\n', '\r', "'"]):
            raise RuntimeError(f'Unsupported env quoting in {key}')
    with os.fdopen(os.open(ENV, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), 'w') as file:
        for key, value in values.items():
            file.write(f"{key}='{value}'\n")
    print('Generated deploy/.env with private file permissions. No keys printed; no containers started.')


def validate(values, production=False):
    for key in ['SUPABASE_HOST', 'N8N_HOST']:
        if not re.fullmatch(r'[a-zA-Z0-9.-]+', values.get(key, '')):
            raise RuntimeError(f'Invalid hostname: {key}')
    for key in ['POSTGRES_PASSWORD', 'JWT_SECRET', 'N8N_DB_PASSWORD', 'N8N_DB_ADMIN_PASSWORD', 'N8N_ENCRYPTION_KEY', 'DASHBOARD_PASSWORD']:
        if len(values.get(key, '')) < 32 or 'your-' in values[key] or 'insecure' in values[key]:
            raise RuntimeError(f'Initialize a strong private value for {key}')
    cidrs = values.get('N8N_ADMIN_ALLOWED_CIDRS', '').split(',')
    for item in cidrs:
        network = ipaddress.ip_network(item.strip())
        if network.prefixlen == 0:
            raise RuntimeError('Do not expose the n8n editor to all IP addresses.')
    for provider in ['GOOGLE', 'APPLE', 'FACEBOOK']:
        if values.get(provider + '_ENABLED') == 'true' and not all(values.get(provider + '_' + k) for k in ['CLIENT_ID', 'SECRET']):
            raise RuntimeError(f'{provider} needs real provider credentials before enabling.')
    if production:
        if values.get('N8N_ADMIN_ALLOWED_CIDRS') == LOCAL_CIDRS or not values.get('ACME_EMAIL'):
            raise RuntimeError('Set production administrator CIDRs and ACME_EMAIL explicitly.')
        for key in ['SUPABASE_PUBLIC_URL', 'N8N_PUBLIC_URL', 'SITE_URL']:
            if not values.get(key, '').startswith('https://') or '.localhost' in values[key]:
                raise RuntimeError(f'Use the real production HTTPS URL for {key}')


def compose(project, production=False):
    if project == 'infra':
        files = [HERE / 'compose.yml']
        if production:
            files.append(HERE / 'compose.production.yml')
        directory = HERE
    else:
        files = [VENDOR / 'docker-compose.yml', HERE / 'supabase.override.yml']
        directory = VENDOR
    return ['docker', 'compose', '--env-file', str(ENV), '--project-directory', str(directory), '-p', 'alta-' + project, *[part for path in files for part in ['-f', str(path)]]]


def require_docker():
    if not shutil.which('docker'):
        raise RuntimeError('Docker CLI is missing. Install/start Docker Desktop or Docker Engine with Compose >= 2.24.4.')
    version = subprocess.check_output(['docker', 'compose', 'version', '--short'], text=True).strip().lstrip('v')
    numbers = tuple(int(v) for v in version.split('.')[:3])
    if numbers < (2, 24, 4):
        raise RuntimeError('Compose >= 2.24.4 is required for secure port-reset overrides.')


def migrate(production, demo_seed=False):
    if production and demo_seed:
        raise RuntimeError('Demo seed is not allowed by the production command.')
    command = compose('supabase', production) + ['exec', '-T', 'db', 'psql', '-U', 'postgres', '-d', 'postgres', '-v', 'ON_ERROR_STOP=1']
    def sql(text, capture=False):
        return subprocess.run(command + (['-At'] if capture else []), input=text, text=True, check=True, capture_output=capture).stdout
    sql('create schema if not exists alta_deploy; revoke all on schema alta_deploy from public; create table if not exists alta_deploy.migrations(name text primary key,sha256 text not null,applied_at timestamptz not null default now());')
    for path in sorted((ROOT / 'supabase/migrations').glob('*.sql')):
        data = path.read_text()
        digest = hashlib.sha256(data.encode()).hexdigest()
        old = sql(f"select sha256 from alta_deploy.migrations where name='{path.name}';", True).strip()
        if old and old != digest:
            raise RuntimeError(f'Migration changed after application: {path.name}')
        if not old:
            sql(f"begin;\n{data}\ninsert into alta_deploy.migrations(name,sha256) values('{path.name}','{digest}');\ncommit;")
    if demo_seed:
        sql((ROOT / 'supabase/seed.sql').read_text())
        sql((ROOT / 'supabase/events_seed.sql').read_text())
    print('Migration ledger checked. Inventory is not seeded unless --demo-seed was explicitly used.')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['bootstrap', 'init', 'check', 'up', 'status', 'down', 'migrate'])
    parser.add_argument('--production', action='store_true')
    parser.add_argument('--demo-seed', action='store_true')
    for option in ['api-host', 'n8n-host', 'site-url', 'admin-cidrs', 'acme-email']:
        parser.add_argument('--' + option)
    args = parser.parse_args()
    if args.action == 'bootstrap':
        bootstrap()
    elif args.action == 'init':
        initialize(args)
    else:
        require_docker()
        values = read_env()
        validate(values, args.production)
        # JSON safely quotes IPv6 entries for the Traefik YAML template.
        os.environ['N8N_ADMIN_ALLOWED_CIDRS_JSON'] = json.dumps([v.strip() for v in values['N8N_ADMIN_ALLOWED_CIDRS'].split(',')])
        for project in ['infra', 'supabase']:
            subprocess.run(compose(project, args.production) + ['config', '--quiet'], check=True)
        if args.action == 'up':
            for project in ['infra', 'supabase']:
                subprocess.run(compose(project, args.production) + ['up', '-d', '--wait', '--wait-timeout', '300'], check=True)
        elif args.action == 'migrate':
            migrate(args.production, args.demo_seed)
        elif args.action in ['down', 'status']:
            for project in ['supabase', 'infra']:
                subprocess.run(compose(project, args.production) + (['down'] if args.action == 'down' else ['ps']), check=True)


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, RuntimeError, subprocess.CalledProcessError) as error:
        raise SystemExit(str(error))
