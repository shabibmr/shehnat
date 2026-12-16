# Foundation integration contract — v1 engineering baseline

Verified at commit 2be56664f4a0f2bf6ded407395191ed63d938c0a by [CI 48630458269](https://github.com/shabibmr/shehnat/actions/runs/48630458269): analysis, tests, web release, Android debug APK, unsigned iOS simulator, enforced dependency resolution. Main subsequently synchronized to 02a25b4701f015ee7c919e80a5b0ef55d68fc6d9; fresh CI and PR merge still required. These interfaces may be used for parallel feature development; not a release authorization.

## Ownership and routing

Feature teams own their feature directories (domain/data/presentation; separate bloc/event/state files). Foundation owns app/router/config/core and dependency changes. Coordinate route registrations in app.dart. Protected placeholder routes: /overview, /listings, /shipments, /wallet. Navigation bottom bar below 840 logical pixels, rail above. initialLocation never overrides authorization. Default app locked; no fake users or dev token UI. No financial commands currently implemented.

## Session and API

Use one SessionLease and BrokerApiClient per identity generation. Revoke lease and invalidate transport before publishing replacement scope; never reactivate an old lease even for A-B-A. Mount DealBrokerApp with a new key per generation; changing repository without remount locks the old shell. 401 invalidates transport; authentication team must observe rejection and clear scope. Provider integration, secure storage and revocation propagation remain WS-02 responsibilities. No credentials persisted by foundation. API origin HTTPS only; read-only get accepts same-origin /api/v1 paths, rejects stale sessions and malformed responses. No invented endpoints, no automatic financial retries. Extend commands only with verified backend contracts and explicit idempotency and uncertainty handling. BrokerAccessRepository reads /api/v1/me/manager-profile; role/profile check is preliminary, not release authorization. Validate manager eligibility, ownership and account status with backend fixtures. Server remains authoritative.

## UI and build

Use shared shehnat_ui theme and explicit Material, widgets and Cupertino localization delegates. English/Arabic shell supports RTL; feature strings and translation review remain outstanding. Flutter 3.50.2, committed pubspec.lock, flutter pub get --enforce-lockfile, no-pub builds. Android and iOS scaffolds have distinct identifiers; release signing, Firebase configuration, manual device/browser UAT and staging deployment are outstanding. No deployment or financial gate activation by CI.

## Integration acceptance

Feature teams may build contract-based repositories and tests against these interfaces; do not treat placeholders as complete features. Coordinate shared changes, preserve concurrent tracker edits, and record implementation SHA, actual CI and remaining manual acceptance separately. No financial execution until authorized.
