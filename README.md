# Alta Living

An adaptive Flutter flexible-housing app for **Android, iOS and web**, with a Supabase backend. Adapted from the reviewed 375 Mindtrip and 1,148 Airbnb captures: housing discovery, planning, collections, guides, account flows and Alta-managed operations. This is an implementation/staging baseline, not a pixel-identical clone or production deployment.

**Product/engineering documents:** start at [`docs/README.md`](docs/README.md) for the PRD, present-features inventory, integrations, risk register, decisions, HLD and complete reference audit.

**Visual direction:** Airbnb-style photo-led discovery/search and Mindtrip-style sidebar/map workspaces, with Alta's existing forest/yellow/off-white palette. See [`docs/design-direction.md`](docs/design-direction.md).

## Run now (local demo)

From this directory:

```sh
~/Desktop/test1/sdk/flutter/bin/flutter pub get
~/Desktop/test1/sdk/flutter/bin/flutter run -d chrome
```

For native devices, use `flutter devices`, then `flutter run -d DEVICE_ID` using the same SDK path. No Supabase settings means **explicit demo mode**, with local saved homes, enquiries and pending requests. “Continue in demo mode” does not create a real account. No data is sent to Alta. Demo data is stored in shared preferences on each device, not synchronized between devices. Clear app/browser storage to reset it.

## Included

- Desktop sidebar, tablet layouts, phone bottom navigation; scrolling forms and touch targets.
- Property discovery, area/name search, bedroom/budget/availability filters, sorting and date selection.
- Saved homes, property details, enquiries and configurable rental conditions.
- Named private home/place collections, controlled read-only sharing/revocation, move-in plans, notes/checklists, calendar, guides, comparisons, private visit impressions, saved conversations and document tracker.
- Optional living-preference onboarding, recovery/password settings, actual in-app request updates, owner intake and server-authorized Alta staff review/publishing paths.
- Bengaluru area-centre/exact-coordinate map, things to do, 14 dated BIC event records, external Luma/Meetup discovery links and an optional server-side AI/voice guide. See `docs/discovery-integrations.md` for free-access research and configuration.
- Live Supabase email/password sign-up/sign-in, persisted sessions and sign-out.
- Server-authoritative quotes, booking requests, pending-request withdrawal and a My stays dashboard with snapshotted conditions.
- PostgreSQL row-level security, indexed inventory, bounded discovery RPCs, transactional quote checks, retry-safe requests and a confirmed-stay overlap constraint.
- Offline demo fallback **only when no backend settings are supplied**. A configured backend failure displays an error; it never silently substitutes sample data.

## Connect a new Supabase project

1. Create a development Supabase project in your account. No cloud project has been created by this implementation.
2. In SQL Editor, apply all six files in `supabase/migrations/` in filename order, then `supabase/seed.sql`, `supabase/events_seed.sql` and `supabase/gallery_seed.sql`. The migrations target a **new** project and should be applied once. Seeds are idempotent and do not overwrite existing properties.
3. Configure email/password authentication. Keep email confirmation enabled, set site/redirect allowlists and SMTP before public use. Recovery/password-update UI is provided; set `AUTH_REDIRECT_URL` to the authorized recovery route and validate native callbacks. Third-party OAuth, identity/KYC and instant account deletion are not implemented.
4. Copy `config/example.json` to `config/local.json`; replace the URL and key with your project's **public publishable key** (legacy anon keys also work).
5. Run:

```sh
~/Desktop/test1/sdk/flutter/bin/flutter run -d chrome --dart-define-from-file=config/local.json
```

Use the same config for native builds. **Never put a secret/service-role key, database password or payment secret into a Flutter build.** Dart defines are readable by app users. Row-level security is the protection for public keys.

## Rental and booking semantics

- A `home` is a listing/building; a `unit` is the specific private room or entire home that can be booked. A two-bedroom listing is **not** automatically booked in its entirety at a per-room price.
- Sample inventory is one bookable unit in each of five homes; three have no available units. It does **not** reflect live inventory.
- Draft policies: seven-night minimum, one-month deposit and 15-day notice. These are configurable in each home's `rules` JSON, not claimed to be Alta's policies.
- Current billing convention: `monthly_rent / 30 * nights`, rounded to paise at the end. The move-out date is exclusive. Rent and refundable deposit are separate. Actual tax, utility and fee handling requires a business decision.
- Quotes are recomputed in the database when a request is submitted. A stale/tampered accepted quote is rejected. Accepted rules and pricing are snapshotted in `bookings.quote`.
- `pending` requests **do not hold inventory**. Multiple requests may await review for the same unit. Only `confirmed` stays block inventory. Adjacent stays may share a checkout/check-in date.
- A request key makes retries idempotent; there is an atomic cap of ten pending requests per user.
- `confirm_booking` is callable only by the trusted `service_role`, never the app's public key. It locks the unit and relies on the database exclusion constraint to reject conflicting confirmations.
- Draft-policy requests cannot be confirmed. Finalize property policies (`is_draft: false`) and obtain a new request with the final terms. Do not rewrite old consent snapshots.
- Users may withdraw **only their own pending requests**. Confirmed-stay cancellation/refunds need an operator workflow; no refund is automatically promised.
- Enquiries are stored privately for operator review. Email/SMS/push notifications are not connected.

A guarded operations UI exists at `/#/operations`. A trusted project administrator must provision real staff membership in `alta_staff`; users cannot grant themselves that role. The local demo has no staff privilege toggle. Owners use `/#/list-your-home` to create private applications, not published inventory. Authorized staff review final bookings through a guarded RPC which calls the underlying confirmation function and records an audit.

## Layout and structure

```text
lib/app/            App router, theme, shared controller
lib/domain/         Property, rental-rule, quote and booking models
lib/data/           Demo + Supabase repositories, sample catalog
lib/ui/             Adaptive navigation, discovery, details, requests, dashboard
assets/images/      Optimized Alta property photography
supabase/           Database migration and draft seed
test/               Pricing, persistence and adaptive-flow tests
scripts/            Isolated PostgreSQL contract test harness
docs/               Flow mapping and launch checklist
```

Discovery uses server-driven filters/sort with 30 displayed results, a next-page probe and bounded detail hydration. There is no per-card quote/inventory request. Public home cache is capped at 200 records. Workspace catalog responses omit full plans/transcripts; detail is fetched on demand and at most 20 full records remain cached. Shortlists cap at 100 homes, workspace entities at 200, planning items at 100 and persisted chat history at 20 messages. My stays and operational queues are bounded. Deep offsets/large viewport maps should evolve to cursor/cluster APIs as measured; see the HLD. Event ingestion is centralized in a trusted scheduler, not fetched from the publisher by every device.

## Validation

```sh
~/Desktop/test1/sdk/flutter/bin/flutter analyze
~/Desktop/test1/sdk/flutter/bin/flutter test
~/Desktop/test1/sdk/flutter/bin/flutter build web --release
```

The PostgreSQL harness (`scripts/test_backend.py`) uses `pgserver` and `psycopg[binary]` in an isolated temporary cluster with minimal Supabase auth/storage stubs. Its PostgreSQL installation must include `btree_gist`; the lightweight macOS `pgserver` wheel needs that contrib extension added. It never accepts a production database URL. Hosted Supabase authentication, API grants and storage integration must still be tested in the development project.

On this machine, use the temporary test environment provisioned during development:

```sh
/private/var/folders/gw/4vlfjtbn13x5f1t1mk68ptsh0000gn/T/opencode/alta-sql-venv/bin/python scripts/test_backend.py
```

## Native prerequisites and releases

Native build attempts succeeded: Android debug APK and iOS simulator app, in addition to the web release. Gradle used already-accepted SDK licences and installed its required Android platform; Flutter downloaded iOS engine artifacts and used Xcode/Swift Package Manager. No `flutter upgrade` or manual licence acceptance was run. Check remaining doctor warnings, configure production signing/store packaging and validate real Android/iOS devices plus hosted auth/audio—not only compilation or widget tests.

```sh
~/Desktop/test1/sdk/flutter/bin/flutter build appbundle --dart-define-from-file=config/local.json
~/Desktop/test1/sdk/flutter/bin/flutter build ipa --dart-define-from-file=config/local.json
~/Desktop/test1/sdk/flutter/bin/flutter build web --dart-define-from-file=config/local.json
```

Android signing, Apple team/signing, production bundle IDs, store privacy disclosures and deployment need configuration. Current Android ID is `in.altaliving.alta_living`; iOS is `in.altaliving.altaLiving`. Confirm them before release. Web uses hash routing. Flutter web alone is not sufficient for property SEO; plan server-rendered acquisition pages consuming the same public API.

## Source assets

Names, starting rents and photographs come from Alta's public listings. Gallery provenance is recorded in `assets/data/gallery.json`. Availability and rental rules are illustrative. The prototype wordmark/icon is provisional. Mindtrip/Airbnb originals and ZIPs remain untouched outside the project and are **not** application assets. `docs/reference-screen-inventory.csv` traces all 1,523 captures without copying example passwords, emails or addresses.
