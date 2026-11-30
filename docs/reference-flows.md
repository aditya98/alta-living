# Reference adaptation

375 supplied Mindtrip screenshots remain in the parent folder. A sampled overview and selected full-size frames informed this initial milestone.

| Reference | Alta interpretation | Status |
|---|---|---|
| 001: bold welcome/positioning | “Move in. Live on your terms.” discovery hero | Implemented |
| 009 / 369: account modal | Email/password account dialog; explicit local demo account | Implemented; hosted auth requires config |
| 017–025: onboarding preferences | Stay dates, budget and bedroom preferences | Implemented as discovery controls, not an onboarding wizard |
| 033 / 049: persistent sidebar | Explore, Saved homes, My stays, How it works | Implemented; bottom navigation on phones |
| 057 / 073: cards and detail panels | Housing cards, property details and request summary | Implemented |
| 065 / 113: focused filtering dialogs | Budget, bedroom count and available-for-dates filters | Implemented |
| 201: trip calendar | Move-in/move-out picker plus dated stay records | Implemented; calendar dashboard is future work |
| 225: discovery cards + map | Housing discovery and Bengaluru map | Implemented; approximate area centres replaced by supplied exact coordinates |
| 233: saved collections | Personal property shortlist | Implemented; shared/named collections deferred |
| 353–361: account/settings | Sign-in/sign-up/sign-out | Basic account implemented; settings/deletion/reset deferred |
| Chat, travel itinerary, recommendations | Bengaluru neighbourhood companion | Read-only OpenAI guide and optional ElevenLabs playback implemented behind configuration; no fake AI replies, itinerary generation deferred |

## Added housing-specific flows

Explore → property → stay dates → server quote → accept conditions → authenticate → pending request → My stays → withdraw pending request.

Property → enquiry → authenticate → private enquiry record.

Operator → finalize terms → new accepted request → trusted confirmation → database overlap check → confirmed stay.

## Photography provenance

These images were downloaded from Alta's website, EXIF-orientation corrected, resized to at most 1400×1100, and compressed for a self-contained prototype:

```text
https://www.altaliving.in/homes/harbour/08-1bhk-bedroom.jpg
https://www.altaliving.in/homes/lantern/09-living-room.jpg
https://www.altaliving.in/homes/linden/01-3rd-floor-living-room.avif
https://www.altaliving.in/homes/meridian/01-living-room.avif
https://www.altaliving.in/homes/wren/01-wren-2-living-room.avif
https://www.altaliving.in/homes/cedar/01-living-room.jpg
https://www.altaliving.in/homes/juniper/01-living-room.jpg
https://www.altaliving.in/homes/skyline/01-living-room.jpg
```

For a larger catalog, use authorized photography in the `home-images` bucket and set `homes.image` to a public HTTPS image URL. Only trusted administrators may upload; tenants have no storage write policy. Add thumbnails, dimensions and gallery records before scaling media delivery.
