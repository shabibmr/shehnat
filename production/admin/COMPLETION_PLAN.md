# SHEHNAT Admin App — Completion & Deployment Plan

**Prepared:** 2026-12-12  
**Audit baseline:** `f761cef1be17684eac7d3b8e3f89b57e5d082540` (main)  
**Status:** Group 01 engineering complete (8/8); exact accepted revision `7622786`; Group 02 next. See [evidence matrix](docs/GROUP-01-RECONCILIATION.md) and closure below.  
**Scope:** production/admin, required shared backend/database contracts, staging and cross-app acceptance.

## Objective

Deploy a secure restricted staging Admin for synthetic-data testing, complete outstanding functional development and obtain final business acceptance. Continue from current main; do not merge historical branches merely because their Git ancestry diverges.

The [Admin task tracker](TASKS.md) remains canonical for ADM-001–102; the [root tracker](../../TASKS.md) remains canonical for backend and platform residuals. This plan supplements, not replaces, those registers. Work packages include verification, implementation, operator actions and policy dependencies; they are not all new features.

## Baseline and blockers

- Original Admin tracker: 102 tasks, 47 checked, 55 open at audit. Existing implementation is ahead of historical checkbox counts.
- Audited main passed Admin build/typecheck/unit tests, API generation, PostgreSQL 18 integration, backend integration, database validation, adapter tests and staging security script tests.
- Browser jobs were deferred/skipped on the audited revision: [Admin build](https://github.com/shabibmr/shehnat/actions/runs/48991593709), [PG18 integration](https://github.com/shabibmr/shehnat/actions/runs/48991593567). Staging requires successful real-stack, Admin and Investor browser jobs on the exact main SHA. Manually dispatch the [integration workflow](https://github.com/shabibmr/shehnat/actions/workflows/production-admin-integration.yml) after selecting the deployment revision. Skipped jobs never count as acceptance.
- Staging environment, applied migration receipts, Firebase/MFA, real scanner and authenticated UAT require live verification. Historical migration checkpoints do not establish current applied history.
- Branch reconciliation: 12 direct ancestry merges, 8 alternate-history merged PRs, 1 superseded branch (#79 via #84). Across nine divergent branches: 85 branch-file pairs, 32 identical, 53 differing, none missing; eight merged PR heads matched branch tips. Targeted semantic review found no missing branch-specific implementation requiring a merge. Not exhaustive behavioural verification of all differing files; no fresh tests or deletions were performed. Preserve branch SHAs before separately authorized cleanup.
- Financial gates remain closed. Policy-independent engineering and restricted synthetic testing may continue; no financial activation is authorized.

## Execution model

Groups 01 and 02 can run in parallel, then Group 03 establishes restricted staging. Groups 04–09 can proceed in parallel once the engineering baseline and shared contracts/migration reservations are coordinated; their live acceptance depends on staging. Group 10 integrates in-scope workstreams and completes release acceptance. Dependencies between listings, configuration, Treasury and operations must be coordinated before shared financial or database changes. Branch names are proposed, not created.

## Group 01 — Engineering reconciliation

**Priority:** P0  
**Proposed branch / target:** `fix/admin-engineering-closure`  
**Dependencies:** None; synchronize with current main.  
**Related original tasks:** ADM-006, 010–012; all 102 tracker rows

| ID | Status | Work package |
| --- | --- | --- |
| ENG-01 | Verified | Reconcile all 102 ADM tasks against current code and acceptance evidence. |
| ENG-02 | Verified | Update completed, partial and pending classifications while retaining historical evidence. |
| ENG-03 | Verified | Verify Admin API contracts, generated types and mandatory schema drift checks. |
| ENG-04 | Verified | Identify missing unit and component tests. |
| ENG-05 | Verified | Execute deferred Admin, Investor and real-stack browser tests on the exact release revision. |
| ENG-06 | Verified | Fix identified regressions and add focused tests. |
| ENG-07 | Verified | Verify dependency security and record unresolved findings. |
| ENG-08 | Verified | Record branch reconciliation and 21 historical commit/PR references; exact final deleted-ref tips are not independently recoverable. |

## Group 02 — Staging infrastructure and security

**Priority:** P0  
**Proposed branch / target:** `fix/admin-staging-readiness`  
**Dependencies:** Parallel with Group 01; operator access needed for live checks.  
**Related original tasks:** ADM-017, 019, 089, 090; BE-26-R2; SEC-004/010

| ID | Status | Work package |
| --- | --- | --- |
| STG-01 | Implemented — live evidence pending | Verify VPS, Docker/Compose configuration and deployment environment settings. |
| STG-02 | Blocked — bootstrap and operator receipts | Reconcile actual Supabase migration history, full filenames, checksums and applied receipts against main. |
| STG-03 | Implemented — disposable CI pending | Prepare and validate outstanding append-only migrations; test fresh and upgrade paths. |
| STG-04 | Blocked — legacy funding grant | Verify restricted runtime database permissions, grants and privileged-operation denials. |
| STG-05 | Implemented — strict gate and browser evidence pending | Verify TLS, CSP, reverse proxy and same-origin routing. |
| STG-06 | Blocked — provider/billing approval | Configure Firebase Identity Platform with operator approval. |
| STG-07 | Blocked — provider, enrollment and recovery evidence | Enable and verify staff TOTP MFA, safe enrollment and recovery. |
| STG-08 | Implemented — real token and revocation evidence pending | Verify real Firebase token refresh, expiry and session invalidation. |
| STG-09 | Implemented — live scanner and authenticated UAT pending | Verify encrypted document storage and live ClamAV clean/EICAR rejection and fail-closed behaviour. |
| STG-10 | Prepared — authorized synthetic provisioning pending | Prepare isolated synthetic staff and business data; never use real funds or customer data. |

## Group 03 — Initial test deployment

**Priority:** P0  
**Proposed branch / target:** `main / staging deployment workflow`  
**Dependencies:** Groups 01 and 02; separate authorization for staging changes.  
**Related original tasks:** ADM-006, 017, 089, 090, 100

| ID | Status | Work package |
| --- | --- | --- |
| DEP-01 | Open | Verify exact main revision passes all release gates, including real-stack, Admin and Investor browser jobs. |
| DEP-02 | Open | Back up staging database and evidence storage; verify encryption-key backup and recovery readiness. |
| DEP-03 | Open | Apply reviewed outstanding migrations using a separate authorized migration operator. |
| DEP-04 | Open | Deploy backend and Admin via existing staging workflow, including required shared Investor build. |
| DEP-05 | Open | Provision synthetic staff and test accounts through audited procedures. |
| DEP-06 | Open | Execute deployed health, readiness, security and scanner checks. |
| DEP-07 | Open | Verify core registration, KYC and approval workflows with synthetic users. |
| DEP-08 | Open | Verify rollback procedure and record compatible release and schema constraints. |

## Group 04 — IAM, KYC and compliance

**Priority:** P1  
**Proposed branch / target:** `feat/admin-iam-compliance-completion`  
**Dependencies:** Group 01; live checks after Group 03; approved compliance policies.  
**Related original tasks:** ADM-017, 019–021, 037–040, 048, 075

| ID | Status | Work package |
| --- | --- | --- |
| IAM-01 | Scoped engineering verified on prior PR #100 candidate; live/operator open | Complete staff enrollment verification. |
| IAM-02 | Scoped engineering verified; Treasury race/operator acceptance open | Verify staff role assignment and revocation. |
| IAM-03 | Scoped engineering verified on prior PR #100 candidate; record-level/live residuals open | Verify server-side permission boundaries for every staff role. |
| IAM-04 | Blocked — written policy/provider approval | Complete compliance-check validity handling against approved policy. |
| IAM-05 | Blocked — written policy/provider approval | Integrate approved AML and sanctions screening; distinguish manual attestations from provider results. |
| IAM-06 | Blocked — written policy/provider approval | Complete trading verification requirements against approved evidence policy. |
| IAM-07 | Scoped backend/component engineering verified; browser/live evidence open | Validate KYC documents, secure preview and review history. |
| IAM-08 | Scoped HTTP lifecycle engineering verified; cross-app browser/staging open | Verify Return, Reject, Resubmit and owner-only Reopen workflows. |

## Group 05 — Listing and Deal Broker management

**Priority:** P1  
**Proposed branch / target:** `feat/admin-listing-completion`  
**Dependencies:** Group 01; coordinate Broker client, financial policy and Groups 06–08.  
**Related original tasks:** ADM-049, 055, 056, 058, 059, 064, 066

| ID | Status | Work package |
| --- | --- | --- |
| LST-01 | Open | Complete revised terms workflow using immutable versioned offers. |
| LST-02 | Open | Implement Deal Broker acceptance and rejection/decline of revised terms across apps. |
| LST-03 | Open | Implement actual buyer verification and authoritative evidence. |
| LST-04 | Open | Implement actual supplier verification and authoritative evidence. |
| LST-05 | Open | Complete Broker suspension and reactivation policy and controls. |
| LST-06 | Open | Verify exposure limit lifecycle, owner override and history. |
| LST-07 | Open | Complete Shareholder resale approval with approved market-price and eligibility rules; keep execution gated. |
| LST-08 | Open | Verify listing approval, rejection and resubmission. |
| LST-09 | Open | Validate Shareholder eligibility and deposit waiver using approved rules and synthetic fixtures. |

## Group 06 — Configuration and workflow management

**Priority:** P1  
**Proposed branch / target:** `feat/admin-configuration-completion`  
**Dependencies:** Group 01; coordinate schema/contracts; approved financial policies for activation.  
**Related original tasks:** ADM-065, 072, 073

| ID | Status | Work package |
| --- | --- | --- |
| CFG-01 | Open | Implement financial rule version proposal. |
| CFG-02 | Open | Implement independent financial rule approval and separation of duties. |
| CFG-03 | Open | Implement effective-date and version management without mutating historical rules. |
| CFG-04 | Open | Implement workflow template editor. |
| CFG-05 | Open | Implement controlled workflow template publication. |
| CFG-06 | Open | Implement shipment Step template editor. |
| CFG-07 | Open | Implement Step template publication and versioning. |
| CFG-08 | Open | Verify immutability and configuration audit history. |

## Group 07 — Treasury and financial management

**Priority:** P1  
**Proposed branch / target:** `feat/admin-treasury-completion`  
**Dependencies:** Group 01; coordinate Groups 05, 06 and 08; policy approval for execution.  
**Related original tasks:** ADM-076–081; related backend residuals

| ID | Status | Work package |
| --- | --- | --- |
| TRS-01 | Open | Verify overdue funding workflow. |
| TRS-02 | Open | Verify Treasury maker-checker controls and replay-safe execution. |
| TRS-03 | Open | Complete certified Treasury balance reconciliation. |
| TRS-04 | Open | Complete Reserve fund reconciliation. |
| TRS-05 | Open | Verify outstanding capital and exposure calculations using exact cents. |
| TRS-06 | Open | Complete withdrawal approval acceptance, including authority thresholds. |
| TRS-07 | Open | Verify cancellation and original-source refunds and exact reversal receipts. |
| TRS-08 | Open | Implement independent settlement review with requester/approver separation and return reasons. |
| TRS-09 | Open | Verify profit distribution and financial closure against approved rule versions. |
| TRS-10 | Open | Verify ledger integrity, concurrency and duplicate transaction prevention. |

## Group 08 — Shipment operations

**Priority:** P1  
**Proposed branch / target:** `feat/admin-operations-completion`  
**Dependencies:** Group 01; coordinate Groups 05 and 07; policy approval for financial resolution.  
**Related original tasks:** ADM-082, 083, 085, 086

| ID | Status | Work package |
| --- | --- | --- |
| OPS-01 | Open | Verify Step assignments and state transitions. |
| OPS-02 | Open | Complete authorized document upload and evidence selection. |
| OPS-03 | Open | Verify Step skip approval. |
| OPS-04 | Open | Verify all nine shipment amendment types. |
| OPS-05 | Open | Validate independent amendment approvals, including finance review for cost changes. |
| OPS-06 | Open | Verify unplanned expense and overrun workflows without redundant approvals. |
| OPS-07 | Open | Complete write-off approval and resolution subject to approved policy and gates. |
| OPS-08 | Open | Complete resale approval and resolution subject to approved policy and gates. |
| OPS-09 | Open | Verify global overdue shipment dashboard against effective schedules. |
| OPS-10 | Open | Verify operational timeline and reporting accuracy. |

## Group 09 — Audit, notifications and design

**Priority:** P1  
**Proposed branch / target:** `feat/admin-quality-completion`  
**Dependencies:** Group 01; staging verification after Group 03.  
**Related original tasks:** ADM-087, 088, 092, 093, 098, 099

| ID | Status | Work package |
| --- | --- | --- |
| QLT-01 | Open | Complete audit search and export acceptance, including approved scope and privacy bounds. |
| QLT-02 | Open | Complete approved notification event coverage. |
| QLT-03 | Open | Verify notification recipient isolation and durable read marking. |
| QLT-04 | Open | Review all screens against authoritative design system and rendered references. |
| QLT-05 | Open | Standardize loading, empty and error states. |
| QLT-06 | Open | Verify accessibility: keyboard, screen reader and contrast. |
| QLT-07 | Open | Verify Chrome, Safari, Firefox and Edge. |
| QLT-08 | Open | Implement Arabic localization and RTL support (deferrable). |
| QLT-09 | Open | Implement saved filters, keyboard shortcuts and bulk actions (deferrable). |

## Group 10 — Final integration and release acceptance

**Priority:** P0  
**Proposed branch / target:** `main / coordinated integration`  
**Dependencies:** Group 03 and all in-scope Groups 04–09; approved policies and live acceptance.  
**Related original tasks:** ADM-095, 097, 100, 101; ADM-102 remains separately tracked

| ID | Status | Work package |
| --- | --- | --- |
| REL-01 | Open | Integrate completed workstreams without reverting accepted code. |
| REL-02 | Open | Regenerate and validate exact API contracts. |
| REL-03 | Open | Execute consolidated unit, component and integration tests. |
| REL-04 | Open | Execute complete database fresh-install and upgrade tests with migration checksum verification. |
| REL-05 | Open | Execute complete browser acceptance on exact final main revision. |
| REL-06 | Open | Execute staging end-to-end UAT and record signed acceptance. |
| REL-07 | Open | Verify cross-app Investor and Deal Broker workflows. |
| REL-08 | Open | Complete security and financial integrity audit, including closed-gate assertions. |
| REL-09 | Open | Update canonical task trackers and acceptance matrix with evidence and residuals. |
| REL-10 | Open | Complete deployment and rollback documentation. |
| REL-11 | Open | Obtain business, financial, compliance and Sharia sign-off before applicable production activation. |

## Business and operator decisions

| Decision / dependency | Affected work |
| --- | --- |
| Approved compliance validity period (24 hours is a proposal, not an approved rule) | ADM-037 / IAM-04 |
| AML/sanctions provider, policy and evidence standard | ADM-038 / IAM-05 |
| Trading verification evidence policy | ADM-048 / IAM-06 |
| Shareholder, Reserve fund, stand-in and related financial rules; Sharia review | ADM-065 / LST, CFG, TRS, OPS |
| Settlement, resale and write-off policy, maker-checker roles and approval limits | TRS-08/09, LST-07, OPS-07/08 |
| Broker lifecycle, audit export bounds and notification event policies | LST-05, QLT-01/02 |
| Authorized staging access, credentials, Firebase billing/Identity Platform, migration operator and backup/rollback ownership | STG and DEP |

No unapproved policy values may be hardcoded or enabled. Keep gated commands disabled or explicitly unavailable until approvals and verification exist. Never use real money or customer records in staging. Never place secrets in GitHub files or logs.

## Development and verification rules

1. Synchronize each workstream with current main; avoid merging stale branches. Coordinate shared API and migration reservations centrally.
2. Preserve existing code, audit history, immutable financial records and original task identities. Never edit or renumber applied migrations. Validate inventory, fresh installation, upgrades, exact ledger amounts, restricted runtime and concurrency.
3. Use `[skip ci]` for intermediate documentation/implementation commits where appropriate; skipped CI is not passed CI. Run consolidated applicable CI at workstream acceptance and verify the exact main revision before release. Never weaken browser, contract, security or financial checks.
4. Regenerate API types from actual backend OpenAPI output; never hand-edit declarations to hide drift.
5. For each work package, record owner, status (Open / In progress / Implemented / Verified / Blocked / Deferred), commit/PR, test evidence, residuals and policy/operator dependencies. Update canonical trackers only when actual scope and acceptance criteria are satisfied.
6. Preserve maker-checker separation, exact integer cents, immutable versions, idempotency, evidence privacy, auditability, authorization and session isolation. Keep production financial gates closed until explicit sign-off.
7. Live migrations, deployment, provider configuration, branch deletion, financial activation and production actions require separate authorization; this document is a plan only.

## Milestone acceptance

- **Engineering baseline:** task-level reconciliation and exact-revision automated checks; no unexplained failures or skipped required browser jobs.
- **Restricted staging:** verified infrastructure and migration receipts, backups, exact-revision release gate, synthetic identities, live scanner and smoke tests; financial gates closed.
- **Full Admin UAT:** role-based positive and negative scenarios, Investor/Broker integration, accessibility and cross-browser evidence, required policy approvals, signed acceptance and documented residuals.
- **Production:** separate release approval, financial/Sharia and compliance sign-off, compatible migration/rollback plan, no unresolved release-blocking defects.

## Work package allocation

| Group | Packages |
| --- | ---: |
| 01 — Engineering reconciliation | 8 |
| 02 — Staging infrastructure and security | 10 |
| 03 — Initial test deployment | 8 |
| 04 — IAM, KYC and compliance | 8 |
| 05 — Listing and Deal Broker management | 9 |
| 06 — Configuration and workflow management | 8 |
| 07 — Treasury and financial management | 10 |
| 08 — Shipment operations | 10 |
| 09 — Audit, notifications and design | 9 |
| 10 — Final integration and release acceptance | 11 |
| **Total** | **91** |

Arabic/RTL and productivity enhancements can be explicitly deferred. ADM-102 (React stack review) remains a separate original tracker decision; this plan does not authorize a stack migration. The prior conversational 90-task display was a counting error; the ten workstreams contain 91 packages.

**Recommended first action:** execute Groups 01 and 02 in parallel, followed by restricted staging deployment once its gates are satisfied.


## Group 01 reconciliation checkpoint — 2026-12-12

ENG-01/02/08 verified for reconciliation and historical SHA register only. ADM tracker now 54 checked / 48 open. ENG-03/04 in progress; ENG-05/06/07 open. See [full matrix and CI limitations](docs/GROUP-01-RECONCILIATION.md). No fresh execution, release acceptance, staging changes or branch deletion.


## Group 01 contract and regression checkpoint

ENG-03/04/06 in progress. [Contract-gap and regression audit](docs/GROUP-01-CONTRACT-AND-TEST-AUDIT.md) identifies six registered shared shipment operations without explicit success schemas; separately tracks the gaps without weakening the accepted baseline. Corrective Admin source and regression tests authored for effective amended Steps, skipped predecessors/takeover, current operations capability and plan revision, execution receipts, and amendment/incident receipt consistency. No test execution or generated schema changes in this checkpoint. Remaining producer contracts, actual API generation, rendered/browser acceptance and dependency review are open.


## Group 01 shared shipment contracts — candidate

ENG-03: six producer success-response contracts authored on the engineering-closure branch; zero known gaps in the enumerated shared scope required by inventory. ENG-04/06: added 16 serializer fixtures, explicit 200/201 inventory assertions and real restricted-runtime projection/replay regressions. Generated declarations must be recovered from actual locked generator output; strict drift gate remains in place. Candidate is not accepted and must not merge before generation, typecheck and applicable CI pass. Legacy raw execution cost numbers are preserved for consumer compatibility; exact snapshot cents remain strings. No financial, SQL, environment or deployment changes.


## Group 01 generated-contract and CI checkpoint

Candidate `6ea257d740084a86a754b19b778acb47483aba62` completed nine of ten PR workflows successfully. Admin build/typecheck and 129/129 unit tests passed (48996442812); backend integration (48996442774), PostgreSQL 18 integration (48996442809), database validation (48996442833), Investor validation (48996442825), calculator (48996442792), adapter tests (48996442836), staging security scripts (48996442861), and backend dependency evidence (48996442900) passed. The dependency run includes actual registry advisory verification and immutable container/workflow checks; Admin-specific dependency advisory review remains separate. Contract run 48996442828 passed generation, reproducibility and all contract tests including the 16 shipment serializer fixtures; inventory: 129/129 scoped operations contracted, six of six new shared operations, zero known gaps. It failed only the required tracked declaration diff. The generated artifact ID 16625971626 is retained; the actual runner's six-hunk git diff was applied verbatim to the original declaration blob with every context/deletion line and hunk size checked. New Git blob `cf6a8bf44cf8dbc27b7a91b431837b10cea952be` matches the runner diff's generated blob prefix `cf6a8bf`. No manual schema edits or gate changes. Fresh PR CI must verify byte equality and generated-type compatibility. Browser acceptance on the exact final main SHA is still pending; ENG-03/04/06 remain in progress, ENG-05/07 remain open. No deployment or live gate activation.


## Group 01 further regression and security iteration

ENG-03 verified on candidate `ee0e5f947501a6bcecfffa36cb6f9476cf949500`: [contract workflow 48997686521](https://github.com/shabibmr/shehnat/actions/runs/48997686521) passed deterministic generation, exact tracked declaration diff, all scoped 129/129 success contracts, serializer fixtures and generated-type typecheck. Backend integration, PG18 restricted runtime, database validation and Admin build also passed on this revision. Browser jobs were deferred, not passed. ENG-04/06: further corrective source changes use current effective-plan requirements (including newly added Steps), fail closed for mismatched plan revisions/requirements, retain original optional evidence and use the same permission/version/evidence confirmation guard for UI and mutation. Added five rendered action-control tests and two focused unit cases. ENG-07: add actual registry advisory check for both runtime and full locked Admin dependency graph using the existing strict audit parser; no auto-fixes or dependency changes. New changes require fresh CI. Exact-final-main browser acceptance remains open, as do dedicated live browser scenarios and staging UAT. Prior scope's raw execution numeric cost limitation remains unchanged.


## Dependency remediation checkpoint — ENG-07

Admin CI [48998148185](https://github.com/shabibmr/shehnat/actions/runs/48998148185) on `5c04094fe7946681f52c17d40950c4626a5b176b` passed typecheck, build and 136/136 unit/component tests (38 files). The new registry advisory check correctly failed: runtime 4 high package entries (firebase, @firebase/firestore, @firebase/firestore-compat, @grpc/grpc-js); full graph 7 entries (4 high, 1 moderate @vitest/mocker, 2 critical vitest/tinypool). Registry's recommended fixes are firebase 13.5.0 and vitest 5.1.2, both major updates requiring compatibility tests. No claim of seven independent CVEs or exploitation in the deployed Admin; these are advisory-affected dependency entries. A temporary PR-only generation step requests the two exact versions from the npm registry with lifecycle scripts disabled, prints the complete actual package/lockfile diff and deliberately preserves the tracked-file gate. Remove this temporary step after applying the actual generator diff; do not merge while it exists. No forced audit fix, manual lockfile fabrication, audit suppression, or changes to financial controls. Fresh full audit, actual generation, typecheck and all applicable tests must pass before merge. ENG-07 remains in progress and release-blocking.


## Dependency lockfile remediation — candidate

The npm registry successfully generated the exact Firebase 13.5.0 and Vitest 5.1.2 dependency manifest and lockfile in [Admin run 48998356957](https://github.com/shabibmr/shehnat/actions/runs/48998356957). The deliberately strict tracked-file gate failed because those generated changes were not yet checked in. Reconstructed both generated files directly from the runner's full-index git diff; verified every hunk and both complete Git blob identities (manifest `fdb06b63de4721399c5daeef02eea05112ff7ab3`, lockfile `fc62a0ff0d5af4b32422e3fdb22a24819ad6df8b`). Removed temporary PR-only generation step. No audit suppression or manual dependency fabrication. New candidate must pass locked install, typecheck, full test suite, runtime/full advisory audit, API drift and all applicable CI before merge. Exact-main browser acceptance remains outstanding.


## Dependency acceptance and browser scheduling checkpoint

All eleven workflows passed on candidate `0d9fa96eba71e425b2f0dde5ab01e93116cbc5a4`, including [Admin build and registry audit](https://github.com/shabibmr/shehnat/actions/runs/48998696714), [strict contracts](https://github.com/shabibmr/shehnat/actions/runs/48998696713), [dependency reproducibility](https://github.com/shabibmr/shehnat/actions/runs/48998696721), restricted PG18 and backend integration. Admin runtime and full advisory counts are both zero; 136/136 unit/component tests (38 files), typecheck and production build passed after the locked Firebase 13.5.0/Vitest 5.1.2 upgrade. ENG-07 verified for the audited locked graphs and pinned build references, not a guarantee against unknown vulnerabilities. Added explicit opt-in `Browser-Acceptance: required` main commit trailer and policy unit test. Normal ten-merge batching remains unchanged, manual dispatch still works, PRs still defer, and the exact-main release gate still requires all three actually successful browser jobs. This schedules additional acceptance, never waives it. ENG-04/05/06 remain open for additional browser verification; final merge should use the explicit trailer. No staging deployment, financial gate or migration changes.


## Group 01 — engineering closure (2026-12-12)

**8/8 scoped work packages verified** at integrated Admin engineering baseline `7622786e407d5bf2605f642b11d7cb3df569e290` (PR #97, following PR #92). [Exact-main acceptance run 49009193645](https://github.com/shabibmr/shehnat/actions/runs/49009193645) completed successfully: real stack 17/17 (both previously failing listing tests now passed, including original financial assertions); synthetic Admin Playwright 8/8 (four new amended-Step cases passed); Investor browser contribution locking passed; restricted PG18 and browser-policy jobs passed. [Admin build 49009193522](https://github.com/shabibmr/shehnat/actions/runs/49009193522) and [strict API contracts 49009193632](https://github.com/shabibmr/shehnat/actions/runs/49009193632) passed. Prior exact candidate evidence: 136/136 Admin unit/component tests, 129/129 scoped response contracts, deterministic generated declaration equality, 16 serializer fixtures, reproducible installs and container builds, zero reported Admin runtime/full and backend runtime advisory entries. Scope is engineering reconciliation and focused regression acceptance; not exhaustive testing of every business flow or live policy approval.

ADM-006, ADM-010 and ADM-011 meet their stated local integration, scoped API generation and main review regression engineering requirements. Tracker moves from 54/102 to 57/102 checked; 45 remain open. No staging UAT or cross-browser production acceptance inferred. ENG-08 register: ten ancestry-only archived IDs resolve as ancestors of main, eleven other IDs match historical PR heads. Exact last position of deleted refs cannot independently be reconstructed from current refs; the register is commit/PR evidence, not proof of final deleted branch tips.

**Release caveat:** main has advanced to `a06fdf91749df32a6518dd8eb0b564cb13cc2bbc` through subsequent Investor authentication changes (seven Investor files compared to accepted SHA). Current-main restricted PG18 and Investor validation passed, but browser jobs were deferred at the newer revision. This documentation-only closure records historical exact-SHA engineering acceptance, not release acceptance of the newer main. Before Group 03 test deployment, select the exact release SHA and run all three required browser jobs; no gate relaxation. No staging deployment, migration, production credentials, policy approval or financial activation. Continue Group 02 staging infrastructure/security; residual role/action, live Firebase, cross-browser, financial and business acceptance stay with Groups 02–10.

Group 04 candidate statuses are scoped to PR #100; see `workstreams/iam-compliance-completion/TASKS.md`. They are not merged or staging acceptance; 57/102 canonical count unchanged. Revised root CI policy supersedes historical skip-CI instructions.

Group 04 prior IAM-02/07 targeted regression checks passed on `773a020d4b098e56ea86e6ce63162749c103ccd0`; next candidate operator CLI reconciliation and IAM-08 lifecycle regressions await fresh engineering evidence. No staging UAT, release acceptance or policy closure.

Group 04 operator/lifecycle scope passed on `cc46d1ab2b101edc62d35a1bdf772be0a3f32f81`. Final synchronized PR acceptance outstanding; no new canonical task closure, live acceptance or policy changes.


## Group 02 — STG-01 engineering checkpoint
Baseline `f8440d2727b7d5c5c91d07f505cf2d33914dc37e`. Effective Compose configuration validation added before any build or container change: pinned loopback web port, no backend/scanner publication, restricted staging identity and verified TLS, runtime markers, named evidence/signature volume isolation, matching Firebase build/runtime settings, backend readiness and container privilege checks. Pure JavaScript logic exercised with 1 accepted configuration and 14 rejected mutations; Node unit and actual Compose rendering tests authored, consolidated CI pending. Host-side Node.js is now a prerequisite; verify version and availability before deployment. Dedicated VPS/SSH/host isolation and actual runtime settings remain unverified. STG-01 is implemented, not live-verified; STG-02–10 remain open. No live changes, migrations, deployment, provider configuration, financial activation or tracker checkbox closure.


## Group 02 — STG-02 read-only history checkpoint
2026-12-12 19:30:38.870027+00: staging PG17.12, 51 receipts. 39/39 numbered SQL receipts through 039 exactly match the baseline repository blob identities; 116 repository migration files, 76 unmatched after 039, 1 nonidentical PG17 bootstrap (000), 11 seed/operator receipts not yet independently reconciled. The current UUIDv7 compatibility function exists with security invoker and pinned search_path; this does not establish exact migration identity. See [migration evidence](docs/GROUP-02-MIGRATION-HISTORY.md) and full checksum inventory. Planner must refuse the missing earlier 000 identity; no fabricated receipt, replay, rename, gap bypass, migration, deployment or financial activation. STG-02 and BE-26-R2 remain blocked; canonical ADM count stays 57/102.


## Group 02 — STG-03 synthetic upgrade checkpoint
Added a dedicated PG17/18 disposable-only upgrade CI job, pinned to main `f8440d2727b7d5c5c91d07f505cf2d33914dc37e`: exactly 40 repository files (000–039), all seven reference seeds, a synthetic posted journal with 9,007,199,254,740,993 cents, then the 76 later files, retaining both 052 identities. Assertions check historical journal/entry and wallet fingerprint, exact cents and closed financial gates before and after upgrade. Existing fresh-install, rollback, restore and later upgrade checks are preserved. No new or edited migration SQL. This is a repository-baseline simulation, not a reconstruction of actual staging operator/bootstrap effects; STG-02 remains blocked. Tests authored; consolidated PostgreSQL CI not yet executed.


## Group 02 — STG-04 restricted runtime checkpoint
Read-only catalog verification of the known staging project on 2026-12-12: `shehnat_api` is LOGIN with four reachable roles (itself and onboarding, staff-review, trade). Safe role attributes, nonownership, direct financial writes denied, raw ledger posting denied and both sensitive column reads denied (21 present protected relations; later schemas not covered). **FAIL**: the runtime inherits EXECUTE on legacy `fund_listing(uuid,uuid,text,bigint,text)` through `shehnat_api_trade`; the ACL contains owner, trade and funding-command roles, not a direct login grant. Both funding flags are explicitly false. anon/authenticated have no public relation access, CREATE or executable SECURITY DEFINER functions in the observed schema. Migration 066 already revokes raw funding from PUBLIC, trade and funding roles and introduces reviewed wrapper commands. Do not edit historical 038 or apply 066 out of order. Added synthetic 039-upgrade membership and actual SQL permission-denial regressions to verify the existing fix; also refined historical seed/inventory pinning and stable journal fingerprint. CI pending. Actual restricted-login TLS and post-upgrade catalog/operation acceptance remain open. No live privilege change or financial operation was attempted.


## Group 02 — STG-05–10 acceptance preparation
STG-05 adds same-origin redirect regression and an opt-in strict HTTPS/HSTS/enforced-CSP gate; the baseline CSP still needs reviewed provider/browser allowlists and actual proxy evidence. STG-06/07 remain blocked on approved staging Identity Platform billing/configuration, TOTP enrollment and audited recovery. STG-08 adds read-only genuine fresh/stale/expired token acceptance with same-identity safeguards and negative unit cases; live browser refresh and session invalidation remain unverified (provider revocation alone is not immediate for a still-valid JWT). STG-09 strengthens the scanner smoke with private mount metadata, file permissions, tamper and wrong-key rejection; real ClamAV and authenticated upload remain pending. STG-10 documents isolated synthetic cases and audit-preserving cleanup, with no live seeding. See [operator rollout](../staging/STAGING_ROLLOUT.md). No migration, deployment, provider change, financial activation or user provisioning performed. All ten STG work packages reviewed in order; none live-verified. Consolidated candidate CI required; Admin tracker remains 57/102, with no checkbox closure.


## Group 02 — concurrent main synchronization
Main advanced to `fb53f3b7e55062322ac883d33949c2e02fb0bfa6` during Group 02; two new append-only migration files (146 and 147) increase inventory to 118, of which 78 lack matches against the previously observed staging receipts. The 39 exact numbered receipts and 000 discrepancy remain unchanged in the original snapshot; re-query immediately before any authorized migration. Preserve all concurrent backend and proxy changes, including `TRUST_PROXY_HOPS=2` and host X-Forwarded-For overwrite. The historical 039 upgrade test accepts later appended migrations, not altered historical files. Corrected generated shell quoting and added syntax check before running the upgrade suite. CI for the synchronized candidate is required; no live changes or task closure.

## Group 02 — synchronized engineering checkpoint (2026-12-13)
PR #108 prior HEAD `659727f83d4c9b26df757e83786e307d6ead91ee` passed 10/10 workflows and all 16 database jobs, including PG17 staging-039-upgrade job 150771753700 and PG18 job 150771753800 (run 49017738185); this is disposable engineering evidence, not live staging parity. Main `62098024bfc31a37750d231f5132bafa8f1ea812` includes merged PR #100 (final ready HEAD `6c9d382a1432d74e549343f770971bcffd524857`, all 12 final workflow categories successful; three superseded cancellations are not passes). Preserve Group 04 scope and residuals. Main now has 119 migration SQL files including appended 148; against the unchanged historical snapshot, 79 later files are unmatched, plus the distinct 000 discrepancy and eleven seed/operator receipts. This is a repository comparison, not a new staging read. Historical receipts and migration SQL remain unchanged; BE-26-R2 and live legacy funding grant remediation via authorized ordered migration remain blocked. All 25 backend residuals, Firebase approval/recovery, actual TLS/CSP and scanner evidence, browser acceptance (prior checkpoint 6/10) and staging UAT remain required. Canonical 57/102 unchanged. Fresh CI under CI_POLICY_V2 required at synchronized HEAD, followed by ready-for-review final applicable acceptance; no deployment, live migration, privilege change or financial activation.

## Group 02 — STG-09 encryption regression refinement (2026-12-13)
The existing scanner probe rejected a wrong key identifier, but did not exercise incorrect AES key material under the same identifier. Add exact fail-closed 503 error assertions for both cases, ciphertext tampering, plus disposable backend regression coverage for private file mode, wrong expected digest and successful read with the original key before tampering. Existing scan rejection and no-artifact assertions remain. The implementation and migration SQL are unchanged; no real scanner run, live document, key recovery, provider action or staging acceptance is claimed. Fresh exact-head CI required; live ClamAV and encrypted backup/key recovery remain operator dependencies.


## Group 02 and 04 merged engineering reconciliation — 2026-12-13
PR #100 merged at `62098024bfc31a37750d231f5132bafa8f1ea812`; exact ready head `6c9d382a1432d74e549343f770971bcffd524857` passed all 12 final workflow categories ([evidence](https://github.com/shabibmr/shehnat/pull/100#issuecomment-7661421033)). IAM-01/02/03/07/08 are scoped engineering integrated, not live acceptance; IAM-04–06, operator recovery, Treasury concurrency and browser/staging checks remain open. PR #108 merged at `397f391f09b79159945bcc75ea8b79a025be8a4b`; exact ready head `c1b931efb351a57d4f4debcb94bb5a071b86d506` passed 12/12 workflows, 16/16 DB jobs, PG17/18 239 tests each, Admin 136/136, Investor 225/225 and Web/Android/iOS, staging 13/13 plus Compose/nginx ([evidence](https://github.com/shabibmr/shehnat/pull/108#issuecomment-7662528242)). STG-01/03/04/05/08/09/10 repository engineering/preparation integrated; STG-02/06/07 and actual host/TLS/CSP, live scanner, migration parity, recovery, synthetic UAT and all other operator acceptance remain open. No staged or live operation authorized. Prior 8/10 browser checkpoint precedes #108 merge; reconcile exact latest main counter rather than treating deferred jobs as passes. 57/102 Admin unchanged; all 25 backend residuals retained.

## Group 05 — LST-01/02 engineering candidate
Broker acceptance/decline and immutable revision handling already exist in merged Broker repository, UI and domain tests; do not duplicate or modify Broker PR #118. Admin offer, assessment, shareholder review and final decision previously used independent mutations. Candidate adds one synchronous page-local lock spanning command and cache reconciliation (including error reconciliation); competing attempts are refused rather than queued, controls disabled, revised-term confirmation cleared on error, no automatic retries. Session epoch and existing server authorization/versioning retained. Added focused lock and rendered-disabled-control regressions; hosted tests not yet run. No new API/SQL or financial policy. LST-01/02 remain open for current CI, cross-app browser/staging UAT and remaining immutable-offer lifecycle acceptance. LST-03/04 actual approved counterparty verification, LST-05 lifecycle policy, LST-06 restricted history/concurrency and LST-07 resale policy remain open. Group 03 blocked pending release/operator authorization.


## Group 05 — LST-01/02/06 verification and next engineering candidate (2026-12-13)
PR #120 prior HEAD `929294fa1ed03bc30b61c4e8f087cafdea882b26`: Admin 49044209951 / 150857529306 passed 140/140 tests (40 files), typecheck and build; all four new tests executed. API 49044209979 / 150857529390 and PG18 49044209955 / 150857529411 passed. Browser jobs skipped, not passed; last integrated checkpoint 9/10. No failure correction or rerun needed. LST-01/02: existing three-term immutable offer and Broker response/review implementation retained; disable editing assessment fields during reconciliation. LST-06: existing 076 owner directory, exact-cent amendments, independent role/profile versions and historical source/reason projection retained. Add fresh matching directory-row check with same-session guard before mutation, same-page exclusion through refresh, explicit profile version in history, and one defensive comparison unit test. Add actual restricted-runtime HTTP regression for two independent owner requests using the same version, exact winner and stale/replay denial, four unauthorized roles, immutable historical override/default event fixtures, isolated paginated history, role-version change and no financial side effects. New tests authored, not yet verified; fixture approvals are synthetic audit projections, not actual provider or business acceptance. LST-03/04 submitted identities/evidence index exists but no approved authoritative verification workflow; LST-05 existing conservative suspension/reactivation is policy-limited; LST-07 existing gated nonposting resale preflight is not approved execution; LST-08/09 existing review/waiver regressions retained, cross-app browser/staging UAT outstanding. No new policy, API contract or migration. ADM-049/058 remain open; canonical 57/102 and all 25 backend residuals unchanged.


## Group 05 — scoped engineering verified, final acceptance candidate (2026-12-13)
PR #120 exact prior HEAD `1254f23a5fa855e7401fd760a8bbe9cb1f0c4f4e`: 10/12 applicable workflow conclusions successful; Investor Web 49044591622 gate 150859515419 and native 49044591690 gate 150861639264 deliberately DEFERRED because draft, not build failures. PG17 49044591628 / 150858792267 and PG18 49044591583 / 150858791691 both 240/240, zero failures/skips, including actual restricted Broker exposure independent-owner race, exact cents, audit history, scoped pagination, unauthorized actor and stale/replay checks. Admin 49044591649 / 150858792112 141/141 (40 files), typecheck and production build; DB 49044591603 all 16 jobs and API 49044591800 / 150858792594 passed. LST-01/02/06 scoped engineering verified; cross-app browser and staging acceptance and policy-dependent completeness remain open. LST-03/04 approved buyer/supplier verification, LST-05 lifecycle policy, LST-07 resale policy remain blocked; LST-08/09 existing review, eligibility and waiver engineering retained, full UAT pending. No canonical checkbox closure (57/102); all 25 backend residuals, migration identities and financial safeguards retained.
Main advanced five commits through PR #119 to `2bd7e04da817edeb3803fb15ecd8c5c21f1268ca`, eight Investor files, zero overlap with the 17 Admin candidate files. Synchronize by two-parent merge, preserving all source blobs and upstream files. Exact ready-head CI required. Main browser batch reached 10/10 and [run 49044719160](https://github.com/shabibmr/shehnat/actions/runs/49044719160) passed actual real-stack 17/17 (150859260448), Investor 11/11 (150859260499), Admin 8/8 (150859260520); closed financial-gate checks passed in real stack. This establishes a new accepted main browser checkpoint, not browser acceptance of the later Admin candidate or authorization for staging deployment. No new source functionality or migration in this synchronization.


## Group 06 — initial CFG-03/08 catalogue and immutability acceptance candidate (2026-12-13)
Group 05 PR #120 merged at `16504ae3e6b09a5af460ed5bc6ba1ba42e7e447d` after exact ready HEAD a5955bc8ec6f879fecb117a93c42f5d74f3cd462 passed 12/12 workflow categories, PG17/18 240/240 each, Admin 141/141, DB 16/16, Investor 232/232 and actual Web/Android/iOS; [final evidence](https://github.com/shabibmr/shehnat/pull/120#issuecomment-7663475935). LST-01/02/06 scoped engineering integrated; policy and staging/cross-app residuals retained. Group 06 reuses migration 144 catalogue and merged expense category editor, existing immutable financial rules (001), workflow/steps (003), Step templates/items (005). ADR 0015 pins immutable approved versions; Financial Business Rules is a candidate, not approval. The catalogue slice validates recorded catalogue UUID/version uniqueness, bounded pages and effective intervals, isolates the owner cache, and keeps stored status distinct from execution authority. Later commits add `184_configuration_rule_proposals.sql` and `185_configuration_template_drafts.sql`. CFG-01 proposes `shareholderShareBps` and `waiverStandInBps` only. `reserveShareBps` is 10000 minus the shareholder share. Deposit timeout stays the migration 046 global setting. The proposal command does not insert or update `financial_rule_versions`. CFG-02 review SQL records approve, reject, or return with the maker distinct from the reviewer, and it does not write a financial-rule version. That function is revoked from PUBLIC and `shehnat_api_staff_review`, is not SECURITY DEFINER, and has no HTTP route. CFG-03 reads the current effective interval and does not write a new effective version. CFG-04 and CFG-06 save a new unpublished workflow or Step template revision. Those inserts omit status, the column default is draft, and the save fails unless the status is draft. CFG-05 and CFG-07 publication SQL can retire the previous published row and mark the revision published. That function is revoked from PUBLIC and `shehnat_api_staff_review`, is not SECURITY DEFINER, and has no HTTP route. Returned `executionAuthority` and `publicationAuthority` stay false. Granted routes are propose, proposal history, template read, template options, unpublished template save, and receipt reconcile. Deal Broker listing save can pin a published Step template item. Those pin changes stay in this branch and do not publish a template. Expense categories are unchanged. Do not activate any financial rule, weaken maker-checker, or grant review or publication. Product jobs on `43b8941c` passed against then-main `10363c47`. Browser, Android, and iOS were skipped, and the draft acceptance gates were DEFERRED. The merge of main `a9b768bd` is not exact-HEAD acceptance. CFG-01–08 and ADM-065, ADM-072, and ADM-073 remain open. Canonical 57/102, 25 backend residuals, prior browser checkpoint 2bd7e04d and staging UAT retained. No financial activation or live action.
