# Validation record

Original local validation environment: Flutter 3.47.7 / Dart 3.13.5, macOS. A hosted **review deployment** was added on 1 December 2026 (see below). No paid AI/voice calls were performed.

## Completed checks

- **Flutter analyzer:** no issues.
- **54 Flutter tests passed:** pricing, date bounds, persistence, idempotent requests, adaptive layouts/large text, tablet navigation rail, grouped standalone search/query handoff, rapid section switching/stable route pages, detail push/back filter preservation, reduced-motion navigation, small-screen assistant composer with keyboard, optional tutorial/dismissal/completion/replay, property-specific draft guidance, saved-only comparison/three-home limit/removal/legacy redirect, 200-entry cache isolation, saved homes above the default budget, private profile editing/preservation/large text, provider gates/redirect validation, demo social isolation, mocked OAuth launch/cancel/session return and contextual login completion, mobile booking, map-coordinate contracts, source attribution, workspace revisions, metadata hydration, UTF-8-safe calendar export, checklist/guide editing, unanswered question persistence, Android/iOS presentation variants and denial of staff self-grant.
- **67 isolated PostgreSQL contract checks passed:** all migrations, filters/prefix paging, batch detail, quote tampering/retries, owner isolation, overlapping confirmation and adjacent stays, staff provisioning/approval/audit, stale policy edits, private/idempotent draft creation, lightweight workspace catalog, stale workspace writes, controlled share/revocation, profile read/write isolation and field bounds, schema safety, event archival/expiry and concurrent quotas.
- **3 Deno normalization tests passed.** All three Edge Functions passed type checks.
- **Web release build succeeded:** `build/web/`.
- **Android debug build succeeded:** `build/app/outputs/flutter-apk/app-debug.apk`.
- **iOS simulator build succeeded:** `build/ios/iphonesimulator/Runner.app`.
- The Airbnb/Mindtrip-inspired presentation refresh retained Alta's palette and booking/privacy behavior. Discovery and the property mosaic were visually reviewed in the browser; all three platform builds were rerun successfully.
- The subsequent Ask Alta/search refresh was browser-reviewed: conversation layout, contextual browse cards, grouped workspace launcher and standalone All homes search entry. Analyzer is clean; web release, Android debug and iOS simulator builds succeeded again. AI remains unconfigured, and no provider calls were made.
- Optional tutorial and Saved Homes comparison changes passed the expanded suite and all three builds. The local preview was restarted with no-store headers to prevent older JavaScript being reused; private browser storage was not cleared. Help controls were confirmed in the updated browser preview. The 200-unit regression checks client-side shortlist isolation, not a hosted load-test SLA.
- User-profile and social-login changes passed analyzer, all Flutter tests, all database checks and web/Android/iOS simulator builds. Provider tests use deterministic fixtures with no network/auth provider calls; real Google/Apple/Facebook and hosted Supabase callback flows remain unconfigured/unvalidated. Profile presentation was reviewed in the browser.
- Explicit navigation transitions passed analyzer, the full Flutter suite and web/Android/iOS simulator builds. Section navigation no longer uses platform-dependent pushes; detail back navigation preserves the prior search state.
- **15 static deployment checks passed:** locked Supabase source hashes/licence, compose YAML shapes, pinned service tags, bind assets, database/port isolation, persistent volumes/health-check declarations, n8n safeguards, local/TLS proxy templates (including IPv6 CIDRs), production command retention and temporary-file credential initialization/overwrite guards. These are not Docker runtime checks.
- **Container execution is blocked:** no Docker CLI/Desktop installation was found. `deploy/manage.py check` reports this rather than simulating success. No production `.env`, running Docker backend/n8n containers or activated workflows were created. Upstream Supabase sources were fetched and hash-verified; actual `docker compose config`, startup/health, networking, TLS and restore acceptance remain outstanding. The managed review deployment below is separate from this Docker stack.

## Hosted review deployment — 1 December 2026

- User-authorized initialization of existing Supabase project `gjufjuvjyltvrkxqqepz`: readonly preflight found an empty public schema, then all seven migrations and draft sample/gallery/event data were applied transactionally.
- Hosted metadata: eight review homes, zero finalized homes; all 12 public application tables have RLS enabled. The migration registry is separately RLS-protected and revoked from client roles.
- Live anonymous API checks: discovery HTTP 200/eight draft homes; private units denied; workspace RPC returns “Sign in first.” No real user account, booking, operator approval or paid provider call was created by these checks.
- Vercel review app deployed at `https://alta-living.vercel.app`; cloud Flutter build succeeded; browser shows the review label and eight server results without console errors. Root/deep route, JS and image HTTP checks passed.
- Four no-network Vercel build tests passed: missing configuration rejection, service-role key rejection, explicit review/provider flags and non-immutable asset caching. Flutter analyzer and all 54 tests passed again before the hosting commit.
- Supabase auth URL settings were updated for the confirmed Vercel hostname. These checks do not certify email deliverability, new-user authentication, Google/Apple/Facebook, staff operations or physical-device acceptance. See `hosted-deployment.md` for setup and remaining release gates.

## Test-driven fixes

The expanded tests found an input-dialog controller being disposed before its route animation completed. The prompt now owns its controller in widget state and disposes it on unmount. The additional test selectors and platform-override teardown were also corrected. The final full Flutter test suite passed without suppressing these failures.

## What this does not prove

Compilation/presentation tests are not physical-device acceptance, app-store signing/review, hosted Supabase authentication/RLS certification, live staff operational readiness, provider/audio quality, source reuse permission or a load-test SLA.

Required next: staging project setup, real Android/iOS devices and browsers, recovery/deep-link configuration, final rental/fact/photo approval, support ownership, monitoring/backups/restore drill and measured API/mobile performance at the HLD target scale. Payments, KYC, document scanning, automatic refunds and provider ticketing remain unimplemented integrations.

Reference audit: 1,523 screenshot records in `reference-screen-inventory.csv`; originals/ZIPs are not application assets. The restored local demo is served at `http://127.0.0.1:8085` while this session's preview server is running.
