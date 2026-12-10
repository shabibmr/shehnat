# Investor Firebase configuration (INV-02)

Use the Firebase project matching the backend OIDC issuer and audience. Never put service-account keys or OAuth client secrets in Flutter builds. Public Firebase application options are platform-specific.

## Web staging

Enable Google in Firebase Authentication > Sign-in method. Register a Web app and add staging.algoray.tech to authorized domains. Obtain the web app API key, project ID, app ID and messaging sender ID. Verify backend OIDC issuer is https://securetoken.google.com/<project-id>, audience is the project ID, and the JWKS configuration matches that issuer.

From production/investor, with Flutter 3.50.2:
```sh
flutter pub get --enforce-lockfile
flutter build web --release --base-href /investor/ \
  --dart-define=API_BASE_URL=https://staging.algoray.tech \
  --dart-define=FIREBASE_API_KEY="$FIREBASE_API_KEY" \
  --dart-define=FIREBASE_PROJECT_ID="$FIREBASE_PROJECT_ID" \
  --dart-define=FIREBASE_APP_ID="$FIREBASE_WEB_APP_ID" \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID="$FIREBASE_MESSAGING_SENDER_ID"
```

For INV-03, reuse the existing staging Firebase API key/project ID and add the web app ID and sender ID to the staging environment. Deploy build/web under /investor/ with a route fallback and no fallback into /api/. Current staging workflow does not deploy investor assets. Do not publish or deploy until configuration and acceptance are verified.

## Android and iOS

Register the actual package/bundle identifiers from the platform build files. Configure the Android signing certificate SHA-1/SHA-256 fingerprints for each signing environment; register the iOS app, configure Google OAuth callback URL scheme and use the correct iOS client ID and bundle ID. Supply each platform's own app ID and API key using the same compile-time definitions. Native Google provider behavior and build settings require device verification; web CI is not mobile acceptance.

## Acceptance

Test successful sign-in, popup cancellation, unregistered verified identity, inactive and staff denial, refresh after ten minutes, account switching, external logout, revoked or disabled provider credentials, backend session denial, and protected deep links. Never enable the financial execution gate for this test. Remote administrative revocation is not instantaneous: provider refresh and backend authorization must reject it; verify actual behavior with a test account. No real project values are committed here.
