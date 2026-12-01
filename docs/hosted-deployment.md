# Hosted review deployment — 1 December 2026

The user authorized Flutter web on Vercel with the existing Supabase project and **draft sample inventory**. No APK hosting, plan upgrades, Docker/n8n runtime deployment or real inventory confirmation is included.

## Supabase: completed

- Project: `gjufjuvjyltvrkxqqepz` (`alta-living`), existing free-plan project in Seoul.
- Read-only preflight confirmed no public tables/functions or migration registry. Existing auth/system schemas were not reset.
- Seven migrations applied in one checked transaction, with migration history protected by RLS and explicit privilege revocation.
- Eight Alta-source sample homes and gallery/event fixtures imported with authorization; **zero finalized homes**. Draft terms cannot confirm reservations.
- Anonymous live checks: discovery returns eight draft homes; private units are denied; the workspace catalogue requires sign-in.
- Hosted authenticated-account/device/provider acceptance remains outstanding. Social providers and AI/voice are not activated by this deployment.

## Vercel: deployed

- Live review app: **https://alta-living.vercel.app**.
- Project: `alta-living`, team `adi831997-2008s-projects`, existing Hobby plan. No plan upgrade or domain purchase was performed.
- Git repository connection verified: `aditya98/alta-living`; source branch `main`.
- Hosting changes committed on `chore/vercel-hosting`, then fast-forwarded to `main` with user approval. The feature branch is preserved.
- Cloud Flutter build succeeded. Browser review confirms the review-inventory banner, eight server-backed results and no console errors. Root/deep routes, JavaScript and representative image requests return HTTP 200; nonfingerprinted files are not cached as immutable.
- Supabase Auth Site URL: `https://alta-living.vercel.app`; exact root and password-recovery redirect URLs added. Real email delivery/account/provider acceptance is still a release gate, not proven by these URL settings.

### Reproduction settings

Import `aditya98/alta-living`, branch `main`, repository root `.` and framework **Other**. Do not select the Python `deploy/` directory: that directory contains container tooling, not the Flutter web app.

The repository's `vercel.json` uses `scripts/vercel_build.sh`, output `build/web`, SPA rewrites and revalidating cache headers. The SDK download is version/checksum pinned. The build rejects missing Supabase configuration and service-role/secret keys instead of publishing an unintentional demo.

Required production/preview environment variables:

| Variable | Value / boundary |
|---|---|
| `SUPABASE_URL` | `https://gjufjuvjyltvrkxqqepz.supabase.co` |
| `SUPABASE_ANON_KEY` | Public publishable/anon key only, supplied through Vercel settings—not Git |
| `INVENTORY_REVIEW_MODE` | `true`, prominently labels example units and draft terms |
| `AUTH_REDIRECT_URL` | `https://alta-living.vercel.app/#/reset-password` for the production build; environment changes apply on the next build |
| `OAUTH_GOOGLE_ENABLED`, `OAUTH_APPLE_ENABLED`, `OAUTH_FACEBOOK_ENABLED` | Leave unset/false until provider dashboards and exact callbacks are configured |
| `ENABLE_AI`, `ENABLE_VOICE` | Leave unset/false until separately approved/configured |

Do not broadly wildcard production redirects. Password-recovery/email delivery, public sharing and real provider login need their own acceptance checks. CLI credentials and service-role keys were not copied from the dashboards into source code; the Vercel client receives only the public project key.

## Separate components and limits

- Vercel hosts static Flutter web; Supabase hosts the managed database/auth/API. Docker Compose and n8n/Traefik are separate deployment alternatives/components and cannot run as persistent containers on Vercel.
- The APK is the earlier development-signed, demo-configured Android build. Deploying the web app does not reconfigure or redistribute that APK.
- This is review inventory, not approved commercial operations. Final policies, property facts, staff provisioning, SMTP/email rate limits, actual provider credentials, monitoring and backups remain release gates. Review Vercel plan eligibility before commercial use; no plan change is performed automatically.

Tests: `python3 scripts/test_vercel_build.py` checks configuration gates without network/provider calls. `scripts/prepare_supabase_deployment.py` prepares an empty-project transaction only; it must not be used to overwrite an existing schema or reapplied blindly after successful initialization.
