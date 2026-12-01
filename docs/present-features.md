# Present features and implementation inventory

This records what exists in the project, not what Airbnb/Mindtrip offer. Production deployment is not implied.

**Status meanings:** Working locally = reviewable in demo; Connected path = Supabase implementation provided but staging configuration/testing required; Gated = provider credentials/enable flag required; Partial = a deliberately limited workflow; Deferred = not implemented.

| Area | Current implementation | Status / limits |
|---|---|---|
| Platforms | Android, iOS, web project targets; shared Dart domain/repositories | Web release, Android debug and iOS simulator builds succeeded; production signing and physical-device validation outstanding |
| Hosted review app | Vercel web connected to Supabase project gjufjuvjyltvrkxqqepz; eight clearly labelled draft sample homes | Live at https://alta-living.vercel.app; all seven migrations applied; no finalized inventory, activated social/AI providers or commercial readiness claim |
| Navigation | Desktop sidebar/tablet rail, mobile bottom navigation, grouped workspace launcher, standalone search and shortcut | Working locally; adaptive layout tests |
| In-app help | Optional first-visit app tour; skip/back/next/replay via Help; listing-specific property guide | No sign-in; versioned device-local dismissal/completion, separate from profile preferences; no provider calls |
| Discovery | Search, bedrooms, budget, dates, availability, sorting, map/list | Server paging implementation; no unbounded catalog response |
| Property detail | Rent basis, size, metro/locality, draft terms, inclusions | Working locally and connected path; facts/policies need approval |
| Photography | Eight Alta catalog covers plus seven additional Alta-source photos; zoomable gallery | No competitor photographs included |
| Map | Area-centre fallback, supplied exact coordinates, grouped co-located homes, OSM attribution | No device location, routing or guaranteed commute estimates |
| Saved homes | Persisted shortlist and named home/place collections; comparison accessed from Saved Homes | Private; bounded catalog hydration; no default budget exclusion of saved homes |
| Sharing | Read-only collection/guide token, explicit consent, revocation and private-copy flow | Connected path; demo cannot share across devices |
| Preferences | Four-step optional onboarding, interests, area, budget, style; edit/retake | Working locally; not biometric/personality inference |
| Comparison | Saved Homes subfeature: searchable, scrollable saved-only selector; up to three homes; compare rent/deposit/conditions | `/saved/compare`; legacy `/compare` redirects; unsaving removes the home from comparison; estimate, not a guaranteed quote |
| Plans | Starter checklist/custom items, visits/events/places, notes, reorder, removal/undo | Personal planning, never reservation authority |
| Calendar | Month/agenda, requested/confirmed move-ins, scheduled personal items, iCalendar export text | No Google/Apple calendar OAuth or automatic external sync |
| Enquiries | Authenticated private property enquiry | Recorded, not emailed |
| Quotes | Server date checks, 30-night draft prorating, paise precision, separate deposit | Actual commercial billing rules still need approval |
| Requests | Authentication, accepted quote, idempotency key, pending request, own withdrawal | No hold/payment/instant confirmation |
| My stays | Requests and confirmed stays with immutable quoted conditions | Latest 100 records; operator cancellations not automatic |
| Updates | Database-triggered booking status inbox, mark read | In-app only; email/push not connected |
| Visit notes | Private star/tag/note impressions | Not public reviews, verified ratings or trust badges |
| Bengaluru | Editorial places and dated 14-record BIC snapshot, expiry and checked-time labels | Live BIC sync requires deployment/scheduler; Luma/Meetup are external links |
| Guides | Heading/note/place/home/link/quote blocks, cover, layout labels, preview/share | No external-video extraction, media upload or creator revenue |
| AI | Read-only OpenAI Responses function; consent, limits, timeouts | Gated; no credentials or paid calls supplied |
| Voice | ElevenLabs generated MP3 playback, separate consent and licence gate | Gated; no microphone/realtime voice-agent flow |
| History | Private last-20-message threads, unanswered saved questions, continue/rename/delete | Persisted in local demo or Supabase; provider retention is separate |
| Documents | Manual private receipt/document tracker and stay assignment | Partial: no file upload/scanning/OCR/payment verification |
| Account | Email/password auth, generic recovery email request, password update, sign-out | Hosted auth/SMTP/deep links need staging validation |
| Social login | Google/Apple/Facebook Supabase PKCE browser login, callback registrations, explicit provider flags | Inactive until configured; provider/browser/device acceptance outstanding; no demo provider calls |
| User profile | Private own-account profile card; preferred name, bio, occupation, home city, languages, initials-avatar colour; preserves living preferences | Revision/RLS protected; no public profile, fake identity badge or photo upload |
| Transitions | Immediate section navigation, short opaque detail fade, stable page identities, reduced-motion support and detail push/back | Rapid navigation/back-state regression tests pass |
| Containers | Locked official Supabase stack, shared Traefik proxy, n8n with separate PostgreSQL, private networks, persistent storage and production TLS override | Configuration/static checks only; Docker is absent, so no containers started or runtime acceptance claimed |
| Support/privacy | Support and deletion-review requests | Recorded for review; no instant account deletion promise |
| Owners | Property intake and photo-rights declaration | Alta-managed applications, not public host self-publishing |
| Operations | Server-verified staff queues, policy/publishing controls, draft creation, booking review audit | Connected path only; no demo staff privilege toggle |
| Data safety | RLS, revision checks, UID-scoped account state, bounded catalogs/caches, schema validation, quote revalidation, confirmed-range exclusion | 67 isolated PostgreSQL checks passed; hosted security certification is still outstanding |

## Files by responsibility

- `lib/domain/`: home/rules/quote/booking, city data, planning and workspace record contracts.
- `lib/data/`: demo/Supabase housing repositories, private workspace and operations adapters, city/provider adapters.
- `lib/app/`: shared controller, identity-scoped caches and routes.
- `lib/ui/`: adaptive discovery/details, city/assistant, workspace/settings/calendar, gallery and operations screens.
- `supabase/migrations/`: relational inventory/bookings, private workspace, roles, shares, status inbox and discovery indexes/RPCs.
- `supabase/functions/`: bounded source sync and secret-holding AI/voice adapters.
- `scripts/`: reference audit preparation, source-owned media preparation and isolated database tests.

## Definitely absent

No real payment method collection, payment/refund status, identity-document capture, insurance underwriting, gift-card money, creator payouts, independent-host permissions, fabricated reservations/reviews/AI messages, automatic email delivery, production monitoring, live CRM/PMS integration or app-store release.

Validation evidence is maintained separately in `validation.md`; feature existence and production readiness are different claims.
