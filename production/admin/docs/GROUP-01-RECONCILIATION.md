# Group 01 — Admin engineering reconciliation

**Date:** 2026-12-12  
**Inspected main:** `e5d3268dcaf23040cedc6607bd7e1a91f25421b1`  
**Last tested code revision:** `f761cef1be17684eac7d3b8e3f89b57e5d082540`  
**Scope:** ENG-01, ENG-02, ENG-08; initial inventory for ENG-03/04. Compare confirms only COMPLETION_PLAN.md changed between revisions. No fresh test execution or staging inspection in this checkpoint.

## Status reconciliation

Original 102 IDs, 47 checked and 55 open. Seven previously open tasks now meet their original scoped implementation requirements with merged/current automated evidence. Their checkbox represents engineering completion only, not live UAT. Retain all 47 prior checked rows as historical completion; no claim of fresh independent task-level acceptance of each. All other 48 remain open. The old dated candidate register and per-row historical evidence are not the current status.

| Current classification | Count |
| --- | ---: |
| Previously complete | 47 |
| Implemented / acceptance pending | 7 |
| Engineering complete | 7 |
| Configuration | 4 |
| Live UAT | 16 |
| Policy blocked | 4 |
| Partial | 13 |
| Missing / policy dependency | 1 |
| Deferred enhancement | 3 |
| Total | 102 |

## Complete ADM reconciliation matrix

For previously checked tasks, retain the original scope and historical evidence in [TASKS.md](../TASKS.md); current suite pass is supporting evidence only. For open rows, evidence and remaining work are recorded below. This is a task-by-task tracker reconciliation plus targeted code/CI inspection, not exhaustive security or behavioural validation.

| ID | Current engineering/acceptance status | Evidence or remaining scope | Next work package |
| --- | --- | --- | --- |
| ADM-001 | Previously complete | React 19 + Vite + strict TypeScript project, router, React Query, dev API proxy.; retain historical tracker evidence. | Retest where applicable |
| ADM-002 | Previously complete | Fetch client with bearer token, `{code, requestId}` error mapping and plain-language messages.; retain historical tracker evidence. | Retest where applicable |
| ADM-003 | Previously complete | BigInt cents formatting and dollar-to-cents input; unit tests passing.; retain historical tracker evidence. | Retest where applicable |
| ADM-004 | Previously complete | Brand tokens from `docs/design-system`, logical CSS (RTL-ready), reduced-motion fallback, status shown as words.; retain historical tracker evidence. | Retest where applicable |
| ADM-005 | Previously complete | Type-check, unit tests and production build pass locally.; retain historical tracker evidence. | Retest where applicable |
| ADM-006 | Implemented / acceptance pending | Local harness accepted in PR #64 (30/30 work packages, 16/16 real browser), prior Batch 1 17/17; latest PG18 passes but exact-revision browser deferred. Preserve open parent until consolidated acceptance. | ENG-05, DEP-07 |
| ADM-007 | Previously complete | P0 — Commit reproducible npm lockfiles together with backend; root .gitignore no longer excludes package-lock.json. PR #60 generated actual npm v3 lockfiles for both production packages, committed manifest-matching dependencies, switched Admin/backend CI and all three applicable Docker builds to npm ci, reinstalled runtime deps with --omit=dev, veri; retain historical tracker evidence. | Retest where applicable |
| ADM-008 | Previously complete | CI workflow `production-admin.yml`: install, typecheck, test, build; multiple PR runs passed. Lockfile still missing.; retain historical tracker evidence. | Retest where applicable |
| ADM-009 | Previously complete | P0 — Admin scaffold merged in PR #8.; retain historical tracker evidence. | Retest where applicable |
| ADM-010 | Implemented / acceptance pending | Generator, mandatory checked-in drift and audited staff/common/shared contracts passed. Current coverage test has zero allowed missing within its scope; sharedAdmin list has nine legacy shared operations and must be reconciled with all Batch 2 client wrappers before claiming exhaustive Admin coverage. | ENG-03 |
| ADM-011 | Implemented / acceptance pending | DecisionForm, ApprovalsPage, ReviewPresentation tests and both Playwright suites exist. Latest browser jobs skipped; coverage gaps for Batch 2 mutations and role journeys remain. | ENG-04/05/06 |
| ADM-012 | Engineering complete | Safe request-ID support reporting: src/api/client.ts, supportReport.test.ts, backend admin-request-id.test.mjs; PR #84 and current contract/build passes. | Fresh browser/staging as applicable |
| ADM-013 | Previously complete | Firebase Google sign-in, session restoration and sign-out supersede the original OIDC/PKCE callback implementation.; retain historical tracker evidence. | Retest where applicable |
| ADM-014 | Previously complete | Dev-only token sign-in (ignored by production builds).; retain historical tracker evidence. | Retest where applicable |
| ADM-015 | Previously complete | Staff-only gate using `/api/v1/me` `accountType`.; retain historical tracker evidence. | Retest where applicable |
| ADM-016 | Previously complete | P0 — Firebase project `shehnat-staging` with Google sign-in; backend `OIDC_*` and Admin `VITE_FIREBASE_*` configured; deployed at https://staging.algoray.tech (2026-12-10). Backend: config only.; retain historical tracker evidence. | Retest where applicable |
| ADM-017 | Configuration | TOTP code and preflight present; actual Identity Platform, enforcement and enrollment recovery require operator/provider evidence. | STG-06/07 |
| ADM-018 | Previously complete | Session expiry mid-review: a 401 shows sign-in on the same page; typed reasons, check notes, market assessment and exposure limit are kept per tab (cleared on submit and sign-out); sign-in returns to the page it started from.; retain historical tracker evidence. | Retest where applicable |
| ADM-019 | Live UAT | Token-age automated tests exist; real Firebase refresh/expiry evidence pending. | STG-08 |
| ADM-020 | Engineering complete | Permission-aware navigation and access-scope cache reset: adminNavigation.ts/test.ts, Layout.tsx, App.tsx; PR #84 and current Admin unit/build. | Fresh browser/staging as applicable |
| ADM-021 | Engineering complete | Staff identity name and roles displayed with explicit missing-name handling: Layout.tsx, staffIdentity.ts/test.ts, backend staff identity contract; PR #84 and current CI. | Fresh browser/staging as applicable |
| ADM-022 | Previously complete | Pending approvals list, assign to me, unassign, route by subject type.; retain historical tracker evidence. | Retest where applicable |
| ADM-023 | Previously complete | Subject types shown with product labels ("Deal Broker registration", "Identity KYC").; retain historical tracker evidence. | Retest where applicable |
| ADM-024 | Previously complete | P0 — Eligible reviewer picker and reassignment UI. Backend eligible-reviewers endpoint and assignment checks ready (#31, migration 047).; retain historical tracker evidence. | Retest where applicable |
| ADM-025 | Live UAT | Versioned assignment and unassignment implemented; live stale and cross-staff checks pending. | IAM-03, DEP-07 |
| ADM-026 | Engineering complete | Queue requested timestamp, applicant and step projection: approvalQueue.ts/test.ts, ApprovalsPage.tsx/test.ts, migration 075, admin-queue-page-contract.test.mjs; PR #84/current CI. | Fresh browser/staging as applicable |
| ADM-027 | Engineering complete | Type/assignment filters and cursor pagination: ApprovalsPage.tsx, approvalQueue.ts/test.ts, reviewQueueFilter.test.ts, migration 075; PR #84/current CI. | Fresh browser/staging as applicable |
| ADM-028 | Previously complete | Review detail: submitted details, documents, checks.; retain historical tracker evidence. | Retest where applicable |
| ADM-029 | Previously complete | Secure document open (authenticated blob in a new tab).; retain historical tracker evidence. | Retest where applicable |
| ADM-030 | Previously complete | Record identity, address and sanctions checks.; retain historical tracker evidence. | Retest where applicable |
| ADM-031 | Previously complete | Approve, return or reject with reason and explicit confirmation; reject warns that it is final.; retain historical tracker evidence. | Retest where applicable |
| ADM-032 | Live UAT | Return/resubmit/final reject implemented; end-to-end Investor and Admin staging verification pending. | IAM-08 |
| ADM-033 | Previously complete | P0 — Owner-only reopening with reason: backend migration 041/043 and Admin rejected registrations screen merged (#26/#29); live verification covered by acceptance.; retain historical tracker evidence. | Retest where applicable |
| ADM-034 | Live UAT | Synthetic applicant registration/KYC/approval journey pending staging. | DEP-07 |
| ADM-035 | Previously complete | Typed KYC submission: date of birth, nationality and residence by country name, occupation, source of funds, ID type and number, declaration.; retain historical tracker evidence. | Retest where applicable |
| ADM-036 | Live UAT | Concurrency and document denial tests exist; live stale/returned/denied access tests remain. | IAM-07/08 |
| ADM-037 | Policy blocked | Compliance check window remains a proposal, no approved duration. | IAM-04 |
| ADM-038 | Policy blocked | Approved AML provider and results/evidence policy absent; manual attestation not a screening result. | IAM-05 |
| ADM-039 | Engineering complete | Inline authenticated PDF/image preview: EvidencePreview.tsx, evidencePreview.test.ts, ReviewPresentation.test.tsx; PR #84/current CI. Live scanner and visual/browser acceptance separate. | Fresh browser/staging as applicable |
| ADM-040 | Partial (paging candidate) | ApprovalHistory.tsx and history endpoint wired into review. PR #191 (migration 227) adds Older, Newer and Latest paging through older actions with pages bounded to 100 and a request-bound cursor, replacing the earlier latest-100-actions-only view. Complete audit/history scope, exact-head CI and fresh hosted browser/staging acceptance remain. | IAM-07 |
| ADM-041 | Previously complete | Registration detail, documents, decision with exposure limit and trading-verified flag.; retain historical tracker evidence. | Retest where applicable |
| ADM-042 | Previously complete | Screens say "Deal Broker registration"; route `/deal-broker-registrations/:id`.; retain historical tracker evidence. | Retest where applicable |
| ADM-043 | Live UAT | Assigned reviewer final Broker approval staging test pending. | LST-08 |
| ADM-044 | Previously complete | P0 — Prefill default Exposure limit and allow owner-only override in Admin. Backend returns exposure capability/default and enforces override rules (#31, 044); Admin prefills default and validates an owner override with reason. Include required override reason.; retain historical tracker evidence. | Retest where applicable |
| ADM-045 | Previously complete | Typed registration detail: trading name, registration country by name, registration number (or individual trader), activities, experience, previous shipments, declaration.; retain historical tracker evidence. | Retest where applicable |
| ADM-046 | Live UAT | Broker Return/Reject/reopen cross-app staging test pending. | IAM-08 |
| ADM-047 | Live UAT | Synthetic Broker registration and review journey pending. | DEP-07, LST-08 |
| ADM-048 | Policy blocked | Trading verification evidence policy needs approval. | IAM-06 |
| ADM-049 | Partial | DealBrokersPage.tsx, dealBrokers.ts, migration 076: exposure history/change and status controls present; commitments/lifecycle policy and integrated acceptance remain. | LST-05/06 |
| ADM-050 | Previously complete | Listings-in-review list with funding target, expected sale and cycle.; retain historical tracker evidence. | Retest where applicable |
| ADM-051 | Previously complete | Listing detail (generic).; retain historical tracker evidence. | Retest where applicable |
| ADM-052 | Previously complete | Listing review: market assessments shown; approve, return or reject.; retain historical tracker evidence. | Retest where applicable |
| ADM-053 | Previously complete | Record a market assessment (market price, outcome, reasoning) on the Listing review screen. Backend: ready.; retain historical tracker evidence. | Retest where applicable |
| ADM-054 | Previously complete | Typed listing detail: terms, parties, plan totals with a mismatch warning, each Shipment's goods and Step plan with costs and required documents; shown on the Listing review screen too.; retain historical tracker evidence. | Retest where applicable |
| ADM-055 | Live UAT | Listing final rejection and Broker resubmission cross-app acceptance pending. | LST-08 |
| ADM-056 | Live UAT | Listing approval, financial-rule/assessment refusals and escrow creation need live verification. | LST-08 |
| ADM-057 | Previously complete | P0 — Secure listing evidence access. Migration 052, authenticated binary endpoint, Admin download controls and database/API regression tests authored; CI passed on PR #41.; retain historical tracker evidence. | Retest where applicable |
| ADM-058 | Partial | TermsOfferPanel.tsx and offer API present; Broker acceptance/decline across apps and scope acceptance remain. | LST-01/02 |
| ADM-059 | Partial | CounterpartyReviewPanel.tsx presents submitted identities/evidence, explicitly not verification; real buyer/supplier verification missing. | LST-03/04 |
| ADM-060 | Previously complete | P0 — Owner marks an approved Investor or Deal Broker account as a Shareholder (and unmarks). Designation, revocation, suspension and restoration; scoped Admin UI/API and unchanged ledger regression verified in merged PR #44 (migration 059).; retain historical tracker evidence. | Retest where applicable |
| ADM-061 | Previously complete | P0 — During Listing review, record that the Buyer is a Shareholder and which one. Owner selection, current revision eligibility, versioning and audit verified in merged PR #44.; retain historical tracker evidence. | Retest where applicable |
| ADM-062 | Previously complete | P0 — Owner or finance sets a Deposit waiver during Listing review; locked on approval; stand-in treasury Contribution when the Listing goes live. PR #44 review authorization plus PR #55 migrations 062/063 implement same-party classification, immutable approved rule/waiver snapshot, independent approval and eligibility, exact-cent atomic stand-in, re; retain historical tracker evidence. | Retest where applicable |
| ADM-063 | Previously complete | P0 — Show "Shareholder Listing" and "deposit waived" clearly on review and listing screens. PR #55 completes current and approved read models, review/queue/detail flags, actual stand-in indicators and fail-closed approval policy; component regressions and scoped HTTP tests passed.; retain historical tracker evidence. | Retest where applicable |
| ADM-064 | Live UAT | Gated Shareholder approval/funding implemented; explicit staging gate authorization and approved financial/Sharia rules needed. | LST-09 |
| ADM-065 | Policy blocked | Shareholder/Reserve/stand-in and Sharia rules must be signed off; no activation authorized. | CFG-01/02, TRS-09 |
| ADM-066 | Partial | ResalePreflight.tsx nonposting check present; owner market-price/eligibility policy and approval/execution missing. | LST-07, OPS-08 |
| ADM-067 | Previously complete | P0 — Owner blocked-country editor. Backend read/add/revoke commands and API ready (#31, 045).; retain historical tracker evidence. | Retest where applicable |
| ADM-068 | Previously complete | P0 — Owner prohibited goods editor. Backend API ready (#31, 045).; retain historical tracker evidence. | Retest where applicable |
| ADM-069 | Previously complete | P0 — Owner product category editor. Backend API ready (#31, 045).; retain historical tracker evidence. | Retest where applicable |
| ADM-070 | Previously complete | P0 — Owner default Exposure limit editor. Backend versioned PATCH API ready (#31, 044).; retain historical tracker evidence. | Retest where applicable |
| ADM-071 | Previously complete | Read-only settings view grouped by category; nav link shown only with `settings.manage`. Backend: ready.; retain historical tracker evidence. | Retest where applicable |
| ADM-072 | Partial | ConfigurationCatalogue.tsx read-only financial rule versions; proposal, independent approval, activation/version management missing. | CFG-01–03 |
| ADM-073 | Partial | Expense categories editable; workflow/Step catalogues read-only; editor/publication missing. | CFG-04–08 |
| ADM-074 | Previously complete | P0 — Audited staff provisioning CLI bound to Firebase identities (`oidc_issuer`, `oidc_subject`) with owner/reviewer/operations/finance roles, dry-run, role/status changes and audit log. PR #15 merged after CI; real operator provisioning/UAT remains separate.; retain historical tracker evidence. | Retest where applicable |
| ADM-075 | Partial | StaffDirectoryPage.tsx, admin-iam.ts, migration 074 support existing non-owner name/status/roles; new identity provisioning remains audited operator process, approved enrollment/UI missing. | IAM-01/02 |
| ADM-076 | Implemented / acceptance pending | TreasuryPage.tsx overdue queue and proposal/request detail present, bounded queue; integrated role/workflow acceptance needed. | TRS-01 |
| ADM-077 | Implemented / acceptance pending | TreasuryRequestActions.tsx exposes versioned maker-checker decisions/execution; exact retry/role acceptance and gate approval remain. | TRS-02 |
| ADM-078 | Previously complete | P1 — Overrun fill requests (ops) and approvals (finance or owner). PR #63 migration 067 implements scoped discovery, staff capabilities, exact quote binding, independent reviewer eligibility, clean evidence, durable command journal, recovery and abandonment, reconciliation and release-gated execution.; retain historical tracker evidence. | Retest where applicable |
| ADM-079 | Partial | TreasuryOverview.tsx, RemainingReports.tsx, migration 145: ledger balances/history and recorded net principal, expressly not certified reconciliation. | TRS-03–05 |
| ADM-080 | Implemented / acceptance pending | Treasury withdrawal review and CancellationWorkspace.tsx, migration 145 expose discovery, decisions and original-source refund evidence; independent integrated acceptance pending. | TRS-06/07 |
| ADM-081 | Missing / policy dependency | No independent settlement review command/UI established; approve policy and implement maker-checker workflow. | TRS-08 |
| ADM-082 | Partial | ShipmentOperations and ShipmentAmendmentCommands expose state/assignment/skip controls; clean evidence selection/upload and integrated role verification remain. | OPS-01–03 |
| ADM-083 | Partial | Nine amendment kinds, independent review, cost finance review and unplanned expense/overrun evidence exist; full evidence selection and end-to-end acceptance remain. | OPS-04–06 |
| ADM-084 | Previously complete | P1 — Sale proceeds, shortfalls and finance approval to use proceeds for later Shipments. Backend: ready; PR #67 migration 068 integrates Admin review, evidence and durable journal workflows with legacy compatibility.; retain historical tracker evidence. | Retest where applicable |
| ADM-085 | Partial | IncidentProposal/AmendmentDecision and nonposting resale preflight present; financial write-off/resale policy and resolution incomplete. | OPS-07/08 |
| ADM-086 | Implemented / acceptance pending | OperationsOverview.tsx, RemainingReports.tsx provide server effective overdue, timeline and amendment-aware activity; cross-listing acceptance/report accuracy pending. | OPS-09/10 |
| ADM-087 | Partial | AuditLogPage.tsx and migration 085 implement owner search and bounded audited JSON export; export scope/bounds approval and live acceptance remain. | QLT-01 |
| ADM-088 | Engineering complete | Recipient-scoped inbox, unread count, mark-read, pagination: StaffNotificationsPage.tsx, auditInbox.ts/test.ts, migration 086; PR #84 historical 17/17 real browser, current build. Additional event policy and fresh browser acceptance separate. | Fresh browser/staging as applicable |
| ADM-089 | Configuration | Staging Docker/nginx/preflight present; live secrets, TLS/CSP, current migration receipts and restricted runtime evidence pending. | STG-01–05 |
| ADM-090 | Configuration | synthetic-uat.mjs exists; real staging data/identity provisioning not verified. | STG-10, DEP-05 |
| ADM-091 | Previously complete | Accessibility in code: focus moves to the page heading on navigation; queue and document buttons name their item; amount fields link their error with `aria-invalid` and `aria-describedby`.; retain historical tracker evidence. | Retest where applicable |
| ADM-092 | Live UAT | Keyboard, screen-reader and contrast acceptance pending. | QLT-06 |
| ADM-093 | Live UAT | Chrome/Edge/Safari/Firefox staging evidence pending. | QLT-07 |
| ADM-094 | Previously complete | UAT scenarios for each core flow, including a Shareholder Listing: [docs/uat-scenarios.md](docs/uat-scenarios.md).; retain historical tracker evidence. | Retest where applicable |
| ADM-095 | Live UAT | Full signed UAT pending. | REL-06 |
| ADM-096 | Previously complete | Short reviewer guide (Return vs Reject, assignment, Shareholder recording): [docs/reviewer-guide.md](docs/reviewer-guide.md).; retain historical tracker evidence. | Retest where applicable |
| ADM-097 | Configuration | Production deployment and rollback remain separate; staging runbook not production acceptance. | REL-10/11 |
| ADM-098 | Deferred enhancement | Arabic localization/RTL verification not complete; English is minimal milestone. | QLT-08 |
| ADM-099 | Deferred enhancement | Saved filters, shortcuts and bulk actions pending; basic filters already exist. | QLT-09 |
| ADM-100 | Live UAT | Admin staging acceptance not achieved. | DEP-01–08, REL-06 |
| ADM-101 | Live UAT | Complete Admin milestone remains open. | REL-01–11 |
| ADM-102 | Deferred enhancement | React/Flutter architecture decision remains separate; no stack migration authorized. | Original ADM-102 |

## Automated evidence and remaining engineering gates

- [Admin build 48991593709](https://github.com/shabibmr/shehnat/actions/runs/48991593709): npm ci, typecheck, unit tests, build pass; Playwright steps skipped.
- [API contracts 48991593548](https://github.com/shabibmr/shehnat/actions/runs/48991593548): generation, repeat check, 11 named contract test files, mandatory checked-in declarations and typecheck passed.
- [PG18 integration 48991593567](https://github.com/shabibmr/shehnat/actions/runs/48991593567): restricted database validation and backend tests pass; browser, admin-browser, investor-browser jobs skipped. Exact-main release gate still unsatisfied.
- Backend 48991593721, database 48991593580, adapter 48991593719 and offline security 48991593571 passed at last tested code revision. Offline security is not live scanner/MFA/TLS evidence.
- PR #64 accepted original local harness (30/30 tasks, historical 16/16 browser); PR #84 historical 17/17 real browser and synthetic Chromium. PR #87 merged at last tested code SHA. No historical pass substitutes for exact release browser acceptance.
- ENG-03 partial: audited contract inventory includes all currently registered staff routes, three common and nine explicitly listed shared routes; no tolerated missing success contracts within these sets. Reconcile all new Admin shared-client method/path calls against generated schema and explicit contract inventory, including operation/expense/amendment/incident/reporting clients. Inspect binary and mutation/serializer semantics and generated type adoption; do not infer full coverage from generator success.
- ENG-04 partial: current source includes unit/component suites for navigation, staff identity, queue, evidence, review, audit/inbox, treasury policy, financial overview, cancellation, funding reconciliation, operations, amendment, expense and incident decoders. Dedicated component and real-browser scenarios for Batch 2 role actions, stale/replay/denial/recovery, cross-app terms, template publication (when implemented), settlement (when implemented), certified ledger reconciliation, cancellation/refund evidence, full operations amendments and accessibility remain to be mapped and authored as applicable. Verify actual test assertions rather than counting filenames.
- ENG-05/06/07 open: run exact-current-main consolidated browser workflow at coordinated acceptance (documentation changes advance the SHA); fix only demonstrated regressions; dependency vulnerability and provenance/security review not performed. Do not bypass browser release gate or treat skipped jobs as passes.

## Historical branch SHA register — ENG-08

Prior audit found 12 direct ancestry merges, 8 alternative-history merges and 1 superseded branch (#79 via #84). 85 changed branch-file pairs: 32 identical, 53 differing, none absent at that time; targeted semantic checks and PR evidence, not exhaustive line-by-line equivalence. Rechecked both pages of live branch listing (115 total refs) on 2026-12-12: none of the 21 named Admin refs remain. The table archives historical commit references: ten ancestry-only commit identities verified as ancestors, eleven matching historical PR heads. The exact final deleted-ref tips are not independently established. No deletion or restoration performed by this checkpoint; no assertion about who removed refs or when. Git commit retention is not guaranteed merely by recording SHA strings.

| Historical ref | Last observed tip | Integration evidence |
| --- | --- | --- |
| `admin/policy-037-038-048-065` | `2d7e875b6b92d42c37d26fdec4460fb3d4412ed3` | ancestry |
| `admin/staging-017-089-090` | `97ec784f106efe25d93357b2edad95909639ea40` | #77 |
| `docs/admin-tracker-reconciliation` | `a3dfa55056d899b4070c223e5e3cc3596c12bdd5` | #32 |
| `feat/admin-api-tooling` | `3810b3329d297ba9cd176bb4c7c63cd7626527c5` | #79 superseded by #84 |
| `feat/admin-audit-notifications` | `aa45efe8dfe84faa84b61e1043cda85ec191ed4a` | ancestry |
| `feat/admin-batch-1-integration` | `7abde45c08b582defdd454af078886ffe5350ede` | ancestry / #84 |
| `feat/admin-configuration` | `e2bb5d6620752a099a0e6a7f34a6bdb28861864f` | ancestry |
| `feat/admin-deal-broker` | `87cc39f56b9462950fbe4e69683302724a54d1a7` | ancestry |
| `feat/admin-exposure-reviewer-picker` | `4ff23b2f062d3a85d90ba8b5e3489e571d60758f` | #35 |
| `feat/admin-iam` | `de0930a67feca8fc021e4a49b8216b2e851b3a82` | ancestry |
| `feat/admin-kyc` | `3089d240c83b9f653a074db4be398025b31ac9d8` | ancestry |
| `feat/admin-listings` | `e4f24c2b366a511834035ef251cb59e926e65b0d` | ancestry |
| `feat/admin-master-data` | `472c764ee28bfcb14b9fd308766234bb3df18c16` | #37 |
| `feat/admin-operations` | `bdd5757d87e1219666e9698ad87337d2bedd7ea9` | ancestry |
| `feat/admin-overrun-funding` | `f0c4fa85ef63dc2c04657688cc4163ee8b31ee17` | #63 |
| `feat/admin-review-queue` | `35f9f9d97314f246cd52ba4dea017d4a78d579dd` | ancestry |
| `feat/admin-sale-proceeds` | `c2beff7e6e4779a0741f869bf5b3ec4012b69f13` | #67 |
| `feat/admin-treasury` | `658bbd61c86d4ed418a95d4efa3e2dfd090cf04f` | ancestry |
| `fix/admin-session-isolation` | `e207736bdd8ef9a8a608f39559e5bb1dac21bfc2` | #24 |
| `fix/regen-admin-api-schema-inv14` | `b1bae5599449a2a5c0b9fca59c22e03e0cbdf3a5` | #85 |
| `integration/admin-batch2` | `25eb81dbefad60f95daef315cddbcee26f57699e` | ancestry / #87 |

## Group 01 disposition

| Package | Status | Result |
| --- | --- | --- |
| ENG-01 | Verified (reconciliation only) | All 102 original task identities accounted for. |
| ENG-02 | Verified (reconciliation only) | 54 checked, 48 open; original scope and historical notes preserved. |
| ENG-03 | In progress | Current CI contract inventory verified; full shared-wrapper audit pending. |
| ENG-04 | In progress | Initial test inventory; assertion-to-task mapping and regression authoring pending. |
| ENG-05 | Open | Exact-release browser execution pending. |
| ENG-06 | Open | No new regression confirmed or fixed in this checkpoint. |
| ENG-07 | Open | Dependency security review pending. |
| ENG-08 | Verified (historical commit register) | All 21 historical commit/PR references verified; exact last deleted-ref tips not independently established. |

No source, migration, environment, release gate, policy, deployment, or branch refs changed except advancing main with these documentation changes. No live or financial activation. Reconcile and run browser acceptance on the selected final main SHA before deployment.


## Subsequent ENG-03/04/06 checkpoint

See [contract and test audit](GROUP-01-CONTRACT-AND-TEST-AUDIT.md). Six shared success-schema gaps recorded; effective Step execution and command receipt defects corrected in source with targeted regression tests authored. ENG-03, ENG-04 and ENG-06 in progress, not verified. Original reconciliation totals unchanged. No fresh CI or live acceptance.


## Group 01 — engineering closure (2026-12-12)

**8/8 scoped work packages verified** at integrated Admin engineering baseline `7622786e407d5bf2605f642b11d7cb3df569e290` (PR #97, following PR #92). [Exact-main acceptance run 49009193645](https://github.com/shabibmr/shehnat/actions/runs/49009193645) completed successfully: real stack 17/17 (both previously failing listing tests now passed, including original financial assertions); synthetic Admin Playwright 8/8 (four new amended-Step cases passed); Investor browser contribution locking passed; restricted PG18 and browser-policy jobs passed. [Admin build 49009193522](https://github.com/shabibmr/shehnat/actions/runs/49009193522) and [strict API contracts 49009193632](https://github.com/shabibmr/shehnat/actions/runs/49009193632) passed. Prior exact candidate evidence: 136/136 Admin unit/component tests, 129/129 scoped response contracts, deterministic generated declaration equality, 16 serializer fixtures, reproducible installs and container builds, zero reported Admin runtime/full and backend runtime advisory entries. Scope is engineering reconciliation and focused regression acceptance; not exhaustive testing of every business flow or live policy approval.

ADM-006, ADM-010 and ADM-011 meet their stated local integration, scoped API generation and main review regression engineering requirements. Tracker moves from 54/102 to 57/102 checked; 45 remain open. No staging UAT or cross-browser production acceptance inferred. ENG-08 register: ten ancestry-only archived IDs resolve as ancestors of main, eleven other IDs match historical PR heads. Exact last position of deleted refs cannot independently be reconstructed from current refs; the register is commit/PR evidence, not proof of final deleted branch tips.

**Release caveat:** main has advanced to `a06fdf91749df32a6518dd8eb0b564cb13cc2bbc` through subsequent Investor authentication changes (seven Investor files compared to accepted SHA). Current-main restricted PG18 and Investor validation passed, but browser jobs were deferred at the newer revision. This documentation-only closure records historical exact-SHA engineering acceptance, not release acceptance of the newer main. Before Group 03 test deployment, select the exact release SHA and run all three required browser jobs; no gate relaxation. No staging deployment, migration, production credentials, policy approval or financial activation. Continue Group 02 staging infrastructure/security; residual role/action, live Firebase, cross-browser, financial and business acceptance stay with Groups 02–10.
