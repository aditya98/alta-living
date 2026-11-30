# Risk register

Likelihood/impact: 1 low–5 high. Score = L×I. These are planning assessments, not measured incident probabilities. **Open** means further staging/business work remains even where code safeguards exist.

| ID | Risk | L/I | Score | Existing mitigation / required action | Owner | Status |
|---|---|---|---|---|---|---|
| R01 | Draft conditions mistaken for official policy | 4/5 | 20 | Draft labels/snapshots; reject draft confirmation; business/legal approval required | Product/legal | Open launch gate |
| R02 | Room price mistaken for whole-home price | 4/5 | 20 | Explicit unit type and rent basis throughout quote/comparison; verify inventory | Operations/product | Mitigated, verify staging |
| R03 | Double booking under concurrent approvals | 3/5 | 15 | Unit lock + PostgreSQL confirmed-range exclusion; concurrent tests | Backend | Mitigated, load-test |
| R04 | Pending request interpreted as reservation/hold | 4/5 | 20 | Clear pending/no-hold copy; no instant-payment UI | Product/support | Mitigated, usability-test |
| R05 | Tenant reads another tenant’s private data | 3/5 | 15 | RLS, owner RPCs, identity cache guards and scoped shares | Security/backend | Mitigated, hosted audit needed |
| R06 | Privileged keys or self-granted staff access | 3/5 | 15 | Server-only secrets, administrator-provisioned staff and server verification | Security | Open provisioning gate |
| R07 | Shared notes disclose sensitive information | 3/4 | 12 | Explicit bearer-link warning, limited shareable types, revoke/delete | Product/security | Open content/privacy review |
| R08 | Lost updates between devices/operators | 3/4 | 12 | Workspace and staff-policy revisions; stale writes rejected in database tests | Backend | Mitigated; hosted validation needed |
| R09 | Search/map payloads or caches grow unbounded | 4/4 | 16 | Bounded server pages, batch hydration, bounded rendering/cache; viewport/cursor work at scale | Engineering | Active scaling work |
| R10 | AI fabricates policies/events/availability | 4/5 | 20 | Read-only grounded prompt, source time/URLs, no booking tools, evaluation required | AI/product | Open activation gate |
| R11 | AI/voice cost abuse across accounts | 4/4 | 16 | Auth, per-user quotas, length/time limits; add project budgets/global abuse controls | AI/security | Open activation gate |
| R12 | Unlicensed voice or competitor media used | 3/4 | 12 | Voice approval flag, Alta-only gallery, references excluded from assets | Legal/content | Open licence review |
| R13 | Stale/cancelled external events | 4/3 | 12 | Checked dates, expiry, complete-feed archival, no ticket-availability promises | Content/backend | Open scheduler monitoring |
| R14 | Approximate marker treated as address/directions | 4/4 | 16 | Approximate/exact distinction, no device location or commute claim | Product | Mitigated, verify exact data |
| R15 | Accessibility inferred from photographs | 3/5 | 15 | Unknown/unverified state; no unverified accessibility filter promise | Operations/legal | Open verification process |
| R16 | Receipt tracker treated as payment evidence | 3/5 | 15 | Explicit manual/unverified wording; no payment status transition | Finance/product | Mitigated |
| R17 | Payment retries/webhooks produce wrong balances | 3/5 | 15 | No payments enabled; require idempotent ledger, signatures, reconciliation and refunds | Finance/backend | Deferred integration gate |
| R18 | Native behavior differs despite shared Flutter UI | 4/4 | 16 | Shared contracts/adapters; physical device/OS/browser matrix required | Mobile/QA | Open launch gate |
| R19 | Recovery/deep links fail on iOS/Android | 4/4 | 16 | Configurable redirects; provider allowlists and native callbacks need end-to-end tests | Mobile/backend | Open |
| R20 | Unsafe uploads/identity retention | 3/5 | 15 | Sensitive uploads not implemented; require private storage/scanning/retention first | Security/legal | Deferred gate |
| R21 | Missing monitoring/backups/operational owner | 3/5 | 15 | Local contract tests only; staging monitoring, restore drill, support escalation required | Engineering/operations | Open launch gate |
| R22 | Flutter-only web app has poor property SEO | 4/3 | 12 | Plan SSR/static acquisition pages consuming shared public APIs | Growth/web | Open decision |
| R23 | Admin draft creation duplicated or published too early | 3/4 | 12 | Idempotent intake linkage, private drafts, final-policy/photo publishing checks; database tests passed | Operations/backend | Mitigated; verification process required |
| R24 | JSON content malformed or unsafe in public shared records | 3/4 | 12 | Schema/size/type checks, HTTPS-only links, plain-text rendering; malformed-content tests passed | Security/backend | Mitigated; broader fuzz/security review required |
| R25 | Booking-day/timezone disagreement | 3/4 | 12 | UTC scheduled events/IST display; finalize India business-day boundary consistently | Product/backend | Open policy decision |

## Launch blockers

Official terms/facts, hosted security tests, staff provisioning, native device validation, legal/privacy approval, source rights, production monitoring/backups and operational support ownership. Payment/KYC/voice features have additional activation gates and must not be enabled by a UI flag alone.
