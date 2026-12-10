#!/usr/bin/env bash
set -euo pipefail
for k in FIREBASE_API_KEY FIREBASE_PROJECT_ID FIREBASE_WEB_APP_ID FIREBASE_MESSAGING_SENDER_ID OIDC_ISSUER OIDC_AUDIENCE; do
  [[ -n "${!k:-}" ]] || { echo "Missing required Investor setting: $k"; exit 1; }
done
[[ "$OIDC_ISSUER" == "https://securetoken.google.com/$FIREBASE_PROJECT_ID" && "$OIDC_AUDIENCE" == "$FIREBASE_PROJECT_ID" ]] || { echo 'Firebase project and backend OIDC configuration mismatch'; exit 1; }
flutter pub get --enforce-lockfile
flutter build web --release --base-href /investor/ \
  --dart-define=API_BASE_URL=https://staging.algoray.tech \
  --dart-define=FIREBASE_API_KEY="$FIREBASE_API_KEY" \
  --dart-define=FIREBASE_PROJECT_ID="$FIREBASE_PROJECT_ID" \
  --dart-define=FIREBASE_APP_ID="$FIREBASE_WEB_APP_ID" \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID="$FIREBASE_MESSAGING_SENDER_ID"
test -s build/web/index.html
grep -Fq '<base href="/investor/">' build/web/index.html
test -s build/web/flutter_bootstrap.js
