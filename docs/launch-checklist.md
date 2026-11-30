# Before public launch

- [ ] Connect a development Supabase project; test sign-up, email confirmation, login, expiry, sign-out and private-data isolation through the actual API.
- [ ] Enter real property/unit inventory and approve all photos, descriptions and per-room/entire-home pricing.
- [ ] Finalize minimum stays, deposits, notices, inclusions, cancellation rules, prorating, taxes and fees. Remove draft flags only after business/legal review.
- [ ] Create an authenticated operator workflow for approvals, declines, inventory reallocation, confirmed cancellation and audits. Never expose service-role keys in clients.
- [ ] Choose payment provider; implement server-created orders, verified webhooks, idempotent settlement, refunds and reconciliation. No client-only payment confirmation.
- [ ] Decide if pending requests should hold units. If so, add expiring holds and transactional hold-to-confirm conversion; do not relabel current pending requests as reservations.
- [ ] Add password recovery, account deletion, privacy/terms links, support contact, consent retention and data-retention policies.
- [ ] Configure SMTP, operational notifications, support response process and application monitoring. Add enquiry rate limits/CAPTCHA and edge/API abuse protection.
- [ ] Use Asia/Kolkata as the business timezone consistently. Current PostgreSQL `current_date` follows the database timezone; app dates follow device calendar dates. Define and test one business-day boundary before launch.
- [ ] Load-test implemented server-driven word-prefix search, 30-result pages, lightweight workspace catalogs and bounded caches. Add cursor/viewport APIs and more than 100 stays/queue records as measured growth requires.
- [ ] Add property galleries and thumbnail/CDN variants. Replace approximate map points with verified property coordinates; validate a production tile provider. Configure and stage-test the optional OpenAI/ElevenLabs functions before enabling them.
- [ ] Measure API/query performance with realistic inventory; monitor pool usage, payload size, indexes and query plans. Configure Supabase backups and recovery testing.
- [ ] Test physical Android/iOS devices, tablets, Safari/Chrome, keyboard navigation, screen readers, large text and offline/slow-network cases.
- [ ] Install native build prerequisites, set signing/team/production identifiers, approve app icons and complete store privacy disclosures.
- [ ] Add CI with pinned Flutter tooling, frontend tests and backend integration tests. Roll out through a staging environment, not directly to the existing Alta website.
- [ ] Decide web acquisition strategy; supplement the Flutter app with SEO-friendly public pages if needed.

Not shipped: payments, KYC, lease signing, automated approvals, native distribution, admin UI, maintenance/resident services, realtime microphone/voice agents, paid Luma/Meetup API access or the complete Mindtrip flow set. Map and optional text/voice assistant source are included; cloud integrations remain undeployed.
