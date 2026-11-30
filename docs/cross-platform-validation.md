# Shared-platform validation matrix

| Capability | Web | Android | iOS |
|---|---|---|---|
| Shared Flutter/Dart compilation | Release build passed | Debug APK passed | Simulator app passed |
| Shared adaptive presentation | Desktop/phone/large-text widget tests | Android presentation variant passed | iOS presentation variant passed |
| Pricing, date rules and backend contracts | Shared tests | Same domain/API | Same domain/API |
| Private workspace/plans/guides | Shared tests passed | Shared implementation | Shared implementation |
| Staff role enforcement | Database tests passed | Same guarded RPC | Same guarded RPC |
| Physical-device end-to-end | Browser review; full hosted tests required | Required | Required |
| Auth/recovery redirects | Staging allowlist/SMTP required | Native callback setup/test required | Native callback setup/test required |
| AI and voice | Gated, provider/device testing required | Gated, provider/device testing required | Gated, provider/device testing required |
| Production release/signing | Deployment required | Signing/store review required | Signing/store review required |

The common ground is shared business logic, repositories, API contracts and feature routes. Platform-dependent session transport, links/clipboard/audio and safe-area/keyboard behavior remain adapters and validation obligations, not separate implementations of pricing or booking authority.

Do not describe this as a released production app or a tested real-device reservation/payment service merely because all three builds compile.
