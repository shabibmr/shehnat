# SHEHNAT Deal Broker — 13-testing: Testing, security and release

Status: 0/12 accepted at branch creation. Base: a925bd20eb8a1facbf4803882fff325f503047d1 (feat/deal-broker-app). This is a parallel work package, not a second master backlog. [Canonical tracker](../../TASKS.md).

## Assigned tasks (implementation order)

- [ ] DBR-100 — Unit tests and BLoC tests
- [ ] DBR-101 — Widget and responsive layout tests
- [ ] DBR-102 — API integration and end-to-end tests
- [ ] DBR-103 — Authentication and session security
- [ ] DBR-104 — Ownership and cross-party access tests
- [ ] DBR-105 — Financial concurrency and idempotency
- [ ] DBR-106 — English/Arabic and accessibility testing
- [ ] DBR-107 — Staging deployment
- [ ] DBR-108 — iOS build, signing and distribution
- [ ] DBR-109 — Android build, signing and distribution
- [ ] DBR-110 — User acceptance testing
- [ ] DBR-111 — Production release and operational handover

## Dependencies and ownership

Begin test harness and synthetic fixtures immediately; integrated acceptance follows feature readiness, staging and owner approvals.

Own the feature module or test scope for this workstream under the Deal Broker app. Coordinate shared app/router/config/API changes through the integration branch; do not overwrite other workstreams. Begin independent work against stable contracts and synthetic fixtures; do not bypass dependencies for actual integration or acceptance. Base predates current main: synchronize with main via the integration branch and reverify CI before merging; do not merge directly into main.

## Applicable legacy requirements (cross-reference only)

- **DB-002 — Build and CI** → DBR-008,100–102. (P0; 15 Dec). Pin toolchain and lockfile; strict analysis, unit/widget tests, release web and native build checks.
- **DB-005 — Session security** → DBR-006,009,103. (P0; 15 Dec). Firebase Google login, token freshness, logout/revocation, account switching, secure cache and request isolation.
- **DB-014 — Onboarding acceptance** → DBR-102–104,110. (P0; 15 Dec). Synthetic new/existing users, evidence isolation, Admin review, role activation, return/reject/reopen and expired KYC.
- **DB-025 — Minimal listing acceptance** → DBR-102,104,110. (P0; 15 Dec). Multi-shipment save/reload/submit, blocked country/product, exposure races, isolation and return/resubmit.
- **DB-031 — Funding and lifecycle acceptance** → DBR-102,105,110. (P0; 31 Dec). Synthetic deposit/replay/timeout, insufficient funds, restrictions, funding concurrency and expiry; ledger reconciliation.
- **DB-036 — Wallet acceptance** → DBR-102,104–105. (P0; 31 Dec). Synthetic duplicate/retry, insufficient funds, hold/release, suspension and isolation; exact cents reconciliation.
- **DB-045 — Execution acceptance** → DBR-102,104–105,110. (P0; 31 Dec). Synthetic funded-to-sold journey, unauthorized step/wrong evidence, late status, plan revision, expenses and stage/financial gates.
- **DB-049 — Account settings and support** → DBR-017–018,099,103,106. (P1; 31 Dec). Profile, consent history, locale, accessibility, session/security actions and support; no sensitive logs.
- **DB-050 — Synthetic demo and staging** → DBR-107,110. (P0; 31 Dec). Isolated synthetic accounts/evidence, no production balances; staging storage/scanner, runtime permissions and deployed revision.
- **DB-051 — Release acceptance** → DBR-100–111. (P0; 31 Dec). Independent staging UAT with Admin/Investor, native builds/signing, HTTPS, device matrix, accessibility, regression, rollback and owner sign-off.

## Completion evidence

For each ID record PR/commit, CI runs, applicable unit/widget/API tests, negative authorization and error/retry cases; record unresolved backend, policy, signing and staging/device UAT separately. Preserve server-authoritative amounts and permissions, integer minor units, private evidence and idempotency where relevant. No production financial activation, live migration or deployment without authorization. Update only this checklist for assigned IDs; integration owner reconciles the canonical tracker upon accepted merge.

## Implementation checkpoint

DBR-100/101/103/106 partial: additional executable Flutter regression tests for revoked identity, 401 invalidation, redirect behavior, malformed responses, responsive layouts, RTL and basic semantics. DBR-102/104/105: integration and financial negative-case acceptance matrix authored; not executable end-to-end tests and not verified. DBR-107–111: release prerequisites, stop conditions and local build verification script authored; staging, signing, UAT and release remain pending. Existing CI retained. No other workstream merged, no deployment, no financial gate change. Acceptance boxes unchanged.

See [acceptance matrix](ACCEPTANCE_MATRIX.md). Full integrated compilation and test runs required after branch integration. No test execution claimed.

## Corrective checkpoint

TST-01–05/07/32 runner/check/report commands authored; TST-06/08–23/25–31/33–38 partial (regressions, existing backend/SQL suite orchestration, evidence matrix, runbook); TST-24 blocked on actual native secure storage/device verification. See expanded ACCEPTANCE_MATRIX.md for individual evidence requirements. No runtime test results claimed. No original task accepted. [skip ci].
