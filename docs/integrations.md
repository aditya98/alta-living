# Integration map

All secrets live in server-side configuration. Public Supabase publishable keys are not authorization; RLS and server role checks are.

| Integration | Feature boundary | Current state | Required before activation / owner |
|---|---|---|---|
| Supabase Auth | Accounts, sessions, recovery, staff identity | Client code supplied | Development project, SMTP, redirect allowlist, session/device tests · Engineering |
| Google / Apple / Facebook login | Supabase PKCE browser OAuth and native callbacks | Provider buttons/adapters supplied; disabled by default | Provider dashboards/review, Supabase secrets, exact redirects and per-provider/device acceptance · Engineering/security |
| Docker / Traefik | Self-hosted Supabase service containers and shared API proxy | Pinned configuration/bootstrap supplied; static checks passed | Docker Engine/Compose installation, runtime/config/health acceptance, DNS/TLS, backups and image review · Infrastructure |
| n8n | Workflow engine with separate private PostgreSQL and encrypted credentials | Container configuration supplied; no workflow activated | Engine startup, owner account, least-privilege workflow credentials, signed/idempotent webhooks, monitoring and restores · Operations/backend |
| PostgreSQL / PostgREST RPCs | Catalog, inventory, quotes, approval, private workspaces | Migrations supplied | Apply in order; staging ACL/RLS/concurrency tests; backups · Backend |
| Alta staff provisioning | Operations queues and publishing | Server membership table | Trusted administrator provisions/revokes members; no client self-grant · Operations/security |
| Media storage/CDN | Property gallery and approved content | Bundled Alta photos; bucket groundwork | Approved photos, upload permissions, variants, moderation/licensing · Content/backend |
| OSM-derived map tiles | Property/area and local-place map | Interactive map | Production provider SLA/cost/privacy/attribution; caching policy · Engineering |
| Geocoding/routing | Exact location lookup, commute estimates | Not connected | Address consent, rate limiting/cache, chosen provider; manual exact coordinates work · Product/backend |
| BIC public events API | Bengaluru cultural events | Dated snapshot and sync function | Reuse permission/terms review, deploy trusted scheduler, feed monitoring · Content/backend |
| Luma | Community/tech event discovery | Public discovery link | Official API requires Luma Plus/calendar rights; no undocumented scraper · Partnerships |
| Meetup | Interest communities | Public discovery link | Official GraphQL access offered with Meetup Pro; token scopes/partner rights · Partnerships |
| Other ticket/event providers | Comedy/music/experiences | Outbound links | Partner-approved feed and ticketing contract for in-app reservations · Partnerships |
| OpenAI | Read-only local/housing guidance | Disabled-by-default adapter | API project/model/key, usage budgets, consent, evaluation; ChatGPT billing is separate · AI/backend |
| ElevenLabs | Optional answer playback | Disabled-by-default adapter | Authorized voice, commercial licence approval, quota and device playback tests · AI/legal |
| Realtime speech/STT | Spoken input/continuous conversation | Not implemented | Permission UX, audio session handling, retention, provider billing and safety · Mobile/AI |
| Payment gateway | Orders, deposits, recurring rent, refunds | Not connected | Choose India-compatible provider; server orders; signed webhooks; idempotent ledger/reconciliation · Finance/backend |
| Tax/invoicing | GST/tax fees, lawful invoices | Not connected | Legal treatment, entity details, invoice provider/ledger; do not treat a tracker as tax proof · Finance/legal |
| E-signature | Lease/terms execution | Not connected | Approved contract templates, signer identity, consent/audit and legal validity · Legal/backend |
| Identity/KYC | Tenant/owner verification | Not connected | Necessity, India data rules, retention and vetted provider; do not build fake verification · Legal/security |
| Secure documents/OCR | Receipts/leases/IDs | Manual tracker only | Private storage, signed downloads, MIME/size checks, malware scan, OCR confidence and review · Security/backend |
| Email/SMS/push | Enquiry, approval, support, alerts | In-app status inbox only | Delivery provider, templates, opt-ins, APNs/FCM, retries and dead letters · Backend/mobile |
| Live messaging | Resident↔Alta collaboration/support | Enquiry/support records only | Thread membership/RLS, moderation, delivery/read states, realtime/reconnect · Backend/operations |
| External calendar | Google/Apple account sync | iCalendar text export only | Least-privilege OAuth, timezone contract, duplicate/cancel handling · Engineering |
| CRM/helpdesk | Owner and resident support operations | Staff queues / recorded requests | Assigned owner, SLA, routing, escalation, audit and partner connector · Operations |
| PMS/access control | Physical inventory, locks, check-in instructions | Not connected | Trusted PMS source, conflicts, emergency fallback, access-data security · Operations/backend |
| Analytics/experimentation | Conversion and retention | Not instrumented | Approved events, consent, identity rules and an analytics provider · Product/security |
| Error monitoring/APM | Cross-platform failures, API latency | Local test evidence only | Error provider, redaction, alerts, service dashboards · Engineering |
| SEO/public acquisition | Discoverable property landing pages | Flutter app only | SSR/static public pages with structured data and shared public API · Web/growth |
| Store distribution | Native releases | Targets generated | Signing, Android/iOS toolchains, review policies, native privacy declarations · Mobile |

## Asynchronous integration pattern

For payments, email, scanning or PMS events: validate webhook/signature → durable idempotent event record → transactionally update internal state → process side effects through an outbox/queue → bounded retry/backoff → dead-letter/escalation. Do not keep a booking database transaction open while calling an external API.

The outbox/ledger/queue architecture is a **next-phase integration requirement**, not a claim that those integrations are already running.

## Provider configuration boundary

`config/local.json` may contain public Supabase configuration and client enable flags. It must not contain service-role, OpenAI, ElevenLabs, payment or SMTP secrets. `OPENAI_MODEL`, voice licence approval and allowed origins are server-controlled. Never reuse credentials from this coding session as product credentials.

Detailed current event/AI setup: `discovery-integrations.md`.
Profile/social authentication setup: [social-login-profiles.md](social-login-profiles.md).
