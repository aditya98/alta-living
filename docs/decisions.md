# Decision log

**Confirmed** = explicitly chosen by the user. **Implementation choice** = technical choice made for this prototype, subject to review. **Open** = must not be treated as approved product policy.

| ID | Decision | Type / rationale | Consequence |
|---|---|---|---|
| D01 | Equal Android/iOS/web targets, shared Flutter foundation | Confirmed | One domain/repository contract; adaptive layouts, native validation still required |
| D02 | Supabase backend | Confirmed | PostgreSQL auth/storage/RLS/RPCs; no secret keys in clients |
| D03 | Full booking-request MVP with configurable draft conditions | Confirmed | Quote/request/status available; draft values are not official Alta rules |
| D04 | Alta-managed inventory, owner applications for review | Confirmed after Airbnb review | No independent host self-publication/payout marketplace |
| D05 | Approval-first bookings | Confirmed after Airbnb review | Pending does not hold inventory; staff/database determine confirmation |
| D06 | Area-centre map fallback until exact coordinates supplied | Confirmed | Approximation explicitly labelled; no fabricated address/routing certainty |
| D07 | Public event discovery where free access is available | User direction; implementation choice | BIC public feed adapter; Luma/Meetup links rather than unauthorized paid API access |
| D08 | Optional OpenAI text + ElevenLabs playback | User direction; gated implementation | Credentials, budgets, consent and voice licence approval required; no paid calls made |
| D09 | Unit-level relational reservations and immutable quote snapshots | Implementation choice | Building/listing ≠ rentable unit; conflicts enforced transactionally |
| D10 | Pending requests do not hold units | Implementation choice aligned with approval-first | Concurrent requests allowed; only one conflicting request may confirm |
| D11 | Private workspace records with revision checks; explicit read-only shares | Implementation choice | No implicit public profile/chat; stale writes rejected |
| D12 | Draft billing uses 30-night prorating | Implementation choice, **not official policy** | Must approve calendar-month/weekly/nightly/tax rules before launch |
| D13 | Manual document tracker, no sensitive-file upload/OCR | Implementation choice | Avoid pretending receipt processing/payment verification exists |
| D14 | Private visit impressions, no imported trust badges/reviews | Implementation choice | Public resident reviews need eligibility/moderation integration |

## Open decisions and required owners

| ID | Question | Owner | Blocks |
|---|---|---|---|
| O01 | Actual minimum stay, deposit, notice, cancellation, inclusions, taxes and fees per unit type? | Founder/legal/finance | Public booking launch |
| O02 | Calendar-month vs 30-night prorating; discounts and rate expiry? | Founder/finance | Production pricing/invoicing |
| O03 | When should payment be collected relative to approval and lease signing? | Founder/finance/legal | Payment integration |
| O04 | Should pending requests acquire expiring holds later? | Product/operations | Instant-booking evolution |
| O05 | Which staff accounts/approval limits and property verification process? | Operations/security | Real operator access/publishing |
| O06 | Verified occupancy, pets, accessibility, safety and physical unit facts? | Operations/legal | Relevant filters/claims |
| O07 | Confirmed change/cancel/refund process and escalation SLA? | Operations/finance | Post-booking lifecycle |
| O08 | Which payment, e-sign, KYC, tax and document providers? | Finance/legal/security | Regulated integrations |
| O09 | Which event partners permit commercial metadata reuse and in-app ticketing? | Partnerships/legal | Live broader event aggregation |
| O10 | AI model/voice, budgets, retention, evaluation and commercial licence? | AI/legal | AI/voice activation |
| O11 | Production tiles/geocoding/routing and SEO/public-page strategy? | Engineering/growth | Map reliability/acquisition |
| O12 | Privacy retention, account deletion/anonymization and data export requirements? | Legal/security | Privacy operations |
| O13 | Email/push providers, CRM/support ownership and response SLA? | Operations/engineering | Delivery and resident support |
| O14 | Approved scale/SLO, deployment region, backup/restore targets and native minimum OS versions? | Engineering/QA | Production readiness |

Do not infer these answers from Airbnb or Mindtrip policies. Record approval, date and rationale here before implementing irreversible/business-sensitive behavior.
