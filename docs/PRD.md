# Alta Living — Product Requirements Document

**Version:** 0.3 · **Status:** development handover / staging specification · **Date:** 30 Nov 2026

## 1. Product purpose

Help people discover furnished Bengaluru homes, understand flexible-housing conditions, compare alternatives, plan their move and request an Alta-reviewed stay. Help new residents discover local places and communities without confusing third-party event discovery with housing reservations.

Alta is **not a generic Airbnb clone**. Its differentiator is clear minimum stays, rent basis, deposits, notice periods, inclusions and cancellation conditions. A room in a building is not automatically an entire apartment.

## 2. Confirmed product decisions

- Android, iOS and web are equal functional targets, sharing Flutter domain logic and repository contracts.
- Supabase is the initial backend.
- Alta manages inventory. Owners apply; authorized Alta staff review, publish and approve. No independent-host self-publishing or payout marketplace.
- Booking is **approval-first**. A pending request does not hold a unit or promise a reservation.
- Rental rules are configurable draft values until business/legal approval. Draft requests cannot be confirmed.
- Neighbourhood centres are explicitly approximate until exact coordinates are provided.
- Preserve Alta's forest/yellow/off-white palette while adapting Airbnb-style photo-led browsing and Mindtrip-style planning/chat workspaces.
- Comparison is a subfeature of Saved Homes and uses only the user's saved shortlist, with at most three homes selected.
- First-time education is optional, replayable and separate from profile preferences or provider consent.
- Google/Apple/Facebook sign-in is supported through gated Supabase PKCE flows; private profile data is scoped to the immutable user ID, not email.
- Self-hosted infrastructure uses the locked Supabase service stack, separate n8n/PostgreSQL containers and one shared Traefik HTTP proxy. Databases remain private; container readiness is a deployment gate.

These are user-confirmed decisions, not inferred Airbnb requirements. Open decisions are tracked in `decisions.md`.

## 3. Users and roles

| Role | Jobs | Access boundary |
|---|---|---|
| Visitor | Browse, search, inspect conditions, discover Bengaluru, take/replay tutorials | Published public catalog and optional help only |
| Resident / applicant | Save, compare saved homes, plan, request stays, track status, manage private profile/preferences | Own records, bookings, enquiries and updates |
| Property-owner applicant | Submit property details and authorized photo links | Own private submission; cannot publish or approve |
| Alta staff | Review owner submissions and requests, manage approved policies/publishing | Server-verified staff membership |
| Platform administrator | Provision/revoke staff, manage provider secrets and infrastructure | Trusted administration, never a client-side role toggle |

## 4. Reference scope

Reviewed: 375 Mindtrip web captures, 512 Airbnb iOS captures, 636 Airbnb web captures, and the Airbnb overview showing 108 flows. The **1,523 screenshots are not 1,523 separate product features**. Numbered overviews, local OCR and source hashes support the audit. Competitor photography, names, reviews, badges, testimonials and policy promises are not shipped as Alta content.

See `reference-audit.md` and `reference-screen-inventory.csv` for traceability.

## 5. Functional requirements

| ID | Requirement | Acceptance criteria |
|---|---|---|
| AL-01 | Adaptive discovery | Same catalog and actions on phone, tablet and desktop; no horizontal overflow at supported sizes |
| AL-02 | Search/filter/sort | Area/name word-prefix search, budget, bedroom, rent basis, selected-date availability; 30 displayed results per server page |
| AL-03 | Property detail | Owned photography, rent basis, size, locality, inclusions, conditions and availability shown consistently |
| AL-04 | Photo gallery | Full-screen zoomable viewer; only real available photographs; no fabricated rooms/photos |
| AL-05 | Map discovery | Approximate and exact pins distinguished; co-located homes remain accessible; attribution visible |
| AL-06 | Saved-only comparison | Saved Homes → Compare; searchable bounded selector contains saved homes only; at most three selected; unsaving removes a comparison choice; rent basis, deposit and draft terms remain explicit |
| AL-07 | Living preferences | Optional name, area, budget, interests and assistant style; editable/skip-able; no mandatory exact address or ID |
| AL-08 | Saved homes / collections | Owner-scoped persistence; named collections; add/remove homes and places; rename/delete; no default budget exclusion of favourites; 100-home shortlist limit |
| AL-09 | Controlled sharing | Explicit bearer-link consent; read-only collection/guide; revoke/delete invalidates access; no private chat/profile/booking leakage |
| AL-10 | Move-in planning | Create checklist/custom plan, add/edit/remove/reorder notes/visits/events, mark tasks done and schedule in IST |
| AL-11 | Personal calendar | Month/agenda views distinguish proposed and confirmed items; calendar export is not a booking action |
| AL-12 | Housing enquiry | Signed-in private enquiry; no false claim that email/SMS was sent |
| AL-13 | Server quote | Move-out exclusive; dates validated; monetary arithmetic to paise; deposit separate; accepted terms snapshotted |
| AL-14 | Booking request | Authenticated, retry-safe request; server rechecks quote/availability; pending status explicit |
| AL-15 | Withdrawal | Only own pending request can be withdrawn; confirmed cancellation requires an operator workflow |
| AL-16 | Staff approval | Real staff role checked in database; draft terms rejected; conflicting confirmations rejected atomically; review audit created |
| AL-17 | Owner intake | Private submitted inventory/photo-rights declaration; staff-only draft creation; no self-publication |
| AL-18 | Local discovery | Editorial places differentiated from dated events; source links, checked time and expiry behavior shown |
| AL-19 | Guides | Private editable headings/notes/place/home/link/quote blocks, cover choice, layouts, preview and explicit sharing |
| AL-20 | Ask Alta / chat history | Mindtrip-inspired scrollable conversation, prompt cards, bounded pinned composer and direct-browse context cards; configured AI only; private transcript history, unanswered questions, rename/delete/continue |
| AL-21 | Optional voice | Separate user confirmation; licensed configured voice; no background microphone or automatic audio generation |
| AL-22 | Updates | Actual booking status updates; owner-only read/mark-read; no synthetic unread alerts |
| AL-23 | Visit impressions | Private user notes/ratings clearly not public verified resident reviews |
| AL-24 | Account/security | Email sign-up/sign-in/sign-out, recovery request and authenticated password update; immutable Supabase UID scopes private caches; provider launch is not successful authentication |
| AL-25 | Document tracker | Manual, private record with unverified amount/optional external link; no claim of file upload/OCR/payment proof |
| AL-26 | Support/privacy requests | Record support/deletion requests for authorized review; do not pretend retention-aware deletion is instant |
| AL-27 | Separate global search | Standalone Search Alta area; All homes is one grouped catalogue entry, not a wall of individual properties; query handoff uses server search |
| AL-28 | Optional in-app tutorials | Nonblocking first-visit tour; Next/Back/Skip/replay via Help; property-specific guide uses current listing facts; device-local dismissal/completion, no mandatory sign-in |
| AL-29 | Private user profile | Airbnb-inspired own-account profile; preferred name, optional bio/occupation/home city/languages and initials-avatar colour; preserve living preferences; revision/RLS validation; no public profile or fabricated verification |
| AL-30 | Google / Apple / Facebook login | Gated Supabase PKCE browser flows, registered native callbacks, cancellation/error handling and session return; provider credentials/redirects required; inactive in demo |
| AL-31 | Predictable transitions | Immediate section changes; short opaque detail fade; stable page identities, reduced-motion support and push/back preserving prior filtered views |
| AL-32 | Container deployment | Locked official Supabase services, Traefik, n8n with separate PostgreSQL, private networks, persistent volumes, health-check declarations and opt-in production TLS; explicit startup/config/runtime acceptance required |

## 6. Core state machine

```mermaid
stateDiagram-v2
  [*] --> Pending: authenticated accepted request
  Pending --> Cancelled: applicant withdrawal
  Pending --> Declined: authorized Alta review
  Pending --> Confirmed: final terms + unit availability + staff approval
  Confirmed --> OperatorReview: change/cancellation support request
```

`OperatorReview` is a planned support process, not an automatic reservation status transition currently implemented. There is no `paid` state without a verified payment integration. Planning checkboxes never confirm a booking.

## 7. Explicit boundaries

Not launch-ready or not in this release: payments/refunds, instant booking/expiring holds, identity/liveness checks, lease signing, tax invoicing, emergency/safety workflows, independent-host payouts, insurance, gift cards, referral commissions, public user profiles/profile-photo uploads, live multi-user chat, email/push delivery, sensitive-file uploads/scanning/OCR, broad event API aggregation, media-to-guide extraction, native store distribution and SEO-ready server-rendered property pages. Provider controls and container configuration do not imply activated social login, live automation or a running backend.

These features require integrations or business policy, not a button copied from a reference. See `integrations.md`.

## 8. Cross-platform acceptance

- One Flutter project, domain and backend authority for all three platforms.
- Shared API contracts, date/price validation and consent wording.
- Touch targets, scrollable forms, keyboard accessibility and large-text behavior tested on phones/tablets/desktop dimensions.
- Platform services limited to adapters/plugins: sessions/deep links, clipboard/link opening, audio and map delivery.
- Web, physical Android and physical iOS staging tests required. Widget tests alone are not proof of native release readiness.
- No feature may be marked production-ready solely because the web preview works.

## 9. Scale targets — goals, not measurements

The near-term inventory target is **200 rentable units**, which may belong to fewer published homes/buildings. Inventory and listing counts are not interchangeable. Catalogue browsing is server-paginated; saved homes hydrate independently of the visible search page. A 200-entry public client cache is not an inventory limit. Comparison operates on the user's saved shortlist (maximum 100 saved homes) and renders at most three detail panels. Existing regression tests cover 200 cached inventory entries without polluting comparison choices; this is not a hosted load-test SLA.

Initial staging goals: 10,000 published properties, 100,000 accounts and 100 read requests/second with realistic inventory/tenant data. Target p95 discovery API latency below 500 ms and booking mutations below 1 s, excluding external AI. Validate with load tests before adopting these as an SLA.

Bound responses, index public discovery/tenant reads, avoid per-card API calls, keep authoritative booking transactions in PostgreSQL, and move slow external work to bounded asynchronous jobs. Detailed phases in `HLD-system-design.md`.

## 10. Release gates

1. Approve actual terms, rent basis, tax/fee treatment, property facts and photography.
2. Apply migrations to staging; test real auth, private data isolation and staff provisioning.
3. Validate double-booking prevention, retries, stale quotes and stale edit rejection.
4. Configure real support ownership and operational audit/retention.
5. Complete native prerequisites/signing/device tests.
6. Configure backups, monitoring, provider budgets and abuse controls.
7. Approve legal/privacy disclosures and source/provider usage rights.
8. Configure and physically test Google/Apple/Facebook accounts, redirects, Apple relay/missing email, consent, cancellation and session restoration. No provider is live merely because its client button exists.
9. Install Docker/Compose 2.24.4+; run real Compose configuration/startup, database/API/n8n health, HTTPS/DNS, owner setup, least-privilege webhook and backup/restore acceptance. Docker is currently unavailable in the coding environment.

## 11. Metrics to instrument

Search→detail, detail→shortlist, quote→request, approval rate, approval turnaround, enquiry response time, search abandonment, no-result rate, availability conflicts, support resolution, native/web error rate and API p95 latency. **No fabricated analytics counters are included.** Instrumentation requires a privacy-approved provider and event schema.

## 12. Current implementation and validation checkpoint

- 54 Flutter tests passed; analyzer reports no issues.
- 67 isolated PostgreSQL contract checks passed, including profile ownership/validation and booking concurrency safeguards; 3 Deno normalization tests previously passed.
- Web release, Android debug and iOS simulator builds succeeded. Production signing/store release and physical-device acceptance are outstanding.
- 15 static deployment checks passed for source integrity, Compose shapes, private networks/ports, local/TLS route templates, persistence and temporary credential-file guards. These are not Docker runtime checks.
- Supabase sources are commit-locked and hash-verified. No running Docker backend/n8n containers, production environment, active workflows or certificates were created; Docker is absent.
- Hosted Supabase/provider credentials, final commercial rental policies, production monitoring/backups and real social-login acceptance remain unconfigured/unvalidated. No paid AI/voice calls or live-site deployment were performed.

Detailed evidence and boundaries: `validation.md`, `present-features.md`, `social-login-profiles.md` and `../deploy/README.md`.
