# SHEHNAT — Deal Broker App development tracker

Last reviewed: 2026-12-11. Baseline main: `02a25b4701f015ee7c919e80a5b0ef55d68fc6d9`.

## Scope and status

Production Flutter app for iOS, Android and web under `production/deal_broker`. Deal Broker is called manager/company in legacy APIs. 111 application tasks tracked; foundation implementation exists on the development branch. Acceptance and merge status are recorded separately below. Backend availability is not client implementation or release acceptance. Mark a task complete only with code, applicable tests, verified CI and evidence; separately record staging/device UAT and policy blockers. Update this tracker after each work package.

- 15 December 2026: minimal app — foundation, authentication, onboarding, dashboard, listing/shipment planning, submission and status, staging acceptance. At risk.
- 31 December 2026: complete app — remaining workflow, financial views, operations, reports and acceptance. Target, not achieved.
- P0: DBR-001–033, review/status needed for minimal scope, security and release acceptance. Sequence remaining modules by backend readiness and confirmed milestone scope.

## Consolidated tracker status — 2026-12-11

**111 total; 8 engineering-complete; 103 outstanding (7.2%).** The accepted foundation is on `feat/deal-broker-app`, not main. CI 48631815413 was independently confirmed successful via GitHub Actions at cb5a8044c12d9e1c9fbed1bef8cc1e81cd3e42d1. This tracker supersedes the separate 51-item `production/deal-broker/TASKS.md`; its requirements are retained in the crosswalk below, not counted again. No staging or production acceptance implied. The existing integration branch is 61 commits behind main at review; synchronize and verify before merging app code. DBR-009 is the next implementation task.

## Architecture and safeguards

Use Flutter Clean Architecture (data/domain/presentation), flutter_bloc with separate bloc/event/state files, go_router, shared `production/packages/shehnat_ui`, responsive layouts and existing API contracts. Reuse verified Investor infrastructure, not investor-specific authorization. Backend is authoritative for eligibility, amounts, approval and state transitions; deny by default, enforce ownership and independent approval, preserve immutable approved terms and integer minor units. Do not expose staff-only or other-party data. Handle session changes, stale responses, idempotency and uncertain financial outcomes safely. No invented financial rules, live migrations, deployment or gate activation without explicit authorization; financial execution gates stay disabled by default.

## 1. Application foundation

**Foundation baseline:** Flutter web, Android and iOS scaffolds implemented; shared UI and separate BLoC files in place. See verified checkpoint below.

- [x] DBR-001 — Create production Flutter application
- [x] DBR-002 — Clean Architecture and feature modules
- [x] DBR-003 — Flutter BLoC with separate bloc/event/state files
- [x] DBR-004 — Integrate shared SHEHNAT design system
- [x] DBR-005 — Navigation, routing and responsive shell
- [x] DBR-006 — API client, error handling and secure session management
- [x] DBR-007 — English/Arabic localization and RTL (proposed)
- [x] DBR-008 — Environment configuration, reproducible dependencies, builds and CI/CD

## 2. Authentication, registration and onboarding

**Backend / dependency baseline:** Existing IAM, KYC and manager APIs; migration 044 and assigned reviewer/default exposure policy. Verify role mapping, default exposure configuration, scanner, rejection vs return, ownership, session fencing and staging UAT.

- [ ] DBR-009 — Firebase authentication and Google sign-in
- [ ] DBR-010 — Account creation and Deal Broker role selection
- [ ] DBR-011 — Identity verification and KYC
- [ ] DBR-012 — Individual trader registration
- [ ] DBR-013 — Trading company registration
- [ ] DBR-014 — Business and trading evidence uploads
- [ ] DBR-015 — Registration submission and approval tracking
- [ ] DBR-016 — Returned application correction and resubmission
- [ ] DBR-017 — Profile, exposure limit and eligibility management
- [ ] DBR-018 — Account suspension and restriction handling

## 3. Dashboard and listing management

**Backend / dependency baseline:** Existing manager listing draft, planning and submission APIs; verify delete, buyer/supplier, evidence, dashboard aggregation, pagination and precise server calculations.

- [ ] DBR-019 — Deal Broker overview dashboard
- [ ] DBR-020 — My listings, filters and status summaries
- [ ] DBR-021 — Create listing draft
- [ ] DBR-022 — Edit and delete draft listings
- [ ] DBR-023 — Product, sourcing and destination details
- [ ] DBR-024 — Buyer and supplier information
- [ ] DBR-025 — Multiple shipment planning
- [ ] DBR-026 — Shipment step planning and ownership
- [ ] DBR-027 — Planned costs and expense estimation
- [ ] DBR-028 — Shipment duration and stage planning
- [ ] DBR-029 — Manager capital and investor profit-share terms
- [ ] DBR-030 — Financial projections and expected return preview
- [ ] DBR-031 — Listing documents, certificates and evidence
- [ ] DBR-032 — Listing validation and exposure checks
- [ ] DBR-033 — Submit listing for review

## 4. Listing review and approval

**Backend / dependency baseline:** Review and revised terms commands exist; verify exact lifecycle, expiry policy, revision history, independent authorization and immutable approved terms.

- [ ] DBR-034 — Listing review status and progress
- [ ] DBR-035 — Review comments and reasons
- [ ] DBR-036 — Returned listing correction and resubmission
- [ ] DBR-037 — Revised financial terms review
- [ ] DBR-038 — Accept or decline revised terms
- [ ] DBR-039 — Listing revision and approval history
- [ ] DBR-040 — Withdrawal and offer expiry handling
- [ ] DBR-041 — Approved terms and locked listing view

## 5. Capital deposit and funding

**Backend / dependency baseline:** Internal funding and overdue treasury commands exist; cancellation migration 054; shareholder waiver code incorporated from main; release gates remain closed; all financial execution remains gated. Verify exact amounts, replay, reconciliation, privacy and race handling.

- [ ] DBR-042 — Display required capital deposit
- [ ] DBR-043 — Pay deposit using internal wallet
- [ ] DBR-044 — Shareholder deposit waiver status
- [ ] DBR-045 — Listing activation and publication
- [ ] DBR-046 — Funding progress dashboard
- [ ] DBR-047 — Funding completion and overdue status
- [ ] DBR-048 — Treasury funding visibility
- [ ] DBR-049 — Listing cancellation and refund status

## 6. Shipment execution

**Backend / dependency baseline:** BE-15 PR #47 migration 056 merged; evidence upload and expanded concurrency/verification acceptance outstanding. Plan amendments and incident workflow require backend implementation.

- [ ] DBR-050 — Active shipments dashboard
- [ ] DBR-051 — Shipment activation after full funding
- [ ] DBR-052 — Shipment schedule and timeline
- [ ] DBR-053 — Step assignment and ownership
- [ ] DBR-054 — Start and complete shipment steps
- [ ] DBR-055 — Upload mandatory step evidence
- [ ] DBR-056 — Step verification status
- [ ] DBR-057 — Stage progression and completion history
- [ ] DBR-058 — Live shipment plan change requests
- [ ] DBR-059 — Shipment delays and incident reporting
- [ ] DBR-060 — Incident resolution and write-off tracking

## 7. Expenses and trade finance

**Backend / dependency baseline:** BE-16 PR #48 migration 057 and BE-19 PR #57 migration 064 merged; BE-19 database, integration and adapter CI passed at 11408720. Verify unplanned/overrun integration, combined waiver guards, exact shortfall and scoped broker reads.

- [ ] DBR-061 — Planned expense management
- [ ] DBR-062 — Unplanned expense requests
- [ ] DBR-063 — Expense evidence and supporting documents
- [ ] DBR-064 — Expense submission and approval status
- [ ] DBR-065 — Escrow-funded expense payment status
- [ ] DBR-066 — Planned versus actual expense analysis
- [ ] DBR-067 — Budget variance and overrun requests
- [ ] DBR-068 — Treasury overrun contribution tracking
- [ ] DBR-069 — Shipment financial statement

## 8. Sales, receipts and proceeds

**Backend / dependency baseline:** BE-17 PR #52 migration 060 and BE-18 PR #54 migration 061 merged with recorded CI; actual bank evidence, receiving account, exceptions and provider policy remain outstanding.

- [ ] DBR-070 — Record shipment sales and invoices
- [ ] DBR-071 — Upload sales supporting documents
- [ ] DBR-072 — Record buyer payment and receipts
- [ ] DBR-073 — Partial receipts and outstanding amounts
- [ ] DBR-074 — Receipt verification status
- [ ] DBR-075 — Payment shortfall and exceptions
- [ ] DBR-076 — Sale proceeds utilization requests
- [ ] DBR-077 — Actual revenue and collection summary

## 9. Settlement and profitability

**Backend / dependency baseline:** Schema/reference calculator exist; settlement execution, approved rules, independent authorization, reconciliation and release acceptance outstanding.

- [ ] DBR-078 — Listing completion summary
- [ ] DBR-079 — Settlement eligibility and readiness
- [ ] DBR-080 — Settlement proposal visibility
- [ ] DBR-081 — Expected versus actual profit analysis
- [ ] DBR-082 — Manager profit share statement
- [ ] DBR-083 — Capital return and loss allocation statement
- [ ] DBR-084 — Settlement approval and payment status
- [ ] DBR-085 — Historical settlement reports

## 10. Wallet and withdrawals

**Backend / dependency baseline:** Wallet read APIs and withdrawal migration 055 exist. Verify broker access, bank verification, hold accounting, provider integrations and real payout acceptance.

- [ ] DBR-086 — Wallet balance and held balance
- [ ] DBR-087 — Wallet transaction history
- [ ] DBR-088 — Wallet top-up
- [ ] DBR-089 — Bank account management
- [ ] DBR-090 — Withdrawal request
- [ ] DBR-091 — Withdrawal approval and payout tracking
- [ ] DBR-092 — Wallet statements

## 11. Common services and reporting

**Backend / dependency baseline:** Shared schemas exist; worker, notifications, reporting and support APIs need audit/implementation.

- [ ] DBR-093 — Notification inbox
- [ ] DBR-094 — Push and email notifications
- [ ] DBR-095 — Tasks and upcoming shipment activities
- [ ] DBR-096 — Document centre
- [ ] DBR-097 — Listing and shipment reports
- [ ] DBR-098 — Profitability and exposure analytics
- [ ] DBR-099 — Help, support and issue reporting

## 12. Testing, security and release

**Backend / dependency baseline:** Backend synthetic CI is not broker app acceptance. Manual Firebase, native/browser, staging security, compliance and financial approvals remain outstanding.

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

## Acceptance and dependencies

Before marking a feature complete, record implementation commit, PR, applicable CI runs, API contract and negative authorization tests. Verify loading, empty, error, offline/retry and responsive states. For financial actions, test stale versions, duplicate requests, concurrent actions, rollback and ledger reconciliation; never treat a client-calculated amount as authoritative. Obtain approved financial/legal/Sharia rules, provider decisions and actual staging UAT separately. Confirm English/Arabic scope and exact Deal Broker role mapping with owner.

## References

- [Master tracker](../../TASKS.md)
- [Business requirements](../../business-req/BUSINESS_REQUIREMENTS.md)
- [Production specifications](../../docs/production/specifications/)
- [Financial business rules](../../docs/production/financial-rules/FINANCIAL_BUSINESS_RULES.md)
- [Investor tracker](../investor/TASKS.md)
- [Shared UI](../packages/shehnat_ui/)
- [Backend](../backend/)
- [Old manager skeleton PR #7](https://github.com/shabibmr/shehnat/pull/7)
- [Shareholder waiver PR #55](https://github.com/shabibmr/shehnat/pull/55)
- [Treasury overrun PR #57](https://github.com/shabibmr/shehnat/pull/57)

## Next execution

Proceed with DBR-009–018 authentication and onboarding and parallel feature workstreams.

## WS-01 foundation implementation checkpoint

Initial code authored: Flutter web shell, shared theme, BLoC access gate, read-only HTTPS transport and session interface, English/Arabic shell, tests and dedicated CI. DBR-001–008 remain unchecked until applicable CI and remaining acceptance are verified. Native scaffold, lockfile, full responsive navigation, real session integration and localization review remain open. See [FOUNDATION.md](FOUNDATION.md).

- CI 48609315166: dependency resolution passed; analyzer failed on conflicting Material localization exports and deprecated Cupertino delegate. Corrected imports and added explicit Cupertino dependency; fresh CI required. No tasks marked accepted.

- CI 48609755900 at dcfb25a passed dependency resolution, analysis, tests and release web build. Artifact 16436076014 generated. Native scaffolds adapted from Investor platform files with separate identifiers, unsigned release configuration, and responsive protected shell authored; fresh validation required. No acceptance checkboxes changed.

- Recovered exact generated lockfile from artifact 16436076014 (Git blob 154ba9dd435c265e47cc66cd4696648be410705d, 9394 bytes); CI enforces lockfile. SessionLease permanently revokes one generation and rejects late credentials; API invalidates on 401; app scope replacement locks until keyed remount. Responsive navigation and revocation tests authored. Native compilation, new CI and real provider integration remain open.

- CI 48629637918 at 4ddaf2b: enforced lockfile installation and export passed; analyzer failed solely on curly_braces_in_flow_control_structures in responsive shell. Corrected lint without disabling checks. Added protected initial route and repository-replacement widget regressions and native build jobs. Fresh CI required; Firebase configuration, signing, device/browser UAT remain open.

## WS-01 verified engineering checkpoint — 2026-12-11

[CI 48630458269](https://github.com/shabibmr/shehnat/actions/runs/48630458269) passed all three jobs on commit 2be56664f4a0f2bf6ded407395191ed63d938c0a: Web analysis, regression tests, release web build; Android debug APK; unsigned iOS simulator build. All jobs passed enforced dependency resolution. This is code-level evidence only.

| Task | Verified evidence at 2be5666 | Remaining scope |
|---|---|---|
| DBR-001 | Web, Android, iOS compile | Device UAT and signing tracked separately |
| DBR-002 | Initial domain/data/presentation structure builds | Feature modules owned by later streams |
| DBR-003 | Separate access BLoC/event/state; tests pass | Feature BLoCs in later streams |
| DBR-004 | Shared theme integrated; builds pass | Final branding and visual UAT |
| DBR-005 | Responsive shell and protected initial route tests pass | Feature routing integration |
| DBR-006 | Read-only API, session lease, stale-response and replacement tests pass | Provider authentication, revocation propagation and financial commands in subsequent streams |
| DBR-007 | English/Arabic shell and RTL tests pass | Translation review and feature localization |
| DBR-008 | Enforced lockfile, three platform builds pass | Release configuration and deployment separately tracked |

Main advanced four commits after this run. Both branches synchronized again without overlapping paths: integration 236a51d6f0e28ef8e94bdaa64dd95341e5ef4a99 and foundation 6585757c9d67a50a337d0794e8575845a7f08c6b. Fresh CI and merge acceptance pending; keep all checkboxes open until then. Firebase, signing, native device/browser UAT and staging acceptance are explicitly outstanding. No deployment, migrations or financial gate activation.

## WS-01 code-level acceptance and integration

CI [48631815413](https://github.com/shabibmr/shehnat/actions/runs/48631815413) passed Web, Android and iOS at cb5a8044c12d9e1c9fbed1bef8cc1e81cd3e42d1. PR #59 merged into feat/deal-broker-app at af29cddc095e58d78b8c0de0f162bec31de19b37. DBR-001–008 checked for foundation engineering scope only; no release or live authentication acceptance claimed. DBR-009–111 remain open. Firebase/provider setup, secure storage integration, revocation propagation, final role eligibility verification, signing, translation review, manual browser/device tests and staging UAT remain separately outstanding. Current main has newer Investor/backend auth changes (including 503 key-service outage handling); no broker/shared UI changes were identified in the comparison. Integrate and test those auth changes before WS-02 acceptance. No deployment, migrations or financial gate activation.

## Legacy 51-task requirements crosswalk (not additional tasks)

The following original scope and deadlines remain acceptance criteria for the mapped DBR IDs. Where one legacy item spans multiple DBR IDs, close its scope only after all applicable requirements are met. In particular DBR-044 shareholder waiver staging is due 15 December; full acceptance by 31 December. Treat the original milestone's staging requirements as binding. No extra checkboxes or duplicated counts.

- **DB-001 — App scaffold** → DBR-001–004. (P0; 15 Dec). Flutter iOS/Android/web; feature BLoCs, GoRouter, repositories, shared shehnat_ui; no Riverpod.
- **DB-002 — Build and CI** → DBR-008,100–102. (P0; 15 Dec). Pin toolchain and lockfile; strict analysis, unit/widget tests, release web and native build checks.
- **DB-003 — Configuration and API transport** → DBR-006,008. (P0; 15 Dec). Environment-specific Firebase config, HTTPS typed API client, timeouts, correlation IDs; no privileged credentials.
- **DB-004 — Navigation and shared UX** → DBR-005. (P0; 15 Dec). Home, Listings, Wallet, You; responsive shell, guarded routes, deep links, accessible loading/error/empty states.
- **DB-005 — Session security** → DBR-006,009,103. (P0; 15 Dec). Firebase Google login, token freshness, logout/revocation, account switching, secure cache and request isolation.
- **DB-006 — Account and role selection** → DBR-010,017–018. (P0; 15 Dec). Shared party identity, distinct broker permissions, registration eligibility and suspension gates.
- **DB-007 — Personal identity and KYC** → DBR-011. (P0; 15 Dec). Reuse approved identity where permitted; new KYC and renewal; no duplicate party.
- **DB-008 — Broker registration form** → DBR-012–013. (P0; 15 Dec). Individual/business paths; legal and trading details, residence/registration country, signatory and trading history; reconcile API and approved policy.
- **DB-009 — Evidence upload** → DBR-014. (P0; 15 Dec). Private authorized uploads, scan failures, limits, progress, retries, versioned evidence and isolation.
- **DB-010 — Agreements and declarations** → DBR-014–015. (P0; 15 Dec). Approved terms/deed, versioned consent and evidence; legal text/document requirements need approval.
- **DB-011 — Submit and recover** → DBR-015. (P0; 15 Dec). Create manager_registration, save permitted progress, submit with versioning and duplicate-safe recovery.
- **DB-012 — Review status and resubmission** → DBR-015–016. (P0; 15 Dec). Pending/approved/returned/rejected, reason/history; only returned can resubmit, rejected final unless owner reopens.
- **DB-013 — Broker profile** → DBR-017–018. (P0; 15 Dec). Business and compliance data, exposure, eligibility, version conflicts and approved amendment flows.
- **DB-014 — Onboarding acceptance** → DBR-102–104,110. (P0; 15 Dec). Synthetic new/existing users, evidence isolation, Admin review, role activation, return/reject/reopen and expired KYC.
- **DB-015 — Home and exposure** → DBR-019. (P0; 15 Dec). Server-authoritative used/remaining exposure, actions due, pending applications and listing summary.
- **DB-016 — My listings** → DBR-020. (P0; 15 Dec). Owned listings with pagination, statuses, search/filter and server-authorized actions.
- **DB-017 — Listing basics** → DBR-021,023–024. (P0; 15 Dec). Private draft; category, product, buyer/supplier, countries, prohibited goods; live master data.
- **DB-018 — Shipment editor** → DBR-025,027–030. (P0; 15 Dec). Add/remove shipments before approval, goods costs, expected sales, planned starts, validate amounts and quantities.
- **DB-019 — Step plan editor** → DBR-026,028. (P0; 15 Dec). Per-shipment ordered steps, owners, durations, costs, stage tags, counterparties, evidence; template copy if supported.
- **DB-020 — Trade evidence** → DBR-031. (P0; 15 Dec). Buyer purchase order, supplier sales order, certificates and required documents; secure typed evidence.
- **DB-021 — Terms and server calculations** → DBR-029–032. (P0; 15 Dec). Investor share, deposit, minimum contribution, funding target, expected profit and cycle; authoritative limits and precision.
- **DB-022 — Draft persistence and deletion** → DBR-021–022. (P0; 15 Dec). Save/reload, conflicts, unsaved-change guard, ownership and draft-only deletion if supported.
- **DB-023 — Preview and submit** → DBR-032–033. (P0; 15 Dec). Immutable revision preview, validation/exposure, duplicate-safe submit and recovery.
- **DB-024 — Listing review and details** → DBR-034–036,039,041. (P0; 15 Dec). History, return reason, editable returned draft, final rejection, approval and frozen revision.
- **DB-025 — Minimal listing acceptance** → DBR-102,104,110. (P0; 15 Dec). Multi-shipment save/reload/submit, blocked country/product, exposure races, isolation and return/resubmit.
- **DB-026 — Revised terms** → DBR-037–038,040. (P1; 31 Dec). Immutable offer and diff, accept/decline with version and recovery; acceptance requires fresh approval, decline returns listing; expiry.
- **DB-027 — Withdrawal before live** → DBR-040. (P1; 31 Dec). Authorized withdrawal, reason/deadline and final state; no money movement; distinguish staff cancellation.
- **DB-028 — Deposit payment** → DBR-042–043. (P1; 31 Dec). Exact server amount, balance/shortfall, confirmation, durable idempotency and uncertain-result recovery; gated.
- **DB-029 — Shareholder deposit waiver** → DBR-044. (P0; 15 Dec staging / 31 Dec complete). Staff-approved locked waiver, treasury stand-in status; no broker override; staging only until authorized.
- **DB-030 — Funding progress** → DBR-045–048. (P1; 31 Dec). Target, contributions, overdue, funding completion and planned start; no premature purchase.
- **DB-031 — Funding and lifecycle acceptance** → DBR-102,105,110. (P0; 31 Dec). Synthetic deposit/replay/timeout, insufficient funds, restrictions, funding concurrency and expiry; ledger reconciliation.
- **DB-032 — Wallet and statement** → DBR-086–087,092. (P1; 31 Dec). Shared dual-role wallet, balance/holds, paginated history and filters.
- **DB-033 — Top-up** → DBR-088. (P1; 31 Dec). Verified gateway and server-confirmed credit, pending/failure/reconciliation; provider approval prerequisite; no fake credit.
- **DB-034 — Bank destinations** → DBR-089. (P1; 31 Dec). Verified beneficiary and destination selection, masking, ownership and blocked-country checks; confirm contract.
- **DB-035 — Withdrawals** → DBR-090–091. (P1; 31 Dec). Request, history, holds, approvals, payout status, failed/uncertain recovery; provider and authorization required.
- **DB-036 — Wallet acceptance** → DBR-102,104–105. (P0; 31 Dec). Synthetic duplicate/retry, insufficient funds, hold/release, suspension and isolation; exact cents reconciliation.
- **DB-037 — Shipment dashboard** → DBR-050–053,057,059. (P1; 31 Dec). Planned/actual dates, least-advanced stage, assigned actions, late indicators and revised expected dates.
- **DB-038 — Assigned step execution** → DBR-051,054,056. (P1; 31 Dec). Start/complete only authorized broker steps on fully funded listings; evidence, verification, approved skips.
- **DB-039 — Operational evidence** → DBR-055–056. (P1; 31 Dec). Private step documents and proofs, review status and immutable history.
- **DB-040 — Plan change proposals** → DBR-058. (P1; 31 Dec). Live plan change revision, reason and budget diff, independent review; no direct mutation.
- **DB-041 — Expense proposals and tracking** → DBR-061–068. (P1; 31 Dec). Planned/unplanned costs, evidence and review, payment references and shortfalls; no broker ledger posting.
- **DB-042 — Sales and receipt tracking** → DBR-070–075,077. (P1; 31 Dec). Buyer, invoice, receipts and exceptions; authorized evidence submission, staff confirmation separate.
- **DB-043 — Proceeds and overrun visibility** → DBR-068,076. (P1; 31 Dec). Approved within-listing proceeds and overrun status where exposed; treasury authorization staff-only.
- **DB-044 — Incident reporting** → DBR-059–060. (P1; 31 Dec). Lost/seized/rejected/unpaid shipment evidence; track ops write-off/resale/insurance/salvage decisions.
- **DB-045 — Execution acceptance** → DBR-102,104–105,110. (P0; 31 Dec). Synthetic funded-to-sold journey, unauthorized step/wrong evidence, late status, plan revision, expenses and stage/financial gates.
- **DB-046 — Settlement and profitability** → DBR-078–085. (P1; 31 Dec). Read-only actual sales/costs, capital/profit/loss and performance share, approved settlement statement; no posting.
- **DB-047 — Cancellation and refund status** → DBR-049. (P1; 31 Dec). Staff cancellation before goods purchased, refund status, holds and reconciliation; no broker cancellation after live.
- **DB-048 — Notifications and action inbox** → DBR-093–095. (P1; 31 Dec). Registration/review, terms, deposit, steps, late shipment, payouts and settlement; secure links and read state.
- **DB-049 — Account settings and support** → DBR-017–018,099,103,106. (P1; 31 Dec). Profile, consent history, locale, accessibility, session/security actions and support; no sensitive logs.
- **DB-050 — Synthetic demo and staging** → DBR-107,110. (P0; 31 Dec). Isolated synthetic accounts/evidence, no production balances; staging storage/scanner, runtime permissions and deployed revision.
- **DB-051 — Release acceptance** → DBR-100–111. (P0; 31 Dec). Independent staging UAT with Admin/Investor, native builds/signing, HTTPS, device matrix, accessibility, regression, rollback and owner sign-off.

## DBR-A consolidated candidate — 2026-12-12
Auth and onboarding workstream code retained from e53cde20 and 5a94eb35. Shared transport denies staff routes, fences session generation and clears scope on unauthorized; prior nonempty customer identity guard retained. Onboarding mounted only for the current eligible identity using its session-bound repository; sign-out remains available. Company registration and final trader submission remain blocked on approved contracts/deed consent. Exact resolved lockfile and fresh analysis/test/native acceptance pending. No live identity setup, deployment or financial activation.

## DBR Batch 1 synchronization candidate — 2026-12-12
Preserve current main `8f017a01dc8df2a7ffcd88e89aee20490c635e8a` and its pinned CI workflow, exact resolved dependency lock, original workstreams, financial gates and staging UAT. Correct observed parser and lint failures (workflow 48941265006, job 150526547897); replace deprecated radio API with existing dropdown pattern. Uncertain submission no longer attributes a newer application revision to this device; explicit refresh required. Current backend manager.ts supports individual trader payload and independent reviewer approval but no atomic deed acceptance or legal entity/signatory contract. KYC routes support scoped profile, application, legal documents and scanned evidence; migration 058 recovery allows photo ID/address only, not trading evidence. Generic consent endpoints (migration 132/134/135) do not establish approved broker deed binding. Retain company and final trader submission UI blocks; provider setup, renewal/amendments, native signing, staging acceptance and fresh engineering CI outstanding. No acceptance boxes changed.

## DBR Batch 1 security regression candidate — 2026-12-12
DBR-009/018: session lease checks provider identity at request and response boundaries, and access resolution denies stale identity. DBR-012/015/016: final trader submission now fails closed at the repository boundary, not just the disabled UI. Regression tests authored for delayed provider identity change and no deed-less dispatch. Current manager submission contract still lacks approved deed binding; company registration, renewal, profile amendments and trading evidence recovery remain blocked. No acceptance checkboxes changed; fresh CI and staging/device UAT remain required.

## DBR Batch 1 strict-analysis correction — 2026-12-12
Workflow 48996561403 / validation job 150703252481: exact lockfile passed, static analysis failed on one prefer_initializing_formals diagnostic in session_repository.dart:12. Tests and web build skipped. Correct the initializing formal without weakening lint configuration. Observed provider mismatch permanently revokes the lease, including switch-back; extend existing regression to assert no further dispatch. Fresh acceptance required; deed/company gates and all remaining requirements unchanged.

## DBR Batch 1 KYC review tracking candidate — 2026-12-12
Workflow 48996955745 / job 150704524344: exact lockfile, strict analysis and Flutter tests passed at aec647a7ec1e0435b73fc9437f821cbb2c783575; web and native builds pending at inspection. DBR-011/015/016: integrate existing own identity application detail GET /api/v1/me/kyc/applications/:id (kyc-routes.ts and migration 048) for authoritative revision, approval status and submission timestamp. Reject mismatched id, status, version or decision reason instead of combining inconsistent snapshots. Regression tests authored for scoped GET and conflicting responses. No backend or financial changes; no acceptance checkboxes changed. Deed/company, manager history, renewal/amendment, trading evidence recovery, provider and staging/device UAT dependencies remain.

## DBR Batch 1 exact profile read correction — 2026-12-12
Workflow 48997312374 / validation job 150705645069: exact lockfile passed; strict analysis failed on two diagnostics caused by local `countries` shadowing the `countries()` method. Rename local rows; no lint suppression. DBR-017: show server-returned registration number, trading activities, experience, prior shipments and profile version on the existing onboarding profile panel; format approved exposure as exact USD cents using BigInt, reject zero/malformed/unsafe values and do not fabricate used or available exposure. Tests authored for exact formatting and invalid amounts. This is not yet the approved workspace profile page or an amendment workflow. Migration 044 and manager.ts establish approved limit, not an own-account utilization read. Trading evidence recovery and deed/company dependencies unchanged. Fresh acceptance and staging UAT remain required; no acceptance boxes closed.

## DBR Batch 1 approved workspace profile candidate — 2026-12-12
Workflow 48997613757 / validation job 150706614327: exact lockfile passed; analyzer reported 11 cascading parser diagnostics from a malformed exposure formatter insertion at registration.dart:151. Restore exact anchored decimal pattern and remove duplicated snapshot body. DBR-017: approved-only /profile route, generation-bound existing repository, revalidate eligibility before and after own manager profile read, clear data on refresh, no amendment commands or inferred utilization. Add revoked-role and protected-deep-link regression tests. Used/available exposure, trading evidence recovery, approved deed/company, renewal and staging/device dependencies remain. No acceptance boxes closed; fresh CI required.

## Batch 1 integrated and Batch 2 candidate — 2026-12-12
PR #91 merged at ab0c1e1dac05f14e84365b8d284edb6b4ee465ca; exact accepted head 3b03d2051f33ce6f32a3897b23edbc8cc9e6a0b5, workflow 48998057731 4/4 jobs (26/26 tests, strict analysis, web, Android debug, unsigned iOS simulator). Acceptance scope and DBR-009–018 residuals recorded in PR #91 description; all ten remain open, 8/111 accepted unchanged. Supersedes historical synchronization and not-on-main statements above. Post-merge CI 48998982081 and 48998982147 pending at inspection. No staging/device or release acceptance.
Batch 2 DBR-019–041 imports original listings (71a1c14c0981f37907e439d702a0222247700012), planning (ed06f6c4116e90d47d3490b5c7dab8bfac252fd0) and approvals (d440b0bab2793fe921144297eb473636c122a762) feature files, tests and scoped trackers. Preserve current pinned workflows, pubspec and exact lockfile (file_selector already present). Session-bound approved overview, owned list, detail and review navigation wired read-only; both repositories gate mutations and injected writes fail closed. Planning editor, save/review/submit handoff and all mutations remain unmounted/gated pending exact contract and uncertainty recovery acceptance. Latest backend listings.ts and listing-review.ts confirm own list/detail/lifecycle/offers, draft/create/plan/submit/reopen/withdraw/terms commands; list capped at 100, no owned pagination/draft delete; supplier, typed evidence, utilization, exact command outcome, revision history and withdrawal eligibility need reconciliation. No financial policy invention or activation. All 23 tasks remain unchecked; fresh CI required.

## Batch 2 strict analysis and command receipt correction — 2026-12-12
Workflow 48999296866 validation 150711950140: 11 curly_braces_in_flow_control_structures diagnostics in imported files; exact lockfile passed, analysis failed, tests/web skipped. Correct all observed diagnostics without weakening lint configuration. Backend migrations 031/032/042/046 verify save/submit/terms/reopen/withdraw response shapes. Remove attribution of ambiguous submissions and review commands to this client based on a later matching state; require successful command response and exact expected version, and validate identity/status or terms acceptance identifiers where returned. Evidence upload rechecks writer at repository boundary. Current read-only route integration retained; write commands and planning handoff remain gated until test-verified. All 23 Batch 2 requirements and ten Batch 1 residuals remain open; no financial activation or release acceptance.

## Batch 2 protected plan reads and command regression candidate — 2026-12-12
Workflow 48999583687: application presence and validation passed; native acceptance pending. Add protected own saved-draft /plan and /saved-revision routes, current eligibility before/after load, exact saved identity/version/revision/totals and read-only editor/review. No route extras, no write enablement, no fabricated draft. Bind save revision increment and current session after command response; regression coverage for exact submission receipts, stale versions, lost outcomes and revoked sessions. All 23 Batch 2 tasks and ten Batch 1 residuals remain open. Fresh CI required. No financial activation or deployment.

## Batch 2 exact save/terms acceptance and main synchronization — 2026-12-12
49000044663: validation 150714462731 passed exact lockfile, strict analysis (zero issues), 56/56 tests including all eleven new scenarios, and web; iOS 150714462708 passed; Android 150714462816 failed twice during Gradle artifact download with Maven Central HTTP 429 (kotlin-gradle-plugins-bom 2.2.20), not a demonstrated code defect. No dependency change or manual rerun. Synchronize main 8d76af3805f85f496442aa8b0b4386dfefd06bf9 (seven intervening commits; no broker path overlap). Migration 042 accepts terms by reopen + new revision + submit, advancing version by three; decline advances by one. Bind expected version, revision and accepted plan ID to receipt/readback. Add seven save and seven terms regression scenarios. Keep mutations gated pending fresh verification and complete editable handoff; all 23 Batch 2 and ten Batch 1 residuals remain open.

## Batch 2 guarded editor handoff and isolated reopen — 2026-12-12
49000898032 validation 150717200131: exact lockfile passed, strict analyzer found one curly_braces_in_flow_control_structures diagnostic in batch2_command_receipt_test.dart:150; tests/web skipped. Correct actual lint. Reopen-only live app transport allowlist (non-financial lifecycle change) based on previously successful 56/56 test run 49000044663; terms and withdrawal separately disabled at repository and UI. New in-memory current-session, exact-version /edit-plan handoff and confirmed-save return path authored, still gated by read-only planning and listings repositories until save tests pass. Reject atomic replacements of unsupported saved terms metadata, supplier, certificate, step assignment/template/optional evidence, or evidence purpose. Four unauthorized route widget tests and two safety regression tests added. No financial activation; all 23 Batch 2 tasks and ten Batch 1 residuals remain open. Fresh acceptance required.

## Batch 2 isolated draft-save candidate — 2026-12-12
49001263572 validation 150718499078 passed exact lockfile, zero analyzer issues, 76/76 tests including save/terms/deep links, and web; iOS 150718499013 passed; Android 150718498973 failed Maven Central HTTP 429 twice resolving Kotlin BOM, not a proven code defect. Synchronize main 50a521bc90ef0370418e2a191fc1df824c24d018 (seven intervening Investor commits, no broker overlap). Enable only versioned atomic plan PUT in app candidate after save regression acceptance; upload/submit separately blocked at repository/UI/transport, draft creation and alternate listing PUT blocked. Bind saved review to same session and exact save receipt, keep direct plan view read-only, reject unsupported metadata before editable handoff and again at save. Add synthetic app widget flow and save-only isolation test. All 23 Batch 2 tasks and ten Batch 1 residuals remain open; fresh CI and native acceptance required. No staging/production writes or financial activation.

## Batch 2 positive widget-flow rendering correction — 2026-12-12
49003627969 validation 150726023256: exact lockfile and strict analyzer passed (zero issues), 77/78 tests passed; positive draft editor/save/receipt-bound review widget test failed with five Flutter ListTile ink/background assertions inside decorated shipment-step panels. Web skipped. Wrap each verification CheckboxListTile in a transparent Material ancestor locally; preserve widget test, command gates, pinned CI and dependencies. Android 150726023181 and iOS 150726023218 in progress at inspection. No further command enablement until fresh acceptance. All 23 Batch 2 requirements and ten Batch 1 residuals retained; no staging or production writes, financial activation or deployment.

## Batch 2 draft creation, submission and revised terms — 2026-12-12
49003908396 at 6c2f8ee98147ddc9f46fa39c5fe183267f483558: all four jobs passed (presence 150726946098, Android 150727022246, iOS 150727022294, validation 150727022296 exact lockfile, zero analysis issues, 78/78 tests including positive save-review flow, web). Prior Maven HTTP 429 resolved without dependency changes. Migration 030 draft create returns id/reference/status/version without idempotency: require exact initial version, new identity, owned detail readback, zero revision; retain uncertain creation in session repository across BLoC remount, explicit recovery acknowledgement only. Connect create, submit and terms-response independently allowlisted; terms acceptance remains server independent approval; verify accepted_version_id and comparison availability. Upload and withdrawal remain disabled, no financial activation. Five creation regressions and expanded positive widget submission scenario authored. Session-only recovery is not durable across sign-out/restart; owned list cap remains. All 23 Batch 2 and ten Batch 1 residuals remain open; fresh CI, staging UAT and release gates required.

## Batch 2 requirements reconciliation and evidence contract hardening — 2026-12-12
49005620366 at 7a59dc369ba44a39014a6f1f94d6d4b10a2204f0: validation 150732467761 exact lockfile, zero analyzer issues, 83/83 tests and web passed; iOS 150732467754 and presence 150732391217 passed; Android 150732467730 running at inspection. Five draft creation, seven revised terms and extended positive save/review/submission widget cases passed.
Synchronize main 6c331af1dc828d4edb04164f227389c3f533f111 (six intervening Investor commits, no broker overlap). Scoped 03–05 trackers reconciled below. Generic evidence contract verified in kyc-routes.ts, kyc-evidence.ts and migration 027: application.submit permission, encrypted storage, configured scanner, exact clean status and document/version IDs. Add additional permission check, both ID checks and nine synthetic regression scenarios. Keep upload disabled in app pending verification and uncertainty recovery (058 recovery only photo_id/proof_of_address). Explicit expired offer message. No withdrawal eligibility read model, no typed evidence, no durable create idempotency, no invented policy. All 23 requirements and ten Batch 1 residuals remain unchecked. Fresh CI and staging/device UAT mandatory.

## Batch 2 backend read-contract audit and approved deposit — 2026-12-12
49006321520 at c57f148479fc61d282a6cbb118a68eba4cc558ae: all four jobs passed, presence 150734651183, validation 150734694208 exact lockfile, strict analysis zero issues, 92/92 tests (nine evidence scenarios) and web, Android 150734694221, iOS 150734694255.
Main 6c331af1dc828d4edb04164f227389c3f533f111 synchronized at inspection. Verified kyc-routes.ts/app.ts and migration 058 recover only photo_id/proof_of_address; general documents list lacks clean version IDs. Generic evidence remains gated; no inferred recovery. manager.ts exposes approved limit only, migration 145 treasury exposure and cancellation read models staff-only, listings.ts own list LIMIT 100 and own detail current revision only. Public discovery pagination is not owned pagination. Migration 046 lifecycle has status/time only and withdraw rejects ANY historical contribution; funding.ts net raised/remaining cannot establish eligibility, even zero. application-comments.ts registration comments are not listing reviewer history. Migration 033 review-request is mutating recovery, not read-only or submission receipt attribution. Do not call staff APIs, invent financial policies or add migration identities in this broker-only PR. Safe DBR-041 approved deposit/waiver display from own GET /api/v1/listings/:id/funding, validated owned approved revision, identity, exact target, cents, waiver and current lifecycle/session recheck; missing disclosure unavailable, never inferred; no payment or withdrawal command. Eight synthetic regression cases authored, fresh CI required. All 23 Batch 2 requirements and ten Batch 1 residuals remain open; mandatory browser/staging/device/release gates unchanged.

## Batch 3 consolidated candidate — 2026-12-12
Batch 2 PR #95 merged 18250dc4c5e7e35a554a35983bf16ccc7a164fb8 after owner approval 7657283139 and 100/100 tests/all four CI jobs; 33 Batch 1/2 residuals retained. Base 7622786e407d5bf2605f642b11d7cb3df569e290. Post-merge 49009167631 presence passed, validation/native running at inspection; 49009167601 PG18 and browser-policy and Admin browser passed, Investor browser 150743944927 failed exclusive contribution lock test (9/10), shared browser running; retain blocker and do not modify Investor or browser PRs. Import existing funding ba56f3a73772a1f03166d96d0216defb179e48b5 and operations 458d6aad89310be569523addb1a9b857506cfeba feature code/tests/scoped trackers, no original branch changes, no dependency or CI changes. Protected session actor-scoped funding and live shipment routes; read-only deposit/execution repository and transport gates default closed; no secure-storage access on gated funding load. Bind funding approved revision/target and session. Read effective step owner/sequence/duration and nullable derived stage; fail closed for new steps not present in approved detail until effective amendment evidence read integrated. No history-only attribution of ambiguous operations commands. Current amendment/incident APIs exist but require contract/evidence/idempotency work; no proposals or staff mutations enabled. All DBR-042–060 remain open; existing 33 residuals, browser acceptance, staging UAT, legal/financial gates retained. Fresh CI required.

## Batch 3 effective shipment read — 2026-12-12
49009690858: Android 150745627159, iOS 150745627104 and presence 150745577048 passed; validation 150745627172 15 lint diagnostics corrected (13 braces, two interpolation); tests/web skipped. Batch 2 postmerge 49009167631 all four passed; 49009167601 PG18/policy/Admin browser passed, shared browser 150743944898 two ambiguous Reason(required) selectors and Investor browser 150743944927 exclusive contribution lock failed; separate consolidated acceptance blockers. Integrate migration 065 effective snapshot, amended step ID/owner/sequence/duration/mandatory evidence, server schedule/late flags, takeover and first 100 amendment/incident records, exact plan/execution revision recheck and session gate; no inference of execution eligibility from aggregate funding. New read and disabled mutation tests authored. Full history pagination, typed evidence, proposals, payment durability, authorization, staff decision and UAT residuals retained. No checklist closure or financial activation.

## Batch 3 history paging and session acceptance — 2026-12-13
49012106919 at 481851792ea9c01af20e52b089464b33d14e33c0 passed all four jobs: presence 150753601841; validation 150753648082 exact lockfile, zero analyzer issues, 114/114 tests and web; Android 150753648116; iOS 150753648074. Synchronize main fb53f3b7e55062322ac883d33949c2e02fb0bfa6 (21 intervening commits, no broker overlap). Migrations 146/147 backend hardening and expense evidence only, not general step evidence. Shared offset paging (100 per list, independent flags), re-read prefix, reject duplicate/changed snapshots, exact funding target and final execution/session/manager preflight. New repository and route tests authored, all writes remain disabled. Offset API has no immutable snapshot token; concurrent changes may require refresh, no guarantee of atomic cross-request history. Retain 19 Batch 3 and 33 earlier residuals and both separate consolidated browser blockers 150743944898/150743944927. No deployment or financial activation.

## Batch 3 funding and proposal contract checkpoint — 2026-12-13
49018504765 at 055620b6ab5d165c4012e3f099dff3caa71ed310 passed all four jobs: presence 150774245691; validation 150774295225 exact lockfile, strict analysis zero issues, 125/125 tests, web; Android 150774295126; iOS 150774295201. Synchronize main e3997b74bbb9464411ece968c0472f677f21222c (six Investor-only commits). Funding read manager eligibility before/after, exact waiver/stand-in checks, receipt persistence readback identity, positive funding route and synthetic storage recovery regressions authored. Backend funding.ts manager deposit accepts amountCents and idempotency key but not approved revision; no enablement. Migration 065 and amendments.ts require exact planRevision/executionVersion for amendments, actor-scoped idempotency for both proposals, clean owned amendment_evidence or incident_evidence; incident API lacks version precondition. Current KYC upload types (incl expense_evidence from 147) do not include amendment/incident evidence; 058 recovery identity/address only. No fabricated evidence ID, no staff endpoints, no automatic replay. Native encrypted-store crash/cross-process/web persistence unverified; synthetic adapter tests are not device acceptance. All 19 Batch 3 requirements and 33 earlier residuals retained, separate browser blockers 150743944898 and 150743944927 retained, no financial or execution activation.

## Batch 3 proposed engineering acceptance checkpoint — 2026-12-13
49019553553 at 117335bf04107e105020217c6f288fe8dfca7624 passed all four jobs: presence 150777651134, validation 150777698520 exact lockfile, zero analysis issues, 142/142 tests and web, Android 150777698414, iOS 150777698498.
Migration 065 and shipment-response-contracts.ts provide exact before/after snapshots, base/applied revision, cost-change flag, incident kind/proposed outcome/status/reason/version and evidence IDs. Add typed historical comparison, exact BigInt planned cost difference, added/removed/changed steps, incident read-only disclosure and approved skipped-step semantics. Nine new tests authored; fresh CI required. Incident status not proof of financial settlement; no ledger/financial resolution details inferred. All 19 requirements remain open, 33 earlier residuals retained. See scoped trackers for complete residual register. No financial command, amendment/incident proposal, execution activation, deployment or migration. Browser blockers 150743944898 and 150743944927 retained, staging/device UAT mandatory.

## Batch 3 final candidate preparation — 2026-12-13
49020425242 at 3355a016fdc803e3b794f18b9fb7c23f01a8e441 passed all four latest-attempt jobs: iOS 150782890482 (exact lockfile and Xcode simulator Runner.app), presence 150782891553, validation 150782892371 (151/151 tests, zero analyzer issues, web release), Android 150782942769. Original iOS 150780567414 failed dependency resolution; logs BlobNotFound, retry passed unchanged, exact original cause unconfirmed.
Synchronize main 7fef865d08f60ff7fd244d9ac3b8d2e34c18ddde (three intervening commits, no Deal Broker overlap; migration 148 Investor verified bank pagination, wallet/backend and Investor/Admin only). One positive protected amendment comparison and incident decision widget regression authored, validates expanded exact cents, base/applied revisions, before/after step labels and financial nonauthorization notices using synthetic GET-only fixtures. Expected 152 tests; exact-head fresh CI required before owner acceptance. All 19 Batch 3 and 33 previous residuals remain open; no checklist closure, write gates enabled, deployment, live migration or financial activation. Browser blockers 150743944898 and 150743944927 and mandatory staging/device UAT retained.

## Batch 4 independent development candidate — 2026-12-13

Base main `17cae58b20253b10eaba3f4e90ce0c01356dfeab`. PR #99 remains a separate merge phase; Batch 4 imports only the expense, sales and settlement feature modules, tests and scoped trackers from the three retained branches. No old workflow or pubspec changes. Existing pinned lockfile retained. Expense and sales command repositories default disabled, ambiguous invoice readback is not treated as a successful submission. No production routes or writes wired pending Batch 3 integration and verified broker authorization/contracts. Current backend has typed expense and sales evidence, receipt correction/pagination and proceeds/overrun reads; category/account discovery and authoritative broker settlement reads remain outstanding. DBR-061–085 all open, previous 52 residuals and 25 backend residuals preserved. Fresh draft CI required; no merge, staging, financial activation or acceptance checkbox changes.

## Batch 4 development iteration 2 — 2026-12-13

Workflow 49035779203 at acd4acea6a443a0abc347e1c8056eb2dcdf738d7: native policy job 150830219058 selected sensitive Web/Android/iOS, no deferred builds; validation 150830267848 passed exact lockfile and failed strict analysis with 20 diagnostics (braces, interpolation, deprecated DropdownButtonFormField.value); tests and builds skipped. Correct observed diagnostics without lint suppression. Expense reads require approved active manager before and after, approved plan binds owner party; read-only expense/sales BLoCs do not access command storage or advertise write eligibility. Signed overrun capital matches current response contract. Four synthetic expense regressions authored; fresh CI required. Migration 147 supports expense_evidence with application.submit and active manager; ownership, storage/scanner and uncertain upload recovery remain to verify before enablement. Migration 057 expense_read is limited to 100 without offset; do not invent pagination or totals. PR #99 still unmerged; no runtime route changes. All requirements and residuals remain open; no merge or financial activation.

## Batch 4 development iteration 3 — 2026-12-13

Verified 49036210516 at 5a8b5a10a969c034915894a1fae83577e04b99ae: native-policy 150831620734 selected Android only (Web/iOS deferred, ordinal 2); validation 150831677579 exact lockfile, strict analysis zero issues, 124/124 Flutter tests including all four expense regressions passed; Android job 150832140957 compiling at inspection. Investor 49036210512 and 49036210483 policy gates passed as not applicable. Migration 067 overrun read provides shipment, version, evidence and server amounts; verify displayed offset history prefix before and after new page, reject changed revisions/duplicates/changed totals/no progress, validate approved budget identity and exact amounts before and after reads; signed quote available capital per schema. No atomic snapshot guarantee. Typed expense evidence request/receipt preparation mirrors migration 147 and kyc-evidence.ts metadata, file signature and size constraints; no upload transport or recovery invented, all writes disabled. Seven synthetic tests authored, fresh CI required. Current public meta/categories exposes product_categories, not expense_categories; staff master data is not a broker selector. Expense read still capped at 100 without offset. PR #99 unmerged; no runtime route integration or requirement closure. Retain all 111 parent requirements, 52 prior residuals, 25 backend residuals, browser/staging/device/policy gates and original migrations/branches. No deployment or financial activation.

## Batch 4 development iteration 5 — 2026-12-13

At b851a7e92a4da3f6fd6bde8f8bddf11755317488, workflow 49037013511 policy 150834201725 selected iOS only (ordinal 3); validation 150834304588 exact lockfile, zero analyzer issues, 131/131 tests including seven additional expense regressions passed. iOS job 150834773640 still running at inspection; Web/Android deferred. Investor 49037013600/49037013544 gates passed as not applicable. Prepare protected sales reads: approved manager before/after, owned approved revision, stable sale collection status and proceeds totals, re-read actor-filtered history prefix, detect duplicate/changed/no-progress pages, label histories as restricted. Proceeds source receipt pages share offset with utilization pages; compare totals across offsets and source receipt page only at identical offset. Shared evidence signature validation used for sales request preparation; no upload activation or recovery invented. Migration 058 KYC recovery only returns photo_id/proof_of_address, not expense evidence; sales binary retrieval requires known scoped identifier and does not recover unknown upload outcomes. Expense categories and receiving accounts remain staff scoped; no alternative staff calls. Settlement authority remains blocked. Six new synthetic sales regressions authored; fresh CI required. Prepared integration candidate synchronizes main 62098024bfc31a37750d231f5132bafa8f1ea812 (24 additional commits, broker subtree unchanged at merge base). Preserve all 111 requirements, 52 prior residuals, 25 backend residuals, policies, original branches, migrations, staging/device and browser gates. All financial writes remain disabled; PR #99 untouched. No acceptance checkbox or release changes.

## Batch 4 development iteration 6 — 2026-12-13

Workflow 49037013511 at b851a7e92a4da3f6fd6bde8f8bddf11755317488 passed exact lockfile, zero analyzer issues, 131/131 tests and iOS job 150834773640 (Runner.app); final gate 150837036456 intentionally deferred. Attached existing synchronized commit 41b139771e0388160b9f84c41ec3e72a56691c77 without recreation. Fresh 49038232451 selected Web only (policy 150838178398, ordinal 4); validation 150838226354 lockfile, analysis and test steps passed at inspection; exact test logs and Web build pending. Investor policy gates 49038232499/49038232578 passed as not applicable. Prepare settlement diagnostics using original approved goods plus original steps per migration 065 listing_plan_totals (exclude live-added steps), authoritative collection closure and matching invoice projection, ledger-backed expense payment reconciliation, manager revalidation, signed overrun capital, expected/actual escrow cross-check and actor-filtered collection history notices. Approved skipped steps require server status plus reason. Six additional synthetic settlement tests authored; candidate unverified. Cash comparison only, not approved net profit, allocation, or settlement eligibility. No staff endpoint use, no writes, no invented recovery/category/account or settlement API. Synchronize main fdfc152e13b8d0d49804e5a0153db3dbd6353bf7 (four additional commits, Investor-only; Deal Broker subtree unchanged). All 25 Batch 4 parent tasks remain open; preserve 111 parent requirements, 52 prior broker residuals, 25 backend residuals, original branches, migration identities, policies, browser acceptance and staging/device UAT. PR #99 untouched. No merge, release or financial activation.

## Batch 4 runtime integration — 2026-12-13

At 28e71206d937371e2a1fca727234919a5b41f61c, workflow 49038601562 passed exact lockfile, strict analysis zero issues and 143/143 tests (six settlement regressions) in job 150839422228; Android job 150839990266 built app-debug.apk; policy 150839370837 selected Android only, gate 150841845777 intentionally deferred. Investor 49038601556/49038601780 passed. PR #99 independently merged; preserve Batch 3 main and all 52 retained residuals. Reconcile canonical tracker append-only Batch 4 history, integrate protected expense/sales routes from shipment execution and listing completion/history navigation through current approved-session actor resolver; repositories default closed and transport callbacks throw, no evidence/category/account selector enabled. Four new locked-route regressions authored. Synchronize main f311fec1b3209af15876a97139dc9bd985e4f2ec without overwriting merged Batch 3. Fresh CI required; all 25 Batch 4 parent requirements remain open. No settlement approval or allocation, deployment, migrations or financial activation.

## Batch 4 runtime regression correction — 2026-12-13

Exact HEAD afc46670d1f0438c1f9a60067c33758f97d643d9, workflow 49042735811: policy 150852813100 selected all three sensitive platforms, validation 150852894807 exact lockfile and strict analysis passed; 198 tests passed, one existing Batch 3 amendment comparison widget failed because tap hit bottom language selector after additional navigation rows. Ensure target is visible before tap; preserve assertions. Builds skipped after failure, not accepted. Investor 49042735814 and 49042735820 passed. Add five synthetic authenticated expense/sales/history, wrong-owner and replaced-session widget regressions; hide stale expense snapshot during refresh and guard rendered financial views against invalid session; honest read-only notices. Distinguish original approved budget excluding live-added steps from recorded planned step costs, not effective amended budget; one additional domain regression. Fresh exact-head CI required (205 expected tests). Reverified current category and receiving-account discovery are staff scoped, KYC recovery limited and unknown sales upload outcomes unresolved. No unauthorized APIs or mutations. Complete effective amended financial statement, backend recovery, settlement authority, browser and staging/device acceptance remain outstanding. Preserve all 111 requirements, 52 broker residuals, 25 backend residuals, original branches, migrations and policies. PR remains draft. No financial activation.

## Batch 4 completion and amended budget verification — 2026-12-13

Exact HEAD b455ed973b2b8ff3fdd8d64c32eb42a1d0b61b50 workflow 49043242589: policy 150854451861 selected Web only; validation 150854485871 exact lockfile, zero analyzer issues, 204/205 tests. Previously failing amendment comparison and all five authenticated runtime regressions passed. Sole failure was test fixture Map<String,String> null assignment at batch4_expense_consistency_test.dart:24, not a production budget failure. Replace the added step with identical fields absent amendment_origin_id to retain the provenance assertion; no assertion weakened. Web skipped on failure, Android/iOS deferred. Investor 49043242583 and 49043242584 passed not applicable. Verify effective amended shipment budget against matching execution and amendment plan revision, exact step IDs, amendment provenance and integer/string cents, skipped zero-cost consistency; display original vs effective budget and paid variance separately, preserve nullable derived stage and source receipt truncation. Three new synthetic tests (positive completion route and two effective budget checks) authored; expected 208 tests, fresh CI required. Non-atomic double read; no authorized settlement or profit allocation, no staff API, no financial commands. Category/account discovery and uncertain evidence recovery unresolved. Synchronize main 397f391f09b79159945bcc75ea8b79a025be8a4b (11 additional commits, no Broker overlap). All 25 Batch 4 parents remain open, 111 requirements, 52 broker residuals, 25 backend residuals, policies, migrations, original branches, consolidated browser and staging/device UAT retained. No deployment, live migration, ready-for-review or financial activation.


## Batch 4 shipment expense effective budget — 2026-12-13

Exact HEAD 44f75946f7d881117d478ff74c2068963345a35f workflow 49044064035: policy 150857110183 selected Android only (ordinal 8); Web and iOS deferred. Validation 150857208019 passed exact lockfile, zero analyzer issues and 208/208 tests, including completion route and effective budget regressions. Android 150857792983 was running at inspection. Investor 49044064014/49044064045 passed non-applicable policy gates. Main 397f391f09b79159945bcc75ea8b79a025be8a4b synchronized (0 behind). Reuse completion effective budget validator in shipment expense reads (DBR-061/066/069), bind owned approved plan and current actor, recheck execution/amendment projections and plan, separately disclose effective budget and paid variance. Two additional repository/BLoC tests and expanded authenticated expense route assertions authored; expected 210 tests, not yet verified. Double-read checks are not atomic. All 25 Batch 4 requirements remain open; category/receiving account discovery, evidence recovery, expense/invoice/receipt/proceeds writes, authoritative settlement eligibility/proposal/allocation/payment and full histories remain blocked or partial. Preserve all 111 requirements, 52 Broker residuals, 25 backend residuals, original branches, migrations, policies, consolidated browser acceptance and staging/device UAT. No financial activation, deployment, ready-for-review or merge.


## Batch 4 independent source receipt history and paid expense integrity — 2026-12-13

Prior exact HEAD cb036b82d80dae92f61c8f663648cff484ac6c4a: workflow 49044720466 policy 150859369764 selected iOS only (ordinal 9); validation 150859419900 exact lockfile, zero analyzer issues, 210/210 tests. iOS 150859939706 running at inspection; Web/Android deferred. Previous Android 150857792983 cancelled and policy gate 150859256561 failed due to cancellation, not proven source failure. Investor 49044720461/49044720438 passed. Reuse existing ledger-backed expense page verification in expense read, independently paginate posted source receipts using migration 061 receiptsHasMore, validate row identity and signed exact-cent arithmetic, re-read receipt/shortfall first pages and source history prefix. Expose read-only per-source received/reserved/consumed/available balances with independent pagination (DBR-065/066/069/073/074/076/077). Four new synthetic regressions authored; expected 214 tests, fresh CI required. Synchronize main 2bd7e04da817edeb3803fb15ecd8c5c21f1268ca, five intervening Investor-only commits; no Broker overlap. Current backend expenses.ts/sales.ts/proceeds.ts verify proposal/receipt/proceeds contracts; staff-only expense categories/receiving accounts and settlement-diagnostic-routes.ts remain blockers. Unknown evidence upload outcomes and durable invoice recovery remain unresolved; no broadened authorization, staff fallback, policy invention or write gate enabled. All DBR-061–085 remain open with all 111 requirements, 52 prior Broker and 25 backend residuals, migration identities, original branches, consolidated browser acceptance, staging/device UAT and financial safeguards retained. No merge, ready transition, deployment, live migration or financial activation.

## DBR-009–011 local engineering checkpoint — 2026-12-17

Branch `feat/deal-broker-dbr-009-011` from `integration/deal-broker-batch4` (da0dd1d4). Local only (Flutter 3.50.2): exact lockfile, `flutter analyze --no-pub` 0 issues, `flutter test --no-pub` 269/269 (219 baseline + 50 new), release web build. No GitHub Actions run; boxes stay unchecked until CI, PR review and the evidence above.

- DBR-009: provider-neutral `AuthGateway` with Firebase adapter (config only from build defines; none committed), Google cancellation vs failure, token freshness matching the backend 900 s `iat` window (reuse below 10 min, one forced refresh, fail closed), generation-scoped lease revocation on account switch/A-B-A, durable logout marker store, sanitized failure reasons (unverified email, 503 key-service outage, revoked session).
- DBR-010: shared-party account creation via `/api/v1/auth/register` with lost-response (409 `identity_conflict`/ineligible) recovery, name rules matching the contract, explicit Deal Broker role selection for customers without a manager role or registration, pure role policy (pending/rejected → onboarding, suspended party/role → suspension gate, revoked/unknown/staff → locked; KYC or investor permissions never grant broker access), AccountEntry and RoleSelection BLoCs.
- DBR-011: `IdentityVerificationStage` plan reusing approved party KYC (no new identity_kyc, evidence or party), start only when `not_submitted` without an application, read-only review, final rejection, renewal blocked; repository refuses duplicate identity applications before dispatch.
- Outstanding: real Firebase projects/native provider config (Android SHA, iOS URL scheme, web authorized domain), KYC renewal submission contract (`kyc_submit_identity` accepts identity_kyc only), backend role-selection/role-request endpoint (role intent is client routing only until manager_registration), server-side revocation propagation tests, translation review, CI, device/browser and staging UAT.

## DBR-012–015 local engineering checkpoint — 2026-12-17

Branch `feat/deal-broker-dbr-012-015` from `feat/deal-broker-dbr-009-011` (a0ee90a2). Local only (Flutter 3.50.2): exact lockfile, `flutter analyze --no-pub` 0 issues, `flutter test --no-pub` 301/301 (269 baseline + 32 new), release web build, native-acceptance node test 11/11. No GitHub Actions run; boxes stay unchecked until CI, PR review, scanner/staging evidence and Admin review UAT.

- DBR-012: individual trader form validated against `POST /api/v1/me/manager-applications/:id/submit` (migration 028/041 `manager_submit_registration`): trading name, registration country, optional registration number, activities, experience, prior shipments, clean `trading_profile` version and explicit declaration; exact payload builder.
- DBR-013: company path (legal name, entity type, commercial registration number, signatory) with validation and device-saved progress. Submission fails closed: the manager submission body is closed (`additionalProperties: false`) with no entity, signatory or company-evidence fields.
- DBR-014: private owner-scoped uploads via `POST /api/v1/me/documents` (PDF/JPEG/PNG, 1 B–5 MiB, synchronous ClamAV scan); classified failures (unsafe document, scanner/storage unavailable, rate limit, signature mismatch, unverified, uncertain), user-initiated retry only, per-type progress, versioned replacement keeping the prior clean version.
- DBR-015: deed/agreement gate implemented on the existing legal consent API (migrations 132/134, `GET /api/v1/legal/:code`, `GET|POST /api/v1/me/consents`): agreement code from `DEAL_BROKER_AGREEMENT_CODE` build define, read-before-accept, per-revision idempotency key, receipt bound to document id and content hash, re-read confirmation. Submission requires accepted current revision, fresh version match and immutable receipt (applicationId, version+1, submitted, revision, approvalRequestId); no automatic replay, explicit re-read on uncertain outcome. Tracking of draft/submitted/under review/returned (reason)/rejected (final)/approved/active.
- Outstanding: no published Deal Broker agreement (no code configured, so submission stays disabled), consent is not atomically bound to the manager submission on the server, no backend company contract, no own read for `trading_profile` versions (lost upload responses need re-upload; orphaned objects need reconciliation), no server-side draft save (progress kept in device secure storage; not on web), no manager application detail/history read, KYC renewal, Arabic review, CI, scanner, device/browser and staging UAT.


## Batch 4 continuation — 2026-12-18

Draft #209 from merged #118/main `93cf8c11c57db42eedb43f6669c12423ff6aeb92`; B01 #192 R012 comment 7816055669 and consumer handoff 7834711018. DBR-064/065/066/069: reuse existing 057 first-page and 170 manager-scoped cursor contracts with a Load more expenses control, prefix/actor/plan revalidation, whole-shipment paid-total checks and cross-page duplicate expense/payment rejection. No staff fallback, proposal activation, financial gate or SQL/API change. Exact initial head `8d6de3dd8c2850e0f9fc2e429bb55a428c47ce8d` workflow 50255436242 validation 155000902359 passed lockfile and analysis; 314/315 tests passed including all five new cursor regressions; one existing widget assertion matched the previous provenance label. Update assertion to the new explicit non-server-total label, preserve all other assertions; fresh CI required. Migration 214 internal withdrawal fence only; R018 reserves 231 for separate writer actor locks, not accepted. DBR-061–085 remain open, all 111 requirements, 52 prior Broker residuals, 25 backend residuals, migration identities, policy, browser and staging/device gates retained. No merge, deployment, live migration or financial activation.
