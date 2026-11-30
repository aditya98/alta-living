# Alta Living — High-Level System Design

**Version 0.2 · 30 Nov 2026 · Engineering baseline and scale plan**

This separates implemented components from production integrations still required. It does not claim production deployment, infinite scale or successful native release builds.

## 1. Architectural goal

Use Flutter as the common application layer for web, iOS and Android. Share business rules, state transitions, repository interfaces and backend contracts—not just visual styling. Keep platform-specific capabilities in adapters so a native-only library cannot become a dependency of housing/booking logic.

Alta-managed properties and approval-first reservations are the selected operating model. The database, not a client or AI reply, is the authority for availability, prices and confirmation.

## 2. System context

```mermaid
flowchart TB
  Person[Visitor / resident / owner applicant]
  Staff[Authorized Alta staff]
  Person --> Flutter[Shared Flutter app: web / iOS / Android]
  Staff --> Flutter
  Flutter --> Auth[Supabase Auth]
  Flutter --> API[PostgREST / explicit RPC API]
  Flutter --> Functions[Supabase Edge Functions]
  Flutter --> Tiles[Permitted OSM-derived tile provider]
  API --> DB[(PostgreSQL: inventory, requests, workspaces, roles, audit)]
  Auth --> DB
  Functions --> DB
  Functions --> OpenAI[Optional OpenAI text guidance]
  Functions --> Voice[Optional licensed ElevenLabs voice]
  Scheduler[Trusted scheduled source job] --> Functions
  Functions --> BIC[Public BIC event API]
  Flutter --> Links[External Luma / Meetup / ticket-provider pages]
```

Luma/Meetup links are not an internal reservation integration. The scheduled job, AI providers and hosted backend are undeployed until configured.

## 3. Flutter component architecture

```mermaid
flowchart LR
  UI[Adaptive presentation] --> State[Shared controller / scoped state]
  State --> Domain[Typed domain models / planning contracts]
  State --> Repo[Repository interfaces]
  Repo --> Live[Supabase adapters]
  Repo --> Demo[Explicit local demo adapter]
  UI --> Platform[Platform adapters: URL, clipboard, audio, auth callbacks]
  Live --> Backend[Common backend API]
```

### Components and responsibilities

| Component | Does | Must not do |
|---|---|---|
| Adaptive shell/router | Navigation, responsive sidebar/bottom nav, route restoration and command search | Authorize staff by showing a menu, or alter booking state |
| Discovery module | Bounded search pages, filters, sorting, cards, detail hydration and maps | Download the whole catalog or issue a quote RPC for each card |
| Housing domain | Rent basis, calendar dates, stay conditions, quote and booking DTOs | Depend on browser/OS APIs or treat an estimate as payment proof |
| Booking module | Present authoritative quote, capture acceptance, send retry-safe request | Confirm a unit, collect raw card data or rewrite accepted terms |
| Workspace module | Preferences, collections, plans, guides, private chat/history and revision-checked editing | Publish private material implicitly or overwrite stale revisions |
| City module | Editorial places, source-attributed dated events, provider links and approximate distances | Invent events, RSVP success or travel times |
| Operations module | Owner intake and server-authorized staff review/policy controls | Grant itself a role, bypass draft checks or publish unverified accessibility claims |
| Platform adapters | Session/deep-link transport, URL opening, clipboard and audio plugin calls | Leak secrets into Dart defines or become business-rule authorities |
| Demo repository | Explicit local, reviewable interactions without cloud credentials | Silently replace failed live responses or simulate staff/provider success |

Primary code boundaries: `lib/domain`, `lib/data`, `lib/app`, `lib/ui`.

## 4. Backend components

| Component | Current implementation | Scaling / production responsibility |
|---|---|---|
| Auth | Supabase session validation and user identity | SMTP, callbacks, recovery, revocation, MFA policy for staff |
| Discovery API | Bounded indexed search and home-ID batch hydration | Query-plan tests, cursor/viewport pagination as inventory grows |
| Inventory | Listings/buildings separate from rentable units | Authoritative physical inventory and future maintenance/PMS integration |
| Quote/request RPCs | Date validation, numeric pricing, immutable terms, idempotent requests | Final billing model, quote expiry and abuse protection |
| Confirmation | Staff verification, per-unit lock, confirmed-range exclusion | Approval SLA, conflict resolution, audited changes/refunds |
| Private workspace API | Owner isolation and optimistic revisions | Lightweight catalogs/detail fetches, data limits and retention |
| Sharing | Single-record bearer token, explicit creation, revocation | Abuse/moderation, expiry policy and optional authenticated collaboration |
| Updates | Booking-triggered owner-scoped inbox | Outbox-backed email/push delivery, retries/dead letters |
| Event ingestion | Trusted fixed-source BIC adapter and complete-snapshot archival | Scheduled workers, monitoring, partner permissions and freshness budget |
| AI/voice gateway | Session validation, bounds, quotas, timeouts and server secrets | Global spend/rate caps, quality evaluation, licence and retention approval |
| Staff administration | Server-side membership; no tenant self-grant | Administrator provisioning/revocation and staff MFA/audit |
| Self-hosted containers | Locked upstream Supabase stack; shared Traefik; n8n and separate PostgreSQL in `deploy/` | Docker/runtime acceptance, DNS/TLS, source/image review and protected backups; no deployment is currently running |

## 5. Data ownership and model

- `homes`: public approved discovery facts, monthly rent basis, configurable conditions and property imagery.
- `units`: actual rentable inventory belonging to a home; not publicly enumerable.
- `bookings`: owner, home/unit, exclusive checkout range, status, accepted quote/rules, request key and timestamps.
- `saved_homes`: owner→published-home relation.
- `flow_records`: private typed planning entities with revisions; do not store unbounded uploaded media in JSON.
- `flow_shares`: random bearer access to explicitly shared collections/guides only.
- `flow_notifications`: real booking status changes scoped to their owner.
- `local_events`: source URL, times, locality, checked time and publishing state.
- `assistant_usage`: atomic per-user/day request limits.
- `alta_staff`: trusted role membership, never user-writable.
- `booking_review_audit`: authorized approval/decline action and staff note.

Owner identity and private documents/conversations are not returned by public-share reads. Accepted quote data is not rewritten when current catalog terms change.

## 6. Critical booking sequence

```mermaid
sequenceDiagram
  actor Resident
  participant App as Flutter app
  participant API as Quote/request RPC
  participant DB as PostgreSQL
  actor Staff
  Resident->>App: Select unit type and dates
  App->>API: Fetch authoritative quote
  API->>DB: Validate published home, minimum stay and units
  DB-->>App: Quote + conditions
  Resident->>App: Accept conditions and request
  App->>API: Dates + accepted quote + idempotency key
  API->>DB: Recalculate / compare / persist pending snapshot
  DB-->>App: Pending, not held/reserved
  Staff->>API: Review and approve final terms
  API->>DB: Verify staff, lock unit, reject draft, enforce non-overlap
  DB-->>App: Confirmed status + owner update
```

External payment/AI calls are not made inside this database transaction. Confirmed cancellation/refund requires a separately approved workflow.

## 7. Concurrency and correctness

- Idempotency key prevents duplicate request creation on mobile reconnect/double-tap/retry.
- A bounded per-user pending-request count is checked atomically.
- Unit locking narrows write contention; unrelated properties/users do not require a global booking lock.
- PostgreSQL GiST exclusion protects overlapping **confirmed** ranges; adjacent checkout/check-in is allowed.
- Workspace revisions reject stale edits. A refresh must not silently overwrite another device’s changes.
- Staff mutations and draft-creation retries require the same revision/idempotency discipline.
- Slow side effects use future durable outbox/event workers; an HTTP success alone is not settlement or delivery proof.

## 8. Scalability design

### Implemented foundations

- Stable bounded discovery pages, plus one-record/batch hydration rather than a full catalog.
- Owner/kind/time indexes for private reads; indexed public filtering and ordering.
- No per-card network quotes or availability requests. The server returns date-scoped availability with a page.
- Maps group co-located properties and use the tile provider’s caching, rather than calling geocoding for every render.
- Workspace payload and entity limits, optimistic edits, and bounded chat history.
- Lightweight workspace catalogs, on-demand transcript/plan hydration, at most 20 cached full workspace records, and a 200-record public home cache.
- External event source fetching is centralized in a trusted job, not multiplied by every device.
- Stateless Edge Function adapters can scale independently of Flutter clients; database access uses Supabase-managed APIs/pooling.

### Scale milestones

| Stage | Design / work | Evidence required |
|---|---|---|
| Prototype/staging | Current bounded pages, indexes, transactional correctness and private-data contracts | Functional/security tests and actual native/browser matrix |
| 10k properties / 100k accounts | Load-test the implemented indexes/catalog/cache budgets; deploy monitoring/backups | Query plans and p95/p99 latency, bandwidth/mobile memory measurements |
| Higher public browse traffic | CDN/thumbnail variants, SSR public pages, API read caching with invalidation, viewport-based clustered maps | Cache-hit ratio, stale-data budget, egress and geography tests |
| Higher booking/write traffic | Maintain single authoritative reservation writer; partition high-volume event/audit data as measured; queue slow side effects | Lock contention, conflict/retry rates, pool and queue-depth metrics |
| Multi-city / larger organization | Region/city filtering, tenant/staff authorization boundaries, retention and audited operational workflows | Data-isolation tests, disaster recovery and regional latency |

Do not introduce many microservices prematurely. Start with the modular client and transactional PostgreSQL backend; split workloads only when ownership, latency or measured scale warrants it.

### Budgets and limits

Current design uses 30 displayed discovery results with a next-page probe; RPCs cap responses; workspace entity count and payload sizes are bounded; chat history and AI requests are bounded. These limits are safety budgets, **not an SLA or proof of benchmark performance**.

Large workspace/list/map workloads must use lightweight catalogs and targeted detail/viewport requests. Deep offsets should evolve to keyset/cursor pagination. The UI must say when a view is bounded; it must not claim that one page contains every home.

## 9. Cross-platform contract

| Concern | Shared behavior | Adapter / validation |
|---|---|---|
| Pricing and dates | Same server quote, exclusive checkout, separate deposit, immutable consent | IST/business-day policy and device timezone tests |
| Navigation | Same feature routes and permission model | Web hash URLs; native deep-link callbacks need setup |
| Forms | Shared validation and scrollable adaptive layout | Keyboard, safe-area, touch, screen reader and large-text tests |
| Persistence | Same live API/state model | Local demo is intentionally per-device, not synchronization |
| Authentication | Same account and RLS identity | Browser redirect vs iOS/Android link registration |
| Maps | Same house-coordinate/approximation contract | Provider/network/caching behavior by platform |
| Audio | Same consent and provider result | Audioplayer/browser gesture/audio-session tests |
| Files | Manual tracker now; secure provider contract later | Never require a browser-only API in domain logic |

Platform functionality must be demonstrated on physical Android/iOS devices and supported browsers. The web release, Android debug APK and iOS simulator app have compiled successfully. The installed Flutter/Xcode toolchain used Swift Package Manager for the simulator build; CocoaPods was not required for that build. Production signing/store packaging, real devices, hosted authentication callbacks and provider playback still require validation.

## 10. Security and privacy

TLS, RLS, explicit RPC grants, protected staff membership, server secrets, least-privilege third-party calls, bounded input/output, owner-scoped caches and explicit share/AI consent. Treat event/catalog/source text as data, never executable instructions.

Before sensitive uploads/KYC: private storage, short-lived signed downloads, MIME/size limits, malware scanning, redaction and retention. Before payments: provider tokenization, verified webhooks, ledger and reconciliation. Before real staff access: trusted provisioning, MFA policy and audit review.

## 11. Deployment and observability

- Separate development/staging/production projects and credentials.
- Apply versioned migrations, run contract tests and preserve backward compatibility once clients are released.
- CI: formatting/analyzer, Flutter tests, backend contracts, Edge Function type/tests, native builds and web build.
- Instrument API latency/error/conflict rates, database pool/locks, event freshness, job retries, approval turnaround and provider costs.
- Redact tokens, PII, private chats and documents from logs.
- Configure backups/point-in-time recovery as available; test restoration and staff-role revocation.
- Use staged releases and feature flags; never activate payments/KYC/voice through a client flag alone.

## 12. Integrations and design decisions

See `integrations.md` for every external boundary, `risks.md` for unresolved risks, `decisions.md` for confirmed/open product choices and `PRD.md` for acceptance criteria. Infrastructure deployment, SLOs, native minimum versions and commercial providers remain decisions requiring approval.
