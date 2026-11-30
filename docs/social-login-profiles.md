# Profiles and social sign-in

## Implemented vs activated

- `/profile`: responsive Airbnb-inspired own-account profile card, preferred name, optional 500-character bio, occupation, home city, six language options, initials/avatar colour, living preferences and account/security links. All profile content is **private** under the existing workspace ownership/RLS/revision controls. No public profile directory, ratings, ID-verification claim or photo upload is simulated.
- `/login`: email/password sign-in/sign-up and password recovery, plus Google, Apple and Facebook provider controls. Contextual sign-in dialogs still return to the action that requested authentication. A completed login opens the profile area; a provider browser launch alone is **not** considered a login.
- Connected social login uses Supabase OAuth with **PKCE**, minimal user information and an external browser on Android/iOS. The SDK exchanges the callback for a session. No provider client secrets, access tokens or identity claims are stored in editable profile records.
- Demo social buttons are inactive. Enabling a build flag only makes a button available; it cannot replace provider/dashboard configuration. No Google, Apple, Facebook or live Supabase login has been performed or certified in this workspace.

## Backend

Apply migrations through `202611300007_profile_details.sql` in order. Profile details reuse the single private `flow_records` profile per authenticated Supabase user. The new validation trigger bounds optional text/languages and rejects arbitrary avatar URL values. The existing unique-profile and stale-write protections remain.

Account scoping uses the immutable Supabase user ID, not email. This supports Apple relay email or a provider without email and prevents two accounts with the same visible email from being treated as one client workspace. Provider-supplied names may prefill the optional editor; no provider picture URL is loaded or claimed to be verified.

## Provider dashboard setup

All three providers must point their **provider-side OAuth callback** at:

`https://YOUR_PROJECT_REF.supabase.co/auth/v1/callback`

This differs from the app redirect below. Keep secrets only in Supabase/provider dashboards.

1. **Google:** create/configure an OAuth web client, consent screen, authorized domains and the Supabase callback URI; enter client ID/secret in Supabase Auth → Providers → Google. Publish consent/complete verification if required by the selected scopes and audience. Browser-based mobile OAuth uses this same web client; no embedded WebView is used.
2. **Apple:** configure Sign in with Apple, a Services ID, Team ID, signing key and approved return URL/domain; configure the Apple provider in Supabase. Manage signing-secret expiry/rotation and private-email relay requirements. Apple Developer access may require a paid membership. This implementation is browser-based Apple OAuth, **not** a native Apple ID-token sheet. Confirm App Store and Apple branding requirements before release.
3. **Facebook:** configure a Meta app/Facebook Login, valid OAuth callback, app domains, privacy-policy/data-deletion URLs and eligible live-mode/app-review permissions; configure app ID/secret in Supabase. The app requests `email`, not friends/contacts. A missing email is not treated as a missing authenticated identity.

Do not enable a provider for all users until its review/configuration is complete. Supabase's identity-linking behavior must be tested with existing email accounts; this app does not perform unsafe client-side account merges or offer fake linking/unlinking buttons.

## Redirects and public build flags

Add exact app redirects to Supabase Auth → URL Configuration. Avoid broad wildcard production redirects.

### Web

Default: the current web origin plus `/`. Use HTTPS in production; HTTP is accepted only for localhost/127.0.0.1 development.

```json
{
  "SUPABASE_URL": "https://YOUR_PROJECT_REF.supabase.co",
  "SUPABASE_ANON_KEY": "YOUR_PUBLIC_PUBLISHABLE_KEY",
  "OAUTH_GOOGLE_ENABLED": true,
  "OAUTH_APPLE_ENABLED": true,
  "OAUTH_FACEBOOK_ENABLED": true,
  "OAUTH_REDIRECT_URL": "https://app.altaliving.in/"
}
```

Web OAuth navigates the current tab and returns to the app origin. The SDK restores/exchanges the session; the account/profile control is available afterward. In-memory forms or an unfinished booking action are not automatically replayed across the full-page redirect. Validate refresh, cancellation/error callbacks and confirmation-email flows on the deployed origin.

### Android/iOS

Default: `in.altaliving.alta://login-callback`. Set `OAUTH_REDIRECT_URL` to this value in mobile public configuration, or omit it to use the default. Do **not** reuse the HTTPS web override in a mobile build. Native callback registrations are in `android/app/src/main/AndroidManifest.xml` and `ios/Runner/Info.plist`.

Flutter's built-in native route deep-link handling is disabled so Supabase's `app_links` observer receives the authentication callback rather than GoRouter attempting to open a `login-callback` page. This is authentication-only: verified universal/App Links and private sharing-link routing remain a separate release task. PKCE mitigates custom-scheme interception; prefer verified links for production where feasible.

`AUTH_REDIRECT_URL` remains the separate existing password-recovery setting. Configure/test its destination; OAuth activation does not certify password recovery or SMTP delivery.

Build with `flutter ... --dart-define-from-file=config/local.json` (or platform-specific public configuration). Never include provider secrets, service-role keys or signing keys in these files.

## Acceptance and release checks

- Each provider: new account, existing account, cancellation, denied permissions, expired/invalid callback, browser return, cold-start callback, sign-out and session restoration.
- Google/Apple/Facebook on web, Android and iOS; real devices in addition to simulator compilation. No provider availability is inferred from a successful build.
- UID-isolated profiles, saved homes and private records after account switching; duplicate-email/linking cases; Apple relay/missing email; profile validation and concurrent edits.
- Production callback allowlists, consent/privacy disclosures, Meta deletion process, Apple branding/developer requirements, email templates and abuse/rate limiting.
- Review native session storage and secure-storage requirements before production. Supabase Flutter's default persisted session is not an app-specific encrypted vault implementation.
- Initials avatars only today. Real photo uploads require a private, validated storage/moderation flow; public profiles require explicit sharing consent and a separate public-data model.

References: [Supabase social login](https://supabase.com/docs/guides/auth/social-login), [Flutter OAuth](https://supabase.com/docs/reference/dart/auth-signinwithoauth), [Google](https://supabase.com/docs/guides/auth/social-login/auth-google), [Apple](https://supabase.com/docs/guides/auth/social-login/auth-apple), [Facebook](https://supabase.com/docs/guides/auth/social-login/auth-facebook).
