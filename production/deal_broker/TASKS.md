# SHEHNAT — Deal Broker App development tracker

Last reviewed: 2026-12-11. Baseline main: `02a25b4701f015ee7c919e80a5b0ef55d68fc6d9`.

## Scope and status

Production Flutter app for iOS, Android and web under `production/deal_broker`. Deal Broker is called manager/company in legacy APIs. 111 application tasks tracked; foundation implementation exists on the development branch. Acceptance and merge status are recorded separately below. Backend availability is not client implementation or release acceptance. Mark a task complete only with code, applicable tests, verified CI and evidence; separately record staging/device UAT and policy blockers. Update this tracker after each work package.

- 15 December 2026: minimal app — foundation, authentication, onboarding, dashboard, listing/shipment planning, submission and status, staging acceptance. At risk.
- 31 December 2026: complete app — remaining workflow, financial views, operations, reports and acceptance. Target, not achieved.
- P0: DBR-001–033, review/status needed for minimal scope, security and release acceptance. Sequence remaining modules by backend readiness and confirmed milestone scope.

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
