# Reference audit and Alta adaptation

## Reviewed sources

| Source | Captures | Method |
|---|---:|---|
| Mindtrip Web Nov 2026 | 375 | All captures represented in 15 numbered visual overviews; all 375 OCR records reviewed; critical screens also read at original resolution |
| Airbnb iOS Nov 2026 | 512 | All captures represented in eight numbered visual overviews; full local OCR and source hashes |
| Airbnb Web Nov 2026 | 636 | All captures represented in ten numbered visual overviews; full local OCR and source hashes |
| Airbnb flow overview | 1 | Read the supplied overview showing 108 flows; distinguishes flows from individual screen captures |

**Total: 1,523 reference screenshots**, plus the flow-overview image. The two ZIPs contain 1,148 screenshots, not only 108 images. Inputs were preserved. ZIP extraction was restricted to bounded screenshot entries under temporary review storage; no archive code or unrelated paths were executed.

`reference-screen-inventory.csv` gives every screenshot’s filename, hash, source/platform, observed UI action signals, flow family, Alta adaptation, route and implementation boundary. It deliberately omits example passwords, emails, personal addresses and long competitor text. Flow-family adaptation is not a claim that every intermediate screen or commercial integration was reproduced.

## What the references mean for Alta

| Reference pattern | Alta implementation / boundary |
|---|---|
| Bold welcome and setup | Alta positioning and optional four-step living preferences |
| Search where/when/who/budget | Bengaluru area/name search, stay dates, bedrooms, rent basis, budget and available-for-dates filtering; no unverified occupancy claims |
| Map/list and place detail | Property map/list, co-located homes, approximate/exact coordinates, details and source-owned photos |
| Photo tours | Zoomable actual Alta gallery; no competitor pictures or invented room photographs |
| Reviews and trust badges | Private visit impressions; public verified resident reviews/quality badges require an eligibility/moderation process |
| Wishlist/collections | Named private home/place collections, add/remove, rename/delete and controlled read-only sharing |
| Itineraries/trips | Personal move-in plans, proposed visits, checklists, notes, reorder and scheduled items |
| Calendar/next events | Month/agenda planning and requested/confirmed move-in entries; exported iCalendar text is not an external account connection |
| Guides/inspiration | Local guide blocks, sources, cover choice, preview and explicit sharing |
| Private assistant/history | Stored questions/transcripts and optional configured AI/voice; no fabricated model responses |
| Invitations/group chat | Read-only bearer-link sharing/revocation now; membership-based multi-user chat is deferred |
| Booking request/checkout | Accepted server quote and pending Alta approval; payment, insurance and instant booking are not simulated |
| Host onboarding/listing editors | Alta-managed owner submissions, staff-only draft creation/policy publishing and audited booking review |
| Host pricing/payout dashboard | Monthly unit pricing and final terms; no fake earnings, dynamic discounts, tax or payout balances |
| Receipts/media/import | Manual document tracker; sensitive uploads, OCR, email receipt import and media-to-guide extraction require integrations |
| Account/privacy/recovery | Shared settings, preferences, real configured recovery/password update, sign-out and deletion-review request |
| Help/reporting/support | Recorded enquiries/support/owner requests and actual in-app booking updates; no unstaffed emergency promise |

## Explicit non-copy decisions

- Alta-managed inventory rather than independent host self-publication.
- Approval-first, no pending inventory hold or automatic payment confirmation.
- Housing minimum stays/deposits/notices/inclusions remain explicit; Airbnb nightly/insurance/payout rules are not inherited.
- Approximate markers stay labelled until coordinates are provided.
- No imported community ratings, superhost badges, completed stays, reviews, payouts, gift cards or creator revenue.
- Live paid APIs, sensitive identity capture, signatures and refunds are integration decisions, not placeholder success screens.

## Reproducibility

Preparation scripts: `prepare_reference_review.py`, `review_reference_images.swift`, `review_airbnb_archives.py`, `build_reference_inventory.py`. Review outputs are temporary; reference screenshots are not Flutter assets. Real Alta photo provenance is in `assets/data/gallery.json` and `reference-flows.md`.

Use `PRD.md` for product requirements, `present-features.md` for actual implementation, and `integrations.md`/`risks.md`/`decisions.md` for unresolved dependencies. The shared Flutter implementation is functionally adapted—not a pixel-identical clone of either reference product.
