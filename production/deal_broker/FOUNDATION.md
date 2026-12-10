# Foundation integration contract

Feature teams own their feature directories (domain/data/presentation, separate bloc/event/state). Foundation owns app/router/config/core and dependency changes. No functional broker feature routes are published until their authorization is wired. Default application is deliberately locked; no fake users, no dev token UI, no financial mutations.

Authentication team supplies a session-bound SessionRepository, closes/invalidate old clients before publishing replacement scopes, and replaces the default locked access repository. Validate /api/v1/me/manager-profile role semantics with backend fixtures and account/eligibility checks; the preliminary adapter is not release authorization. Router guard is UI-only. Server checks remain authoritative. Do not reuse investor-specific role decisions. Extend API transport only with verified backend contracts, explicit idempotency for financial actions and generation fences. Current transport is read-only. API origin requires HTTPS. Native platform project generation/signing, dependency lock, full navigation, Firebase and staging acceptance remain open. English/Arabic shell translations are illustrative; feature localization requires review.

CI resolves dependencies, analyzes, tests and builds web without deployment. Native projects and builds not claimed. Coordinate feature route registration in app.dart with foundation owner.

Localization uses the material_ui Material delegate, Flutter widgets delegate and cupertino_ui Cupertino delegate. Keep imports explicit to prevent SDK migration ambiguity.

## Workspace route contract (provisional)
Protected placeholder routes: /overview, /listings, /shipments, /wallet. All remain behind the existing access guard. Feature owners replace placeholders in coordination with foundation; do not add unguarded routes. Navigation uses bottom bar below 840 logical pixels and rail above. Native projects adapted from Investor platform scaffolds; signing and Firebase configuration remain explicitly outstanding. CI 48609755900 passed before these changes.

## Session lifecycle contract
Use one SessionLease per identity generation and one BrokerApiClient per lease. Revoke lease and invalidate client before replacing scope; never reactivate an old lease for A-B-A. Mount DealBrokerApp with a new key for every generation. A repository replacement without remount locks the old shell permanently. A 401 invalidates the transport; authentication must observe rejection and clear the scope. The current contract does not implement Firebase, storage or financial retries. Exact lockfile recovered from CI 48609755900; enforced install and new code remain subject to fresh CI.

Native validation uses unsigned/debug Android APK and unsigned iOS simulator compilation, not deployment or release signing. App initialLocation is a routing input, never an authorization override; protected deep links require approved access. CI 48629637918 verified enforced lockfile resolution; new tests/build jobs pending.
