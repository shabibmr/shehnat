# Investor app delivery backlog

Target: 15 December 2026. Priorities are proposed; actual acceptance requires staging UAT.

## P0 — Foundation and release
- [x] INV-01 Migrate Riverpod to flutter_bloc, feature-based clean architecture, separate event/state/bloc files, repository injection, preserve participation replay and regression coverage.
- [ ] INV-02 Firebase/Google sign-in, backend token verification, refresh, logout, account permissions and session recovery.
- [ ] INV-03 Investor CI and HTTPS staging deployment at /investor/; deep-link fallback.
- [ ] INV-04 Individual registration and persisted legal consent.
- [ ] INV-05 KYC form, document upload, scanner and submission.
- [ ] INV-06 KYC review status, returned/rejected handling and server-driven access.
- [ ] INV-07 Profile read/edit and verification status.
- [ ] INV-09 Participation hardening: approved disclosures, pinned consent, PostgreSQL and concurrent/replay tests; keep execution gate closed.
- [ ] INV-17 Responsive UI, accessibility, localization readiness and shared design tokens.
- [ ] INV-18 Staging integration, device builds, UAT and release acceptance.

## P1 — Functional completion
- [ ] INV-08 Dashboard summaries, discovery filters and search.
- [ ] INV-10 Portfolio progress, settlement statements and pagination.
- [ ] INV-11 Wallet statement pagination and filters.
- [ ] INV-12 Add funds workflow; approved payment mechanism required.
- [ ] INV-13 Bank accounts and withdrawal approval/history.
- [ ] INV-14 Notification inbox and delivery.
- [ ] INV-16 Isolated demo account flow; no real financial writes.

## P2 — Gated
- [ ] INV-15 Server-authorized equity and treasury views; approved rules required.

## Integration status
- PR #53 merged at ae40543 after all five fresh workflows passed on 9c518bb (Investor push/PR, backend adapter, backend integration and database validation). Main synchronization verified with zero behind; all 47 incoming commits preserved. INV-08 engineering and CI accepted; staging UAT remains open under release acceptance. Previous INV-08 pending-CI entries are historical. No live migrations or financial execution gates changed.
- PR #53: both Investor workflows passed at 54f920d; synchronized with main 5fe884f (47 incoming commits, no overlapping changed paths). All main backend and database changes preserved. Fresh CI on the integrated head is required before merge; INV-08 staging acceptance remains pending.
- INV-08 discovery now shares session-owned FinancialScope lifecycle and refreshes after confirmed contributions. Stable search controller preserves focus; errors retain filter criteria. Widget tests cover exact/partial dashboard totals, search and combined filters, retry, replacement session and confirmed-contribution refresh. Fresh CI required.
- PR #51 merged at e39a3d8, both Investor CI workflows passed; INV-07 code accepted, staging UAT remains pending.
- INV-08 dashboard wallet holds and portfolio page summaries, live discovery metadata, session-scoped filter BLoC and repository regressions implemented. Partial portfolio data explicitly labeled; widget tests and fresh CI pending.
- PR #51 synchronized main including migration 059. Verified migration 048 profile returns the same party.version used by migration 021 update command. Country names resolved through metadata; widget tests added for exact edits, stale version, denied permission and session replacement. Analyzer brace fixes committed; fresh CI required.
- PR #50 merged at 0420a9f; both latest Investor workflows passed, including widget/deep-link and durable-intent revocation tests. INV-06 code integration accepted; staging acceptance remains open. Earlier PR #50 pending entries are historical.
- INV-07 started on codex/investor-profile: profile reads, versioned display-name-only update, fail-closed conflict handling, session-bound BLoC and read-only identity details. Dedicated regression and CI acceptance pending.
- PR #50: initial access regression CI passed at 29dbd5b. Added actual GoRouter wallet deep-link, profile refresh, cached contribution revocation, session replacement and durable-intent revocation tests; provider cleanup avoids signing out a different identity. Fresh CI required before merge. INV-07 not started.
- INV-06 initial CI passed at c3f4274. Added concurrent refresh, stale identity, permission revocation, network failure and command deep-link regressions; contribution dispatch rechecks access after durable intent write. Backend investment permission is investment.create; withdrawal is customer/active/approved plus independent withdrawal gate, restrictions and verified bank, with no separate permission code. Add funds remains a non-executing placeholder; no invented funding permission or enabled gate. Fresh CI required.
- PR #49 merged at 05d4935; all five latest workflows passed (81 Flutter tests expected). INV-04/05 code integration accepted, including migration 058, atomic consent and recovered evidence. Keep delivery checkboxes open until live legal publication, scanner, migration and staging UAT acceptance. Prior PR #49 pending entries below are historical.
- INV-06 started on codex/investor-kyc-access: session-scoped access BLoC, account/party matching, fail-closed refresh, profile status and participation action checks. Wallet command-route verification guard added; exact wallet command permissions and broader route tests pending.
- PR #49: 79/81 Flutter tests passed at 3849e8a; both failures were ambiguous scrollable selection in KYC widget tests. Use target-specific ensureVisible without weakening assertions. Final CI and merge pending.
- PR #49: database and backend integration passed at 34a0e21; corrected nullable KYC snapshot access and added widget regressions for explicit evidence selection, returned/rejected state and unavailable consent. Fresh CI required before merge.
- PR #49: fixed recovery smoke fixture to use archived status, added pending/rejected scanner exclusions, restricted grant assertions and HTTP authorization tests; refresh rejects withdrawn recovered evidence. Latest integration CI required.
- PR #49: server-owned clean evidence metadata recovery (migration 058), explicit user selection and ownership smoke tests implemented; combined CI pending. No live migration performed.
- INV-04/05: synchronized main, fixed three CI analyzer findings, committed exact resolved file-selector lockfile; repository tests cover scanner receipt, upload bounds and mismatched submission receipt. Refresh drops cached evidence when application/version changes. Browser-restart evidence recovery requires a server-owned version-list contract or explicit re-upload; never persist raw identity documents locally. CI and staging acceptance pending.
- INV-05: KYC form, country selection, profile prefill, scanned evidence uploads, exact revision consent and atomic server submission implemented. New file-selector dependency lockfile, CI and live scanner/legal publication acceptance pending. INV-04 consent persistence wired into KYC; keep both tasks open until verified.
- INV-04: Registration duplicate-command guard and validation/identity-switch regression tests added. Current legal documents and server acceptance status are displayed in KYC; persistence must use the existing atomic KYC submission (INV-05). No legal text fabricated. INV-04 remains open until consent submission and acceptance verified.
- INV-04: Google-verified registration form and identity-bound submission implemented; consent, regression coverage and staging acceptance pending.
- PR #45 merged (8d63cd4); all eight CI workflows passed. INV-02 and INV-03 implementation accepted in CI, but keep both tasks open pending Firebase provisioning, live staging deployment and authentication acceptance. INV-04 started on codex/investor-registration.
- PR #45: synced latest main (716553e); added actual Nginx container routing checks and deployment preflight. Firebase staging environment metadata inaccessible via connector; live deployment and UAT remain blocked until settings verified.
- INV-03: Staging workflow builds Investor web from exact revision with Firebase configuration and locked dependencies; shared Nginx serves /investor/ with path-based routes, asset 404s and post-deploy checks. Live configuration and deployment remain pending.
- INV-02: Firebase lockfile committed; token freshness policy, definitive credential revocation and targeted regression tests added. Platform configuration runbook prepared; native builds, live Google sign-in, server-side revocation acceptance and INV-03 hosting remain pending.
- INV-02: Initial Firebase SDK adapter, Google login BLoC event and per-request fresh credentials implemented. External provider identity changes, cancellation and explicit backend registration eligibility handoff implemented; platform provisioning, registration form, tests and staging verification remain open.
- INV-01: Completed and merged via PR #38 (4749961). Riverpod exclusion, analyzer, tests, web build and all seven integration workflows passed. Staging UAT remains INV-18.
- INV-06: Main registration status read and returned/rejected guidance preserved using a page-scoped ReadBloc.
- INV-02: Firebase Google sign-in must validate customer identity with the backend, refresh ID tokens before the 15-minute server limit, and separate unregistered users from verified sessions.

## Implemented baseline (not release acceptance)
- [x] Shared shehnat_ui theme and GoRouter routes.
- [x] Live listing discovery and approved listing detail.
- [x] Participation amount/review/receipt UI, integer cents, persisted idempotency and unknown-result recovery.
- [x] Own portfolio and contribution read views.
- [x] Wallet balance, holds and recent transaction reads.
- [x] Backend registration, profile and KYC client methods; registration and KYC UI merged through PR #49.

See docs/api.md and ../../docs/investor-app/participation-audit.md. Financial execution stays disabled pending separate authorization. Previous test results are historical; rerun after migration.
