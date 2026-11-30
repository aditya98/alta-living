# Bengaluru discovery, maps and assistant integrations

Research checked **30 November 2026**. Availability, quotas and terms can change.

## What is available without a paid API

| Source | Research finding | Implementation |
|---|---|---|
| Bangalore International Centre | Public Events Calendar JSON API and ICS export responded without authentication | 14 source-attributed event records bundled as a dated snapshot; Supabase sync function refreshes the public API |
| Luma | Public Bengaluru discovery page; official calendar API requires Luma Plus | Current-city discovery link; no undocumented endpoint or recurring page scraper |
| Meetup | Public Bengaluru discovery; official GraphQL API access offered with Meetup Pro | Current-city discovery link; no paid integration or recurring scraper |
| BookMyShow | Public Bengaluru events discovery | External discovery link; registration/payment stays with the provider |
| OpenStreetMap | Open map data; standard tiles are best-effort and governed by usage policy | Interactive house/area map, attribution, identified native requests and built-in caching |
| OpenAI | API usage has separate billing from ChatGPT; promotional credits are not guaranteed | Optional, disabled-by-default server-side text guide using the Responses API |
| ElevenLabs | Limited free API quota; voice/library and commercial-use restrictions apply; startup grants available by application | Optional TTS response playback, gated by explicit server licence approval and client enable flag |

Free access does not automatically grant unlimited commercial reuse. Review publisher/provider terms and attribution, and obtain permission where required before a public launch. No accounts/subscriptions were created and no paid API calls were made during implementation.

### Primary sources

- BIC JSON feed: https://bangaloreinternationalcentre.org/wp-json/tribe/events/v1/events?per_page=40
- BIC calendar: https://bangaloreinternationalcentre.org/events/?ical=1
- Luma API requirements: https://help.luma.com/p/luma-api
- Luma discovery: https://luma.com/bengaluru
- Meetup API access: https://www.meetup.com/api/general/
- Meetup API guide: https://www.meetup.com/api/guide/
- OSM tile policy: https://operations.osmfoundation.org/policies/tiles/
- OpenAI separate API billing: https://help.openai.com/en/articles/9039756-billing-settings-in-chatgpt-vs-platform
- OpenAI Responses API: https://platform.openai.com/docs/api-reference/responses/create
- ElevenAPI quotas/pricing: https://elevenlabs.io/pricing/api
- ElevenLabs commercial-license plan comparison: https://elevenlabs.io/pricing
- ElevenLabs startup grants: https://elevenlabs.io/startup-grants
- ElevenLabs TTS API: https://elevenlabs.io/docs/api-reference/text-to-speech/convert

## Map behavior

`lib/domain/neighbourhood.dart` contains editable **approximate area-centre reference points** for JP Nagar, Hulimavu, Vasanthapura, Bellandur, Yelachenahalli and Bilekahalli. These are not surveyed administrative centroids or property addresses. Every known home is mapped. Three Hulimavu homes share one pin; tapping it opens all three, rather than hiding overlapping homes.

When `homes.latitude` and `homes.longitude` are supplied together in Supabase, those coordinates automatically take precedence. Green pins indicate supplied exact coordinates; muted pins indicate approximate area centres. Unknown neighbourhoods without coordinates are explicitly reported as unmapped, rather than pinned at a fabricated location. No user geolocation or microphone permission is requested.

The homes catalog supports list/map views. Around you includes a city map with places to visit. Straight-line distances from the selected neighbourhood centre are labelled approximate, never presented as road distance or travel time. Events without verified coordinates are not placed at fabricated venue locations.

Default tiles: `https://tile.openstreetmap.org/{z}/{x}/{y}.png`. The library uses browser caching on web and built-in caching on native. Only interactive viewing is supported; no offline download, tile scraping or prefetch feature is provided. Use `MAP_TILE_URL` to change to a permitted OSM-based production provider, and add its required attribution. OSM's community tile server has no commercial SLA.

## Events setup

Apply both migrations in order, then `supabase/seed.sql` and `supabase/events_seed.sql` to the new development project. The event seed is a snapshot—not a live availability or RSVP feed. Expired records are hidden in both the app and database policies. Cards show source and checked date; stale data is marked for verification. A blank ticket-price field is **not** treated as “free admission.”

`sync-public-events`:

- Fetches only the configured BIC public JSON endpoint (no user-controlled URLs/SSRF).
- Accepts calls only with the server's service-role credential; tenants cannot trigger public-source fetching.
- Skips refresh if source records were checked within the last hour.
- Normalizes at most 40 event records; stores titles, times, locality and source links, not full descriptions, attendees or external artwork.
- On a complete feed, atomically archives omitted events and upserts current ones. On a truncated feed, only upserts returned records. Provider failures preserve cached data.
- Is not deployed or scheduled automatically. After deployment, configure a trusted scheduler, preferably every 6 hours, using securely stored credentials.

Bundled-demo updates can be generated manually with:

```sh
python3 scripts/update_event_snapshot.py
```

This uses the public BIC API, not Luma/Meetup page scraping. A full Luma/Meetup API adapter can be added later if Alta chooses the required subscriptions/permissions. Public calendars from additional partners can be added when their reuse rights are known.

## Optional assistant setup

The Flutter app never contains OpenAI/ElevenLabs secrets. The functions validate real Supabase user sessions with `auth.getUser`, even though gateway JWT verification is disabled for compatibility with publishable keys. Only user/assistant history is accepted; system/developer roles from clients are discarded. Requests have bounded body/text/history/output lengths and provider timeouts.

Set these **Supabase function secrets**, using a local ignored env file or the dashboard:

```text
OPENAI_API_KEY=<your secret>
OPENAI_MODEL=<a Responses-compatible model available to your API project>
ALLOWED_ORIGINS=https://your-staging-domain.example,http://localhost:8086

# Only if voice is desired and the licence is approved:
ELEVENLABS_API_KEY=<your secret>
ELEVENLABS_VOICE_ID=<an authorized voice in your account>
ELEVENLABS_MODEL=eleven_multilingual_v2
ELEVENLABS_COMMERCIAL_USE_APPROVED=true
```

Do not set the approval flag until you have verified the voice and account permit Alta's intended commercial usage. Free quotas and a startup-grant application are not themselves approval. No voice cloning is implemented.

Deployment commands for **you to run after selecting your development project**:

```sh
supabase link --project-ref YOUR_PROJECT_REF
supabase secrets set --env-file config/.env.functions
supabase functions deploy living-assistant
supabase functions deploy assistant-voice
supabase functions deploy sync-public-events
```

The CLI is not installed as part of this project. These commands change a cloud project and were **not executed**. The migration also needs to be applied before invoking functions.

Then set `ENABLE_AI: true` in your ignored Flutter config. Set `ENABLE_VOICE: true` only if desired. Use a web port/origin listed in `ALLOWED_ORIGINS`:

```sh
~/Desktop/test1/sdk/flutter/bin/flutter run -d chrome --web-port 8086 --dart-define-from-file=config/local.json
```

### Assistant boundaries and costs

- Read-only guidance grounded in published Alta properties and stored upcoming events. No booking, payment or cancellation tools are available to the model.
- No live web search, fabricated events or simulated replies. Draft conditions must remain clearly marked. Generated answers can still be inaccurate; verify source links and terms.
- User consent is required before sending messages/selected area to OpenAI. The last 20 transcript messages can be saved privately in Alta (per-device demo storage or Supabase). Workspace lists use lightweight metadata and hydrate transcripts on demand. `store:false` is requested from OpenAI; provider retention policies still apply independently of deleting an Alta transcript.
- Voice generation requires a separate confirmation. It sends up to 2,000 answer characters to ElevenLabs and plays returned MP3 bytes. No audio is uploaded to storage and no microphone recording/realtime voice agent is implemented.
- Atomic per-user daily limits: **30 text requests / 10 voice requests**, UTC day. Failed provider requests can consume quota. These are safeguards, not a guaranteed monetary spend cap; also configure provider budgets/alerts, abuse controls, and production-wide limits.
- OpenAI API keys and billing must be set up independently of this OpenCode session or ChatGPT subscription.

Functions are type-checked, and pure feed normalization has local tests. Hosted auth, provider credentials, actual AI quality, speech playback on physical devices, publisher permission and live scheduling still need staging validation.
