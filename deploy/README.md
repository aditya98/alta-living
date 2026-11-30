# Container deployment

Prepared configuration, **not a running or production-certified deployment**. Docker CLI/Engine is not installed in the current coding environment. Install/start Docker Desktop (macOS) or Docker Engine and Compose **2.24.4+** on the deployment host before using the commands below.

## Containers and boundaries

- One shared **Traefik v3.8.0** proxy. File-provider routes avoid mounting the Docker socket; the dashboard is disabled. Supabase HTTP API and n8n have independent routes, not one proxy per database.
- **Supabase's official self-hosted stack**, pinned to commit `ce6c5e71faf021016a4da1fe9cbb51a65750c972`: PostgreSQL 17, Auth, PostgREST, Realtime, Storage, imgproxy, postgres-meta, Studio, Edge Runtime, Supavisor and the upstream Envoy API gateway. This retains the actual services the Flutter backend requires instead of pretending plain PostgreSQL replaces Supabase Auth/RPCs.
- **n8n 2.49.9** with its own **PostgreSQL 17.12** container, separate password, non-superuser application role, persistent data and encryption key. It does not share Alta's application database credentials.
- Supabase runs as `alta-supabase`; automation/proxy run as `alta-infra`. The shared `alta-edge` Docker network connects only the proxy, Supabase gateway and n8n. Automation's database is on a separate internal network. Supabase databases, pooler and admin services have no host-published ports.

The upstream Compose models and required bind-mounted configs are fetched with exact Git blob hash verification by `manage.py bootstrap`. Source licence is retained. Files under `vendor/` are generated third-party sources/data, excluded from Git; edits are preserved rather than silently overwritten. Container tags are pinned, but a production release must additionally audit/sign/pin image digests and plan security upgrades.

## First-time local setup

From the `alta_living` directory:

```sh
python3 deploy/manage.py bootstrap
python3 deploy/manage.py init
python3 deploy/manage.py check
python3 deploy/manage.py up
python3 deploy/manage.py migrate
```

`init` generates strong independent private values and legacy HS256 Supabase anon/service JWTs in **`deploy/.env`, mode 0600**. It refuses to overwrite an existing file, never prints keys and starts no containers. Opaque/asymmetric auth keys can be adopted later using the pinned Supabase tooling; do not mix unrelated keys/JWT secrets.

Local routes (port 8080 binds **127.0.0.1 only**):

- `http://api.localhost:8080/rest/v1/` and `/auth/v1/`, `/storage/v1/`, `/realtime/v1/`, `/functions/v1/`.
- `http://n8n.localhost:8080/`: set up the owner account before enabling workflows. Editor access has a local/private-network IP allowlist as well as n8n's own authentication.
- Supabase Studio is not publicly routed. Administrative database/Studio access should use SSH/VPN or deliberately restricted local tooling, not open database ports.

`.localhost` resolves to loopback on modern systems; if necessary add `api.localhost` and `n8n.localhost` to local host resolution. Native/physical-device testing needs real reachable DNS and HTTPS; a device's localhost is not the deployment machine.

`migrate` runs each Alta migration once with a SHA-256 ledger and transaction. It refuses a changed already-applied migration. No sample homes, bookings or events are created by default. For an explicit local demo only:

```sh
python3 deploy/manage.py migrate --demo-seed
```

Use the generated public `ANON_KEY` and Supabase API URL in Flutter public config. Never put `SERVICE_ROLE_KEY`, provider secrets or database/n8n passwords into a Flutter build. Existing demo/profile/login flags remain unchanged until you configure the client deliberately.

## Authentication and providers

Sign-up, SMTP-dependent email registration, phone login and Google/Apple/Facebook providers start **disabled**, with no pretend email delivery. Configure `SMTP_*`, enable the required email/sign-up settings, and supply each enabled provider's `{GOOGLE,APPLE,FACEBOOK}_{CLIENT_ID,SECRET}` in private `deploy/.env`. The override connects these values to GoTrue. Provider callback: `SUPABASE_PUBLIC_URL/auth/v1/callback`.

Keep `SITE_URL`, `ADDITIONAL_REDIRECT_URLS` and `ALLOWED_ORIGINS` exact for deployed Flutter origins and `in.altaliving.alta://login-callback`. See [social-login-profiles.md](../docs/social-login-profiles.md). Do not copy the coding session's credentials into product infrastructure. AI/voice remain blank/disabled until configured with valid licences and budgets.

## Production opt-in

Prepare DNS/firewall, real HTTPS app URLs and trusted administrator/VPN ranges. Use a **new deployment directory/host** for production; do not rotate an existing environment's database or n8n encryption key by rerunning `init`.

```sh
python3 deploy/manage.py init --production \
  --api-host api.YOUR_DOMAIN \
  --n8n-host automation.YOUR_DOMAIN \
  --site-url https://app.YOUR_DOMAIN \
  --admin-cidrs YOUR_ADMIN_IP/32 \
  --acme-email YOUR_EMAIL
python3 deploy/manage.py check --production
python3 deploy/manage.py up --production
python3 deploy/manage.py migrate --production
```

Bootstrap is still required first. The production override publishes 80/443, redirects HTTP to HTTPS, uses ACME with persistent certificate storage and enables secure n8n cookies. Production validation rejects localhost URLs, the broad local editor allowlist and `/0` allowlists. Open only 80/443 publicly; SSH should be VPN/IP restricted. Initial n8n owner setup must occur from an allowed administrator address.

Production **`/webhook/`** routes are separately available without the editor IP allowlist; `/webhook-test/` remains editor-restricted. Every real webhook/workflow must validate its own authentication/signatures, payload limits, idempotency and rate budget. No workflow is imported or activated by this setup, and n8n receives **no** Alta service-role secret automatically. Prefer least-privilege RPC/HTTP credentials; automation must never bypass Alta staff approval or create fake confirmations.

## Operations and validation

```sh
python3 deploy/manage.py status
python3 deploy/manage.py down
```

Use `--production` consistently for production operations. `down` preserves volumes and never invokes `down -v` or deletes bind-mounted data. Back up Supabase PostgreSQL, Storage, n8n PostgreSQL, n8n data, `.env`/encryption keys and ACME state to protected storage; restore-test them together. Losing/changing `N8N_ENCRYPTION_KEY` can make stored credentials unreadable. Do not perform unattended schema/image upgrades or point these migration commands at a hosted production project.

Static checks (no containers started):

```sh
python3 -m venv YOUR_TEST_VENV
YOUR_TEST_VENV/bin/pip install -r deploy/requirements.txt
YOUR_TEST_VENV/bin/python deploy/test_deployment.py
```

These inspect source hashes, pinned tags, mounted assets, network/port isolation, n8n settings and both proxy route modes. **They are not `docker compose config`, health checks or end-to-end acceptance.** Once Docker is available, run `check` (`config --quiet` avoids printing resolved secrets), `up --wait`, API/auth/RLS/device tests, editor login/webhook tests, restart persistence and backup/restore tests. TLS issuance, SMTP/OAuth, task-runner isolation, performance and disaster recovery remain release gates.
