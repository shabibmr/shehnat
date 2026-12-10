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

For INV-03, reuse the existing staging Firebase API key/project ID and add the web app ID and sender ID to the staging environment. Deploy build/web under /investor/ with a route fallback and no fallback into /api/. The current manual-only staging workflow builds and packages Investor assets with the staging Firebase configuration. CI does not deploy; an authorized operator must explicitly dispatch the staging deployment after prerequisites are satisfied. Do not publish or deploy until configuration and acceptance are verified.

## Android and iOS

Current source identifiers: Android `com.shehnat.shehnat_investor`; iOS `com.shehnat.shehnatInvestor` (iOS deployment target 15.0). Confirm these are the intended distribution identifiers before registering them. Merged PR #61 removes the Android debug-signing fallback and provides local iOS callback placeholders. Actual approved signing and callback values remain required; synthetic native compilation and callback assertions passed; actual signed artifact verification and device UAT are outstanding. Configure the Android signing certificate SHA-1/SHA-256 fingerprints for each signing environment; register the iOS app, configure Google OAuth callback URL scheme and use the correct iOS client ID and bundle ID. Supply each platform's own app ID and API key using the same compile-time definitions. Native Google provider behavior and build settings require device verification; web CI is not mobile acceptance.

## Acceptance

Test successful sign-in, popup cancellation, unregistered verified identity, inactive and staff denial, refresh after ten minutes, account switching, external logout, revoked or disabled provider credentials, backend session denial, and protected deep links. Never enable the financial execution gate for this test. Remote administrative revocation is not instantaneous: provider refresh and backend authorization must reject it; verify actual behavior with a test account. No real project values are committed here.

See [manual authentication UAT checklist](AUTHENTICATION_UAT.md) for prerequisites, test cases and evidence requirements. iOS compile-time options include `FIREBASE_IOS_CLIENT_ID` and `FIREBASE_IOS_BUNDLE_ID`; provide platform-specific public options and an explicit HTTPS `API_BASE_URL` for native builds. Never embed signing secrets or service-account credentials.

## Native release setup (staging, no publishing)

1. Confirm the existing Firebase project matches backend OIDC, Google provider enabled, and register Android and iOS apps under the source identifiers above. Retrieve each platform's own API key, app ID, project ID and sender ID. The app ID must be for its platform; the sender ID must match the app ID project number. These are public client options, not service-account keys.
2. Android: use the existing approved signing key if one exists; otherwise obtain owner approval for a new test/distribution key. Copy `android/key.properties.example` to ignored `android/key.properties`; supply storeFile (absolute or android-relative path), storePassword, keyAlias, keyPassword locally. Never paste passwords or keystore into chat or Git. Register the actual certificate SHA-1/SHA-256 via Firebase Project settings > Android app. To inspect the certificate on the authorized machine: `keytool -list -v -keystore /path/to/approved.jks -alias APPROVED_ALIAS` (enter password interactively). Gradle release has no debug fallback; missing/invalid signing must fail. Verify final APK signer with Android SDK apksigner.
3. iOS: obtain CLIENT_ID and REVERSED_CLIENT_ID from the actual iOS GoogleService-Info.plist; copy the Encoded App ID from Firebase Project settings > iOS app. Existing FirebaseAuth signInWithProvider uses a web OAuth callback, so both encoded app ID and reversed Google client ID placeholders are provided. Copy `ios/Flutter/InvestorFirebase.xcconfig.example` to ignored `ios/Flutter/InvestorFirebase.local.xcconfig` and fill those two values. Confirm the built Info.plist resolves them (not blank or unresolved placeholders). Configure Apple team, certificate/provisioning in Xcode, on an authorized Mac. Never commit signing credentials.
4. From production/investor copy `config/android.example.json` or `config/ios.example.json` to corresponding ignored `config/android.local.json` or `config/ios.local.json`. Fill public options from the correct Firebase app; use the existing staging HTTPS API origin. Run the offline preflight before each native build. It checks shapes and cross-field consistency, not actual registration or credential validity. It does not build, upload, or deploy.

```sh
python3 scripts/native_preflight.py android config/android.local.json
flutter pub get --enforce-lockfile
flutter build apk --release --dart-define-from-file=config/android.local.json
# On the authorized Mac, with iOS signing configured:
python3 scripts/native_preflight.py ios config/ios.local.json
flutter build ios --release --dart-define-from-file=config/ios.local.json
```

Build commands are for the authorized operator only; no builds have been published or deployed. The Xcode Release/Profile Flutter build phase also checks actual DART_DEFINES, callback build settings and bundle ID; missing or mismatched values fail before Flutter build. Debug can remain unconfigured. Direct Xcode builds must supply the same build-time options and inspect the final Info.plist/signing. Python 3 is required for the release/profile consistency check. The local staging preflight additionally restricts the API origin to staging; the Xcode consistency check accepts HTTPS origins, which must still be approved for their target environment. See [Flutter Android signing](https://docs.flutter.dev/deployment/android), [Firebase Google iOS](https://firebase.google.com/docs/auth/ios/google-signin/) and [Firebase generic OAuth callback](https://firebase.google.com/docs/auth/ios/openid-connect). Actual signed-device UAT remains mandatory.

Credential-free native CI is separate from live configuration: Android debug build and negative missing-key release task, then an ephemeral synthetic signing key for release compile; iOS release compilation without codesigning with synthetic public options and final callback plist check. No build artifact is uploaded or distributed. Real signing, Firebase registration and device testing are still required.

**Android toolchain:** use JDK 21 for the Gradle/lint runtime (CI sets Flutter's JDK explicitly via `flutter config --jdk-dir="$JAVA_HOME"`). The AGP lint JavaDoc parser called Java 21 `List.removeLast()` and crashed on JDK 17 during dependency release lint. Application Java/Kotlin compilation targets remain 17; do not disable release lint or signing validation. On a dedicated authorized build machine select JDK 21 and verify `flutter doctor -v` before building. See https://docs.gradle.org/current/userguide/compatibility.html and https://docs.oracle.com/en/java/javase/21/docs/api/java.base/java/util/List.html. The JDK 21 correction passed both original native runs and the final integrated-head retry.


**Native engineering closure (11 December 2026):** PR [#61](https://github.com/shabibmr/shehnat/pull/61) merged at `3d7416e605e24dfe90921bb1a9e405de031ca778` after all applicable workflows on integrated head `73ff8f117a53e81b6098293036e492185dc21849` succeeded: [Investor PR](https://github.com/shabibmr/shehnat/actions/runs/48638919078), [Investor push](https://github.com/shabibmr/shehnat/actions/runs/48638909468), [native PR retry](https://github.com/shabibmr/shehnat/actions/runs/48638919062). Both Investor runs: seven offline checks, 130 Flutter tests, clean analysis, successful web release. Android [job 149495581198](https://github.com/shabibmr/shehnat/actions/runs/48638919062/job/149495581198): Temurin 21, debug APK, missing-key rejection, normal release lint and 55.1 MB synthetic-key signed release APK. iOS [job 149495580149](https://github.com/shabibmr/shehnat/actions/runs/48638919062/job/149495580149): missing-options rejection, 24.4 MB unsigned release Runner.app, final built Info.plist bundle and both synthetic callback schemes asserted, no empty/unresolved scheme. All four prior corrected-head runs at `c67754a` passed (48638335705, 48638323543, 48638335753, 48638323459); integrated change was TASKS.md only, so no native push run was triggered. First integrated native attempt encountered Maven Central HTTP 429 and cancelled iOS; retry passed without code changes. Main was synchronized at `7301ca1` before merge. This supersedes intermediate pending CI notes. No actual Firebase registration/configuration, approved signing, independent artifact signer verification, physical device tests, browser multi-tab, independent security review or staging UAT accepted. No deployment, live migration, publishing or financial gate activation. Post-merge CI is tracked separately.
