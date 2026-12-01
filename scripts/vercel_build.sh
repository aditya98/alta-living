#!/usr/bin/env bash
# Vercel build step for the Alta Living Flutter web app.
#
# Flutter is not a native Vercel runtime, so this script installs a pinned
# Flutter SDK into the build cache and compiles `build/web` with the
# build-time configuration pulled from Vercel environment variables.
#
# Required Vercel env vars (Project Settings -> Environment Variables):
#   SUPABASE_URL        project URL (public)
#   SUPABASE_ANON_KEY   public anon / publishable key
# Optional:
#   PUBLIC_APP_URL      e.g. https://alta-living.vercel.app
#   AUTH_REDIRECT_URL   password-recovery redirect
#   OAUTH_REDIRECT_URL  OAuth callback URL
set -euo pipefail

FLUTTER_VERSION="3.47.7"
FLUTTER_SHA256="af7455f540df951184c7953fbe3cf884766e7541dacf8571f9f582db03dd6230"

# A hosted deployment must never silently become the offline demo, or embed a
# service-role/server key if it was accidentally entered as the public key.
node <<'JS'
const url = process.env.SUPABASE_URL || '';
const key = process.env.SUPABASE_ANON_KEY || '';
if (!/^https:\/\/[a-z0-9-]+\.supabase\.co\/?$/.test(url)) throw new Error('Set the HTTPS Supabase project URL.');
let publicKey = /^sb_publishable_[A-Za-z0-9_-]+$/.test(key);
if (!publicKey) {
  try { publicKey = JSON.parse(Buffer.from(key.split('.')[1], 'base64url')).role === 'anon' && key.split('.').length === 3; } catch (_) {}
}
if (!publicKey) throw new Error('Set a public Supabase publishable/anon key, never a service-role or secret key.');
for (const name of ['ENABLE_AI', 'ENABLE_VOICE', 'OAUTH_GOOGLE_ENABLED', 'OAUTH_APPLE_ENABLED', 'OAUTH_FACEBOOK_ENABLED', 'INVENTORY_REVIEW_MODE']) {
  if (process.env[name] && !['true', 'false'].includes(process.env[name])) throw new Error(`${name} must be true or false.`);
}
JS

# The .vercel/cache directory persists across builds; keep the SDK there.
CACHE_SDK="${VERCEL_CACHE_DIR:-.vercel/cache}/flutter-${FLUTTER_VERSION}"

if [ -n "${FLUTTER_SDK:-}" ]; then
  FLUTTER_DIR="${FLUTTER_SDK}"
elif [ -x "${CACHE_SDK}/bin/flutter" ]; then
  echo "Using cached Flutter SDK at ${CACHE_SDK}"
  FLUTTER_DIR="${CACHE_SDK}"
else
  echo "Downloading Flutter ${FLUTTER_VERSION} ..."
  mkdir -p "$(dirname "${CACHE_SDK}")"
  STAGING="$(mktemp -d "$(dirname "${CACHE_SDK}")/flutter-download.XXXXXX")"
  trap 'rm -rf -- "${STAGING}"' EXIT
  ARCHIVE="flutter_linux_${FLUTTER_VERSION}-stable.tar.xz"
  URL="https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/${ARCHIVE}"
  curl -fsSL --retry 3 "${URL}" -o "${STAGING}/${ARCHIVE}"
  printf '%s  %s\n' "${FLUTTER_SHA256}" "${STAGING}/${ARCHIVE}" | sha256sum --check --status
  tar --no-same-owner -xf "${STAGING}/${ARCHIVE}" -C "${STAGING}"
  if [ -e "${CACHE_SDK}" ]; then
    echo 'SDK cache is incomplete; preserving it instead of deleting existing files.' >&2
    exit 1
  fi
  mv "${STAGING}/flutter" "${CACHE_SDK}"
  FLUTTER_DIR="${CACHE_SDK}"
fi

export PATH="${FLUTTER_DIR}/bin:${PATH}"

flutter --version
ACTUAL_VERSION="$(flutter --version --machine | node -e 'let s="";process.stdin.on("data",d=>s+=d);process.stdin.on("end",()=>console.log(JSON.parse(s).frameworkVersion))')"
if [ "${ACTUAL_VERSION}" != "${FLUTTER_VERSION}" ]; then
  echo "Expected Flutter ${FLUTTER_VERSION}; selected SDK is ${ACTUAL_VERSION}." >&2
  exit 1
fi
flutter config --enable-web
flutter pub get

# Assemble --dart-define flags only for env vars that are present.
DEFINES=()
for key in SUPABASE_URL SUPABASE_ANON_KEY PUBLIC_APP_URL AUTH_REDIRECT_URL OAUTH_REDIRECT_URL ENABLE_AI ENABLE_VOICE OAUTH_GOOGLE_ENABLED OAUTH_APPLE_ENABLED OAUTH_FACEBOOK_ENABLED INVENTORY_REVIEW_MODE; do
  value="${!key:-}"
  if [ -n "${value}" ]; then
    DEFINES+=("--dart-define=${key}=${value}")
  fi
done

echo "Building web release with ${#DEFINES[@]} dart-define(s) ..."
flutter build web --release --pwa-strategy=none "${DEFINES[@]}"
echo "Build complete: build/web"
