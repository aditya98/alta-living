# Alta design direction

The palette is unchanged: forest `#244D3F`, yellow `#F3D77B`, off-white `#FAFAF7`, ink `#202D28`, muted `#727970` and pale green `#F0F3EC`.

The UI combines patterns, not competitor branding:

- **Airbnb-inspired discovery:** capsule search, consolidated icon/category navigation, photo-first rounded cards without heavy borders, floating wishlist controls and a lighter property-detail photo mosaic.
- **Mindtrip-inspired workspace:** persistent full desktop sidebar and compact tablet navigation rail, clear active navigation, spacious content areas, focused white panels and map/list switching.
- **Alta identity:** green actions, warm yellow accents, explicit flexible-stay conditions and no copied pink palette, proprietary typeface, trust badge or review claim.

Inter is bundled locally under its SIL Open Font License (`assets/fonts/OFL.txt`); it does not require a runtime font API. Source: Google Fonts' Inter distribution.

Responsive search/category layouts preserve phone/tablet/desktop functionality. Existing quote, booking, privacy, account, staff and integration behavior is unchanged; this is a presentation pass.

## Search and companion workspace refresh

- Global search is now a standalone `/search` page, accessible from the dedicated sidebar search control, phone toolbar and keyboard shortcut. It no longer mixes every cached house into the workspace results. A single **All homes** group opens `/explore`, passing the query into the existing paginated catalogue search. Catalogue filters and date selection remain in the homes area.
- The workspace launcher groups actions into Find & Save, Plan & Explore, and Manage; its bounded dialog scrolls on phones rather than opening a long flat popup.
- Ask Alta has a Mindtrip-inspired conversation workspace: starter prompt cards, a scrollable transcript, a fixed/bounded composer, private history and contextual direct-browse cards. Mobile contextual cards move into the scrollable body; the composer remains reachable when the keyboard opens.
- Context cards are explicitly direct navigation, not fabricated AI recommendations. Provider activation, consent, voice approval and draft-question persistence remain guarded. No paid provider calls were made.

## Optional education and shortlist comparison

- New visitors see a non-blocking **Take a tour / Not now** invitation. The app tour has five visual instructional steps; Help replays it without sign-in. Each property has a three-step **Help with this home** guide using its actual rent basis, photos and current draft/published terms. The tour teaches navigation without generating bookings, preferences, AI answers or consent.
- App-tour completion/dismissal is stored per device/browser under `alta.app_tutorial.v1`; it is not an account-wide flag. Storage failures do not block browsing. Property-guide completion does not mark the app tour complete.
- Comparison belongs to **Saved Homes**, not catalogue discovery or the top-level workspace menu. `/saved/compare` shows only hydrated saved homes, with a bounded scrollable search selector rather than a catalogue-wide chip wall. Users select up to three; unsaved homes are removed from active comparisons. `/compare` redirects for old links.
- A catalogue of 200 units does not require rendering 200 comparison choices. Catalogue search remains server-paginated (30 visible results per page); saved records are hydrated independently of the current search page/cache. The 200-entry client cache is not an inventory cap. The existing 100-home per-user shortlist limit remains; comparison renders at most three detail panels. No inventory was created or deployed by this change.

## Navigation transitions

Section switches use explicit no-transition pages rather than OS-dependent push animations. Detail pages use a short fade over an opaque Alta canvas, preventing outgoing text/cards from showing through. Page identity includes GoRouter's unique page key and route URI, so query changes and pushed copies cannot reuse the wrong route state. Reduced-motion settings disable detail fades. Listing cards push details, and back returns to the prior filtered/saved view where a stack exists; direct links still fall back to All homes.
