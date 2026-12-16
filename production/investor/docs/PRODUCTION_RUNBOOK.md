# Investor build and release runbook

| Environment | Entry point | Configuration |
|---|---|---|
| Development | `flutter run --dart-define=INVESTOR_ENVIRONMENT=development` | Debug only. The default API is localhost. A pasted credential is available only here. |
| Testing | `flutter run --dart-define=INVESTOR_ENVIRONMENT=testing …` or `python3 scripts/build_investor.py testing <platform>` | For local integration, supply a disposable API and test identity configuration. Release smoke compiles with fixed synthetic settings and stops before Firebase or API startup. |
| Staging | `python3 scripts/build_investor.py staging <platform> …` | Approved HTTPS origin and staging Firebase project. Staging web workflow reads `INVESTOR_API_ORIGIN` from the protected GitHub staging environment. |
| Production | `python3 scripts/build_investor.py production <platform> …` | An independently approved HTTPS origin and Firebase project, distinct from staging. Supply an explicit build number. |

## Configure and preflight

Use Python 3.11+ on Linux or macOS, Flutter 3.50.2 and the committed dependency lockfile. Run commands from `production/investor`. Copy the target and platform templates from [config](../config) into ignored `*.local.json` files or a protected CI temporary directory. Keep the API origin and Firebase project registry in trusted configuration independently of the platform build input. Use the approved canonical HTTPS origin without a path, port, query or fragment. Populate public Firebase API key, project ID, sender ID and the app ID registered for that platform. Keep private signing keys, service account credentials and database secrets outside Flutter configuration.

```sh
python3 scripts/build_investor.py staging web \
  --options config/web.local.json --targets config/targets.local.json --preflight-only
python3 scripts/build_investor.py staging web \
  --options config/web.local.json --targets config/targets.local.json
python3 scripts/build_investor.py production android \
  --options config/android.local.json --targets config/targets.local.json --build-number 123
python3 scripts/build_investor.py production ios \
  --options config/ios.local.json --targets config/targets.local.json --build-number 123
```

Use the build wrapper for web artifacts. Use a clean Git checkout of the accepted source. The wrapper validates platform and target settings before dependency resolution or compilation; native build phases also validate the actual encoded defines. The app checks compiled settings before opening a session. Offline preflight validates format and consistency. Staging UAT verifies Firebase registration, Google sign-in, OIDC routing, actual credentials and devices.

For the manual staging web workflow, configure the protected `INVESTOR_API_ORIGIN` to the approved staging URL and keep Firebase project, backend OIDC issuer and audience aligned. Web hosting must preserve `/investor/` path routing, direct link reloads and API separation. Existing staging deployment still requires actual browser jobs to pass against the exact main revision and uses the protected staging environment.

## Native signing

- Android currently uses `com.shehnat.shehnat_investor`. Supply an approved upload keystore through ignored `android/key.properties`. Use JDK 21 for Gradle. Match Firebase's app to the package and applicable signer fingerprints. The approved release target is a signed AAB. Verify its signer and test a build installed through the authorized distribution channel.
- iOS currently uses `com.shehnat.shehnatInvestor`. Register the app in the intended Firebase project, set the Google iOS client and bundle IDs, and populate the two callback schemes in ignored `ios/Flutter/InvestorFirebase.local.xcconfig`. A signed iOS artifact requires an authorized macOS host. Use the approved Xcode team, certificate and provisioning profile to export the IPA. Verify the built bundle ID, callback schemes and signing, then test a build on a physical device.
- CI Android signs a smoke APK with a disposable key and does not use the release keystore. CI iOS compiles an unsigned smoke app. A non-testing Android release requires the untracked `android/key.properties` file. Both smoke paths require configured release options. These checks provide compilation and enforcement evidence. See [Firebase setup](FIREBASE_CONFIGURATION.md) for callback details. Do not commit keystores, `key.properties`, or secret xcconfig files.

## Artifact record and deployment gates

Retain the web directory (`build/web`), Android AAB or iOS IPA together with the generated `build/investor-manifests/investor-<environment>-<platform>-<version>+<build>-<commit>.json`. The manifest records source SHA, version, Flutter and Dart versions, and SHA-256 per output file. Verify file hashes against the published artifact, and record the verified signing identity, workflow/job and exact deployed revision separately.

Before any authorized deployment, reconcile the [migration manifest](MIGRATION_MANIFEST.md) with operator-verified applied history, backup/restore evidence, restricted runtime and worker identities. Record exact browser evidence, signed-device checks, staging UAT and release decisions in [release acceptance](RELEASE_ACCEPTANCE.md). Financial activation or enforced release exclusions require separately recorded approval.
