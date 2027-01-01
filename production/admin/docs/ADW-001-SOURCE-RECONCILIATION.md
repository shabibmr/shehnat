# ADW-001 — Source reconciliation checkpoint 01 (2027-01-01)

Status: **PARTIAL — source inventory and traceability authored; acceptance open.**

## Pinned evidence and limits

- PR #242 initial head: `4106ddc8a02614e86bec08348777e96195688826`; target `ui-by-claude` at `105f9f285499286c9aa829247dde4b2c8a05d549`; main at `93cf8c11c57db42eedb43f6669c12423ff6aeb92`.
- [Branch comparison](https://github.com/shabibmr/shehnat/compare/93cf8c11c57db42eedb43f6669c12423ff6aeb92...105f9f285499286c9aa829247dde4b2c8a05d549): target 412 ahead, 231 behind; compare API returned 300 files (not exhaustive). Do not merge/rebase divergent branches or replace newer commands without authorization.
- [Legacy register](https://github.com/shabibmr/shehnat/blob/105f9f285499286c9aa829247dde4b2c8a05d549/production/admin/TASKS.md) has 102 distinct ADM IDs, 57 historically checked and 45 open. [New register](https://github.com/shabibmr/shehnat/blob/4106ddc8a02614e86bec08348777e96195688826/production/admin/TASKS.md) has 61 distinct ADW IDs, all open.
- On both pinned refs, Admin App.tsx blob `3af553c67fb951f0b3a879f3f5fd91f99a11e83f` and Layout.tsx blob `8ec456be4de259126dbea206e5b622c79f2b7a31` match. App has existing approval, KYC, broker registration, listing review/list/detail, rejected, shareholder, sales, overrun, Treasury, manual top-up, bank account, settings, staff directory, brokers, audit and notifications routes; landing redirects to first available route. No dedicated Investor hub, dashboard, active Deal hub, consignment directory or Accounting route in this router.
- Directory inventories inspected for Admin pages/api/components and backend src on both refs. Admin page filenames match; API and component trees differ (target contains settlementDiagnostics.ts and TreasurySettlementDiagnostics.tsx absent from main listing). Client.ts differs (target `4732146499196071a37da574d582c7fbef41c4de`, main `311626d96e45c00e776673d1a87f75615013cde3`); app.ts differs (target `35caef05aaab20cd21d75f8c290f9ee07e759119`, main `d5cba685391242f4817a04fede86856f0a8d85aa`). Kyc-admin.ts differs despite identical route names.
- Matched blobs for admin-iam.ts, admin-deal-brokers.ts, master-data.ts, admin-batch2-read-models.ts, listings.ts, shipment-execution.ts, treasury.ts, investor-funding.ts, financial-reporting.ts, admin-audit-inbox.ts and bank-accounts.ts. Matching source is not proof of acceptance or identical dependencies.
- Source links: [target Admin](https://github.com/shabibmr/shehnat/tree/105f9f285499286c9aa829247dde4b2c8a05d549/production/admin/src), [main Admin](https://github.com/shabibmr/shehnat/tree/93cf8c11c57db42eedb43f6669c12423ff6aeb92/production/admin/src), [target backend](https://github.com/shabibmr/shehnat/tree/105f9f285499286c9aa829247dde4b2c8a05d549/production/backend/src), [main backend](https://github.com/shabibmr/shehnat/tree/93cf8c11c57db42eedb43f6669c12423ff6aeb92/production/backend/src). Paths in table are relative to these directories. API paths below omit /api/v1. Files only observed in directory listings are candidates, not verified implementations.
- No runtime/CI tests executed; initial PR/push workflow queries returned no runs. This is a read-only source review, not engineering or release acceptance. No production code, migrations, financial gates, or legacy source changed.

## ADW task-level inventory

P = partial/reuse candidate; G = route/projection gap observed in inspected source (not proof of global absence); U = unresolved contract or test evidence; B = policy/financial dependency. No ADW item is accepted. Next pass must follow actual route registration, schema, permission, SQL grants and test assertions; reconcile changed blobs before proposing implementation.

| Task | State | Source candidate/observation | Remaining evidence or gap |
| --- | --- | --- | --- |
| ADW-001 | P | App.tsx; Layout.tsx; API/route inventories below | Finish changed-blob semantic review, exact contracts, commands and test evidence; this checkpoint is not acceptance |
| ADW-002 | P | App.tsx; Layout.tsx | Entity sidebar and permission-aware deep links; preserve old routes |
| ADW-003 | P | Layout.tsx; ApprovalsPage; client.ts | Common hub/directory/detail/report shell and session isolation tests |
| ADW-004 | G | Layout.tsx AdminLanding redirects | Authorized dashboard and authoritative projections |
| ADW-005 | P | ApprovalsPage; notifications API | Aggregated permission-scoped alerts; no inferred zero |
| ADW-006 | G | KycReviewPage; staff/kyc/:id | Investor aggregate hub contract and UI |
| ADW-007 | G | KycReviewPage only registered route | Investor search/pagination and party-scoped directory contract |
| ADW-008 | P | KycReviewPage; kyc-admin.ts; bank-accounts.ts | Investor 360 identity, evidence and bank access; KYC blobs differ |
| ADW-009 | G | financialOverview.ts; financial-reporting.ts | Investor-scoped participation and realized returns projection |
| ADW-010 | G | financial-reporting.ts; investor-funding.ts (own wallet) | Staff investor-scoped ledger/receipt transaction read |
| ADW-011 | G | financial-reporting.ts | Investor-specific statement and report authorization |
| ADW-012 | U | kyc-admin.ts staff review routes; admin-iam.ts | Direct staff create actor/identity/consent command not established |
| ADW-013 | U | kyc-admin.ts staff KYC document read | Staff upload command, provenance, scan, separate review not established |
| ADW-014 | B | investor-funding.ts own wallet top-up routes | Approved direct investment command/consent, exact cents, idempotency and gates |
| ADW-015 | P | DealBrokersPage; admin-deal-brokers.ts | Aggregate broker hub, exposure and deal totals |
| ADW-016 | P | DealBrokersPage; staff/deal-brokers | Selected broker directory pagination and Broker 360 |
| ADW-017 | P | ManagerReviewPage; broker exposure history; bank-accounts.ts | Broker 360 identity, approved evidence and bank scoping |
| ADW-018 | P | ListingsPage; staff/listings | Broker-scoped listing/consignment aggregation |
| ADW-019 | G | financial-reporting.ts own broker overview | Staff broker-scoped contribution/settlement reports |
| ADW-020 | U | ManagerReviewPage; admin-deal-brokers.ts | Direct create contract and trading policy |
| ADW-021 | U | ManagerReviewPage; evidence components | Staff upload and applicant/uploader binding |
| ADW-022 | P | ListingsPage; staff/listings | Separate hub, counts and pagination for open listings |
| ADW-023 | P | ListingDetailPage; ListingReviewPage; CounterpartyReviewPanel | Deal-level linkage, approval and current revision |
| ADW-024 | U | listings.ts me/listings and staff read routes | Authorized staff draft creation, broker consent; no impersonation |
| ADW-025 | P | ListingPlanView; me/listings/:id/plan | Staff plan linkage, totals and immutable approval boundaries |
| ADW-026 | P | ListingReviewPage; me/listings/:id/submit | Staff creation-to-submission authorization and approval lifecycle |
| ADW-027 | P | ListingsPage; fundingReconciliation.ts | Distinct active Deal hub and authoritative status |
| ADW-028 | P | ListingFundingReview; TreasuryOverview | Capital breakdown, linked consignments, scoped commands |
| ADW-029 | P | ListingsPage; listings.ts | Lifecycle distinctions and deduplication |
| ADW-030 | P | ListingDetailPage; ShipmentOperations | Standalone consignment directory and filters |
| ADW-031 | P | ShipmentOperations; shipment-execution.ts | Consignment detail projection and lifecycle semantics |
| ADW-032 | U | ListingPlanView; shipment-execution.ts | Staff create/link contract and ownership rules |
| ADW-033 | U | StepEvidencePanel; OperationsEvidenceInput | Staff upload authorization and immutable provenance |
| ADW-034 | P | ShipmentOperations; StepEvidenceHistory; stepOperations.ts | Assignment and transition contracts, positive/negative acceptance |
| ADW-035 | P | RemainingReports; SalesProceedsPage | Consignment-scoped expenses/sales/settlement reports |
| ADW-036 | P | TreasuryPage; TreasuryOverview; treasury.ts; financial-reporting.ts | Hub composition and authoritative balances |
| ADW-037 | B | treasury.ts staff/treasury/overdue | Five-calendar-day rule, server timezone/overdue policy; no earlier queue |
| ADW-038 | P | TreasuryRequestActions; treasury.ts requests | Shortfall quote freshness, deal escrow linkage and limits |
| ADW-039 | B | treasury.ts request decision/execute | Approved execution, concurrency and closed gates; do not activate |
| ADW-040 | P | TreasuryOverview; financial-reporting.ts | Treasury history and receipt-linked reports |
| ADW-041 | P | financialOverview.ts; staff/reports/financial-overview | Distinct Accounting hub and ledger authority |
| ADW-042 | U | financial-reporting.ts; financialOverview.ts | Chart of accounts/journal read contracts and drilldown |
| ADW-043 | B | financial-reporting.ts | Approved accounting mappings and verified statements |
| ADW-044 | P | fundingReconciliation.ts; financialOverview.ts | Journal/receipt parity and authorized corrections |
| ADW-045 | P | BankAccountsPage; ManualTopupsPage; bank-accounts.ts | Company banks hub and verification queues |
| ADW-046 | P | BankAccountsPage; staff/bank-accounts/:id/decision | Masking, roles and independent verification |
| ADW-047 | P | ManualTopupsPage; financialOverview.ts | Bank statement matching and reconciliation; no provider assumption |
| ADW-048 | P | SettingsPage; MasterDataEditor; master-data.ts | Distinct master workspace, supported entity coverage |
| ADW-049 | U | master-data.ts generic kind routes; MasterDataEditor | Verify supported product kind and full fields; add only gaps |
| ADW-050 | P | master-data.ts country-restrictions | Country master lifecycle, historical references |
| ADW-051 | U | master-data.ts generic kind routes | Currency kind/contract and USD invariant |
| ADW-052 | U | master-data.ts generic kind/categories routes | Verify categories, UOM and ports individually |
| ADW-053 | P | StaffDirectoryPage; admin-iam.ts staff/directory | All authorized user types; identity links and party scoping |
| ADW-054 | U | admin-iam.ts staff/directory | Staff provisioning command and MFA enrollment not established by route inventory |
| ADW-055 | P | Layout; admin-iam.ts; staffIdentity.ts | Role grant/revoke contract and server authorization |
| ADW-056 | P | StaffDirectoryPage; AuditLogPage; admin-audit-inbox.ts | Status mutation, session invalidation, immutable audit |
| ADW-057 | P | StaffNotificationsPage; staff/notifications and read | Scoped event links, durable unread and tests |
| ADW-058 | U | StaffNotificationsPage; notification-templates.ts filename | Template/announcement/delivery history authorized contracts |
| ADW-059 | P | schema.d.ts; app.ts; reviewed backend modules | Exact generated contracts, DB grants and divergent source reconciliation |
| ADW-060 | U | Existing .test files and legacy engineering evidence | Run new scoped workflows including denied/replay/race/date cases |
| ADW-061 | U | Legacy acceptance record; no fresh PR runs found at initial head | Exact CI, browsers, PG17/18 and separate staging authorization |

## ADM task-level residual traceability

Numbers in ADW column refer to ADW IDs, not new tasks. Each historical row remains authoritative for original scope/evidence and must be inspected via the pinned legacy register before acceptance. Historical checkbox is not a current test result. General dispositions are provisional, not a waiver; specific open obligations listed below must be tracked through the applicable ADW/release dependency. Do not add independent redesign scope without owner approval.

| Legacy ID | Original checkbox | ADW references | Disposition / residual |
| --- | --- | --- | --- |
| ADM-001 | historically checked | 001–003,053–056,059–061 | Reuse; verify historical evidence |
| ADM-002 | historically checked | 001–003,053–056,059–061 | Reuse; verify historical evidence |
| ADM-003 | historically checked | 001–003,053–056,059–061 | Reuse; verify historical evidence |
| ADM-004 | historically checked | 001–003,053–056,059–061 | Reuse; verify historical evidence |
| ADM-005 | historically checked | 001–003,053–056,059–061 | Reuse; verify historical evidence |
| ADM-006 | historically checked | 001–003,053–056,059–061 | Reuse; verify historical evidence |
| ADM-007 | historically checked | 001–003,053–056,059–061 | Reuse; verify historical evidence |
| ADM-008 | historically checked | 001–003,053–056,059–061 | Reuse; verify historical evidence |
| ADM-009 | historically checked | 001–003,053–056,059–061 | Reuse; verify historical evidence |
| ADM-010 | historically checked | 001–003,053–056,059–061 | Reuse; verify historical evidence |
| ADM-011 | historically checked | 001–003,053–056,059–061 | Reuse; verify historical evidence |
| ADM-012 | historically checked | 001–003,053–056,059–061 | Reuse; verify historical evidence |
| ADM-013 | historically checked | 001–003,053–056,059–061 | Reuse; verify historical evidence |
| ADM-014 | historically checked | 001–003,053–056,059–061 | Reuse; verify historical evidence |
| ADM-015 | historically checked | 001–003,053–056,059–061 | Reuse; verify historical evidence |
| ADM-016 | historically checked | 001–003,053–056,059–061 | Reuse; verify historical evidence |
| ADM-017 | open | 054,055,060–061 | Release dependency: real Firebase MFA configuration/enforcement and UAT |
| ADM-018 | historically checked | 003,056,060 | Reuse session controls |
| ADM-019 | open | 003,056,060–061 | Release dependency: real Firebase token refresh/age UAT |
| ADM-020 | historically checked | 002–003,053,055–056 | Reuse permission/identity |
| ADM-021 | historically checked | 002–003,053,055–056 | Reuse permission/identity |
| ADM-022 | historically checked | 003,005,008,017,023,060 | Reuse approval queue/assignment |
| ADM-023 | historically checked | 003,005,008,017,023,060 | Reuse approval queue/assignment |
| ADM-024 | historically checked | 003,005,008,017,023,060 | Reuse approval queue/assignment |
| ADM-025 | open | 003,060–061 | Pending staging assignment/stale version UAT |
| ADM-026 | historically checked | 003,005,008,017,023,060 | Reuse approval queue/assignment |
| ADM-027 | historically checked | 003,005,008,017,023,060 | Reuse approval queue/assignment |
| ADM-028 | historically checked | 008,012–013,059–061 | Reuse KYC controls; verify residuals |
| ADM-029 | historically checked | 008,012–013,059–061 | Reuse KYC controls; verify residuals |
| ADM-030 | historically checked | 008,012–013,059–061 | Reuse KYC controls; verify residuals |
| ADM-031 | historically checked | 008,012–013,059–061 | Reuse KYC controls; verify residuals |
| ADM-032 | open | 008,060–061 | Pending returned/resubmitted and final-reject UAT |
| ADM-033 | historically checked | 008,012–013,059–061 | Reuse KYC controls; verify residuals |
| ADM-034 | open | 008,012–013,060–061 | Pending synthetic Investor end-to-end UAT |
| ADM-035 | historically checked | 008,012–013,059–061 | Reuse KYC controls; verify residuals |
| ADM-036 | open | 008,013,060–061 | Pending stale/evidence/denied-access UAT |
| ADM-037 | open | 008,017,059–061 | P0 policy dependency: compliance validity period; no assumed 24h |
| ADM-038 | open | 008,017,059–061 | P0 policy dependency: sanctions/AML provider and screening; attestations not equivalent |
| ADM-039 | historically checked | 008,012–013,059–061 | Reuse KYC controls; verify residuals |
| ADM-040 | open | 008,012–013,059–061 | Reuse KYC controls; verify residuals |
| ADM-041 | historically checked | 015–021,059–061 | Reuse broker controls; verify residuals |
| ADM-042 | historically checked | 015–021,059–061 | Reuse broker controls; verify residuals |
| ADM-043 | open | 017,060–061 | Pending assigned reviewer final approval UAT |
| ADM-044 | historically checked | 015–021,059–061 | Reuse broker controls; verify residuals |
| ADM-045 | historically checked | 015–021,059–061 | Reuse broker controls; verify residuals |
| ADM-046 | open | 017,020,060–061 | Pending return/reject/reopen cross-app UAT |
| ADM-047 | open | 017,020–021,060–061 | Pending synthetic Broker end-to-end UAT |
| ADM-048 | open | 017,020–021,059–061 | P0 policy dependency: approved trading verification evidence |
| ADM-049 | open | 015–021,059–061 | Reuse broker controls; verify residuals |
| ADM-050 | historically checked | 022–029,059–061 | Reuse listing controls; verify residuals |
| ADM-051 | historically checked | 022–029,059–061 | Reuse listing controls; verify residuals |
| ADM-052 | historically checked | 022–029,059–061 | Reuse listing controls; verify residuals |
| ADM-053 | historically checked | 022–029,059–061 | Reuse listing controls; verify residuals |
| ADM-054 | historically checked | 022–029,059–061 | Reuse listing controls; verify residuals |
| ADM-055 | open | 023,026,060–061 | Pending reject/resubmit cross-app UAT |
| ADM-056 | open | 026,060–061 | Pending rule/assessment refusal and escrow UAT |
| ADM-057 | historically checked | 022–029,059–061 | Reuse listing controls; verify residuals |
| ADM-058 | open | 023–026,059 | Revised terms acceptance scope/contract residual |
| ADM-059 | open | 023–026,059–061 | Buyer/supplier verification evidence policy and contract residual |
| ADM-060 | historically checked | 014,024,026,036–044,059–061 | Retain shareholder policy/gates; separate scope decision |
| ADM-061 | historically checked | 014,024,026,036–044,059–061 | Retain shareholder policy/gates; separate scope decision |
| ADM-062 | historically checked | 014,024,026,036–044,059–061 | Retain shareholder policy/gates; separate scope decision |
| ADM-063 | historically checked | 014,024,026,036–044,059–061 | Retain shareholder policy/gates; separate scope decision |
| ADM-064 | open | 026,039,060–061 | Shareholder staging funding UAT separately authorized |
| ADM-065 | open | 014,026,039,043–044,059–061 | P0 release gate: approved shareholder/reserve/stand-in rules and Sharia sign-off; keep disabled |
| ADM-066 | open | 035,044,059–061 | Resale policy enhancement outside redesign; preserve controls |
| ADM-067 | historically checked | 048–052,059 | Reuse master/configuration controls |
| ADM-068 | historically checked | 048–052,059 | Reuse master/configuration controls |
| ADM-069 | historically checked | 048–052,059 | Reuse master/configuration controls |
| ADM-070 | historically checked | 048–052,059 | Reuse master/configuration controls |
| ADM-071 | historically checked | 048–052,059 | Reuse master/configuration controls |
| ADM-072 | open | 026,039,043,059 | Financial-rule version approval retained; editor not newly scoped |
| ADM-073 | open | 025,032,048–052,059 | Template publication not newly scoped; preserve versioned references |
| ADM-074 | historically checked | 053–056 | Reuse provisioning and owner role controls |
| ADM-075 | open | 053–056 | Reuse provisioning and owner role controls |
| ADM-076 | open | 037–039 | Reconcile five-day queue and execution |
| ADM-077 | open | 037–039 | Reconcile five-day queue and execution |
| ADM-078 | historically checked | 028,036,040,044 | Retain overrun controls |
| ADM-079 | open | 036,040–047 | Reuse Treasury/refund/withdrawal safety |
| ADM-080 | open | 010,036,040–047,060 | Withdrawal/refund obligations retained; no new independent scope |
| ADM-081 | open | 035,043–044,059–061 | Settlement maker-checker policy/command residual |
| ADM-082 | open | 030–035,040–044 | Reuse operational/settlement controls; retain policy blockers |
| ADM-083 | open | 031,034–035,059 | Live amendment approval and unplanned expense residual |
| ADM-084 | historically checked | 030–035,040–044 | Reuse operational/settlement controls; retain policy blockers |
| ADM-085 | open | 035,044,059–061 | Write-off/resale policy enhancement outside redesign; no activation |
| ADM-086 | open | 030–035,040–044 | Reuse operational/settlement controls; retain policy blockers |
| ADM-087 | open | 056,059–061 | Existing audit access retained; standalone export expansion outside scope |
| ADM-088 | historically checked | 056–058,059–061 | Retain audit/notification controls |
| ADM-089 | open | 059–061 | P0 staging TLS/CSP/security configuration and live validation |
| ADM-090 | open | 060–061 | P0 synthetic data only; no real funds |
| ADM-091 | historically checked | 059–061 | Retain infrastructure and release prerequisites |
| ADM-092 | open | 061 | P0 keyboard/screen reader/contrast UAT |
| ADM-093 | open | 061 | P0 cross-browser UAT |
| ADM-094 | historically checked | 059–061 | Retain infrastructure and release prerequisites |
| ADM-095 | open | 061 | P0 signed staging acceptance |
| ADM-096 | historically checked | 059–061 | Retain infrastructure and release prerequisites |
| ADM-097 | open | 061 | Deployment/runbook/rollback separate authorization |
| ADM-098 | open | — | Outside redesign; preserve behavior/release obligations |
| ADM-099 | open | — | Outside redesign; preserve behavior/release obligations |
| ADM-100 | open | 061 | Release acceptance remains separate |
| ADM-101 | open | 061 | Release acceptance remains separate |
| ADM-102 | open | — | Retain architecture decision; no migration |

## Next acceptance actions

1. Compare exact changed Admin API/component/lib/page blobs and route registration in app.ts across pinned refs; inspect current main and active PR ownership before modifying anything. Identify source of truth for each divergence.
2. Verify every candidate endpoint method, input/output schema, server-side authorization, command/SQL and restricted runtime grant against its UI call; record exact file/line and test evidence. Explicitly verify direct staff creation, evidence upload and investment paths; absence from sampled route lists is not proof of absence.
3. Carry forward each open policy/UAT obligation (including ADM-017/019/037/038/048/059/064/065/081/089/090/092/093/095/097), with owner decision or separate acceptance evidence. Preserve all closed gates.
4. Refresh both refs and PR HEAD; reconcile missing evidence, then accept ADW-001 only after source-to-contract and residual mapping verified. Start ADW-002 only after its dependencies are ready and implementation branch/ownership authorized. No blanket merge, deployment or migration.


## Checkpoint 02 — semantic and contract evidence (2027-01-01)

Pinned target and main unchanged from checkpoint 01; starting PR head 1f1603c06c8e1780126cc4906d60423359fcb3f2. Compared actual source lines, not only filenames. These are static findings, not runtime acceptance.

| ADW | Verified source evidence (target paths relative to repository root) | Decision / remaining gap |
| --- | --- | --- |
| 008,013,017,059 | production/admin/src/pages/KycReviewPage.tsx:54–82,159–222; production/admin/src/api/client.ts:120–122; production/backend/src/kyc-admin.ts:49–71; production/backend/src/admin-read-contracts.ts:48,94 | Target sends sanctions lookupReference rather than notes, shows expiry, disables pending actions and maps errors. Main uses mandatory notes and six-argument check. Preserve target semantics; manual checks are not approved external AML screening. |
| 008,059,060 | database/migrations/226_admin_kyc_compliance.sql:4–40,42–57,82–105 | Seven-argument check with active staff approval permission, reference validation, 168-hour expiry, PUBLIC revoke and staff-review execute grant; latest checks must pass and be current. Verify policy authority and effective migrated definitions; do not assume prior proposed 24-hour window. |
| 008,012,060 | database/migrations/233_kyc_identity_expiry.sql:13–42; kyc-admin.ts:71 | Submission expiry parameter, onboarding grant replacement, expired-ID approval trigger and error mapping. Preserve as a dependency of direct entry. |
| 008,017,023,059 | production/admin/src/components/ApprovalHistory.tsx:13–53; production/backend/src/kyc-admin.ts:32–34; admin-read-contracts.ts:47; database/migrations/227_adm040_approval_history_pagination.sql:3–24 | Target cursor read, retry/newer/older/latest navigation, nextCursor contract, SQL current role/assignment checks and restricted grant; main uses two-argument history call and truncated history UI. Preserve cursor behavior and deny foreign cursors. |
| 036–040,044,060 | production/admin/src/pages/TreasuryPage.tsx:20–57; production/admin/src/lib/treasuryQueueRecovery.test.ts:8–18 | Target captures session, requotes, persists intent, validates unique readback, blocks replacement of unresolved commands, binds withdrawal confirmation to actor/version/amount and preserves independent checker. Main lacks these target recovery paths. Preserve target behavior when changing queue. |
| 037–039 | production/backend/src/treasury.ts:10–18; database/migrations/015_treasury_overdue_funding.sql:20–28,191–211; 052_treasury_management.sql:2–31,59–90 | GET overdue uses live_at + funding.overdue_days, positive remaining amount and live status, not Deal start date. SQL historical validate_overdue uses same elapsed rule. Need effective current SQL definition and approved start-date/timezone policy before changing both discovery and execution. No UI-only adjustment. Existing request/review/execute/cancel commands have explicit staff permission and gated financial dependencies. |
| 053–056 | production/backend/src/admin-iam.ts:53–67; database/migrations/074_admin_staff_iam.sql:6–30,70–98,127–138 | GET identity and directory; PATCH target with version/action/value/reason; directory and manage SQL restricted grants. Provision_named_staff exists with PUBLIC revoke; inspected Admin API does not expose a create route. Verify enrollment capability and subsequent grants before adding authorized create path. |
| 057–059 | production/backend/src/app.ts:24,164 | Target registers push; inspected main does not. Preserve notification behavior; provider activation not authorized. |

Migrations 226_admin_kyc_compliance, 227_adm040_approval_history_pagination and 233_kyc_identity_expiry are present by those names on target and not listed under those numbers on main. This does not establish semantic absence under other identities. Do not copy or renumber migrations without B01 reconciliation.

### Test source inspected

- production/backend/tests/kyc-admin.test.mjs:24,189–236,251–310: disposable DB scenario, denied applicant/unassigned reviewer access, invalid/foreign cursor, sanctions reference and competing decisions. Database case skips without DATABASE_URL.
- production/backend/tests/restricted-admin-iam-matrix.test.mjs:17,223: actual restricted runtime single-role boundaries, revocation and denied SQL.
- production/backend/tests/restricted-treasury.test.mjs:8,23–36: restricted lifecycle, customer denial, independent reviewer, gates and replay; skips without configured DB/runtime.
- production/admin/src/lib/treasuryQueueRecovery.test.ts:8–18: unique proposal evidence, checker identity, released hold, malformed/foreign intent, duplicate rows and exact committed readback.
- These assertions were inspected, not executed. No PR/push runs returned for starting head; fresh runtime evidence remains open. No staging access or production operations performed.

### Open PR ownership inventory

33 open PRs returned from repository pull list. Relevant overlap candidates: #121 configuration, #122 Treasury, #124 operations, #126 release acceptance, #183 combined Admin completion (all target main); #206/#207 trading verification (target manual-test); #241/#243 workspace demos (target ui-by-claude); #205/#195 central request/migration coordination; #194 staff inbox regression. These are title/base-level observations, not path leases. Compare exact heads, changed paths and B01 dispositions before touching production code; demos are not production acceptance.

### Acceptance status

ADW-001 remains PARTIAL. Next pass: exhaustive Admin changed-blob comparison, effective SQL definition and grant history, generated contracts and tests across affected domains, per-PR path reconciliation, exact runtime verification. Do not close ADW-001 based on static observations or start ADW-002 on the documentation-only PR. No production paths changed.

## Checkpoint 03 — exhaustive Admin source inventory and PR path overlap

Pinned refs unchanged from checkpoint 02. Recursive Admin src trees were not truncated: target 189 blobs, main 173 blobs, 161 identical, 12 modified, 16 target-only, zero main-only. This is exhaustive blob inventory, not exhaustive semantic acceptance.

Modified paths (relative to production/admin/src): api/client.ts, api/endpoints.ts, api/schema.d.ts, components/ApprovalHistory.tsx, components/CancellationWorkspace.tsx, components/ShipmentAmendmentCommands.tsx, components/TreasuryOverview.tsx, components/TreasuryRequestActions.tsx, lib/treasuryPolicy.ts, pages/KycReviewPage.tsx, pages/OverrunPage.tsx, pages/TreasuryPage.tsx.

Target-only paths: api/settlementDiagnostics.ts and .test.ts; components/TreasurySettlementDiagnostics.tsx; lib/cancellationEvidence.ts and .test.ts; lib/overrunOutcomeEvidence.ts and .test.ts; lib/treasuryEvidence.ts and .test.ts; lib/treasuryQueueRecovery.ts and .test.ts; lib/treasuryRecovery.ts and .test.ts; lib/useTreasuryQueueRecovery.ts; lib/withdrawalPolicy.ts and .test.ts.

Additional semantic findings from prior iteration: endpoints.ts difference is comment-only; CancellationWorkspace adds session-bound queries, validated evidence, persistent intent and committed readback; ShipmentAmendmentCommands adds accessible change label; TreasuryOverview adds independent snapshot comparisons and principal diagnostics explicitly not certified reconciliation; TreasuryRequestActions adds fresh fingerprint, persistent intent, receipt and execution readback. Preserve these. Remaining individual helper/test semantics and generated schema verification open.

Exact PR changed-path lists retrieved: #121 50 total/17 Admin src, #122 25/22, #124 38/22, #126 1/0, #183 111/60, #206 6/6, #207 11/11, #241 4/0, #243 1/0. #122 covers 22 of 28 divergent paths; #183 includes all those paths plus schema and ShipmentAmendmentCommands. #121 and #124 also touch generated schema. #206 and #207 both touch ManagerReviewPage.tsx; trading evidence reconciliation remains separate. #121/#183 touch migrations 184/185; #124/#183 touch 149/150/170. No path lease inferred from overlap. Demo PRs do not change Admin src. Compare exact PR head blobs and obtain ownership dispositions before implementation.

Effective SQL grant history, generated contract parity, remaining semantic review and runtime tests remain unverified. ADW-001 remains open; no production changes or ADW-002 start.

## Checkpoint 04 — generated schema and Treasury helper evidence

Prior iteration inspected target generated api/schema.d.ts (30,217 lines): lookupReference, lookup_reference, expires_at and nextCursor fields exist. Field presence alone does not establish route-specific schema parity or successful regeneration.

PR #122 pinned HEAD 36c444a60fe61353cc547b018d66294d2db37969: four exact blob matches against pinned target: lib/treasuryPolicy.ts, lib/withdrawalPolicy.ts, lib/treasuryRecovery.ts, api/settlementDiagnostics.ts. Treasury policy checks request/detail identity, version, amount, assignment and independent execution gates; withdrawal policy checks held funds, integer cents and independent owner approval; recovery validates actor-bound persisted intent; diagnostics reject executable or approval-eligible evidence. These are static source findings, not server authorization or runtime acceptance. Remaining 18 PR #122 paths require exact comparison. No PR/push runs returned for checkpoint 03 HEAD. Effective SQL grants, generated contract parity, runtime tests and ownership remain open. ADW-001 remains partial; ADW-002 not started.

## Checkpoint 05 — PR #122 complete Admin source equivalence

Pinned PR #122 HEAD 36c444a60fe61353cc547b018d66294d2db37969: all 22 changed Admin src paths compared by recursive tree; 21 identical, sole divergence pages/TreasuryPage.tsx. Exact line comparison shows target adds WithdrawalPayout/payoutStatuses import, WithdrawalAudit server query and history display, close control for no available decisions, and payout panel for applicable statuses. Existing recovery blocking, proposal, request details, diagnostics and withdrawal queue retained in inspected source. Do not overwrite target with older PR version. This does not prove payout authorization or runtime acceptance; non-src PR paths not reconciled. PR #183 pinned HEAD 269ea525d47fb030c0bbc900655a256585cf1174 awaits full comparison. Effective SQL, generated parity and runtime evidence remain open. No implementation authorization inferred.

## Checkpoint 06 — PR #183 source equivalence and divergent contract review

PR #183 pinned HEAD 269ea525d47fb030c0bbc900655a256585cf1174: 59 changed Admin src paths, 56 identical against pinned target, three divergent (corrects earlier count of 60). Compared all three source texts. ShipmentAmendmentCommands target adds useId and aria-labelledby for Change select. TreasuryPage target adds only a comment identifying processing/paid/failed bank payout panel; line membership comparison found no other unique lines, not proof of order equivalence. Generated schema target 30217 lines vs 30105: unique target lines include listings quantity endpoints, dealAmountCents, shipment/line structures, idExpiryDate, settlement family, lookup_reference/lookupReference and optional notes; PR has narrower sales/overrun family and mandatory notes. Preserve target contract; line membership is not route-level regeneration proof. No production changes. Effective SQL grant verification, full generated parity, remaining ownership and runtime evidence still open. ADW-001 not accepted.


## Checkpoint 07 — migration ACLs, wrappers and sampled generated contracts (2027-01-02)

Evidence pinned to parent commit `0ea1a71b0c67ff0cd8e61da023fe95c7f6f55d48`. Inspected all 176 SQL migration files in this tree for named functions and grants/revokes, including later references; this is static source evidence, not proof that a database applied the same files in this order or that effective privileges are safe. Migration 146 changes search_path for existing configured functions. Role memberships, ownership, default ACLs, dynamic SQL and deployed migration history require runtime catalog verification. No migration or test executed here.

| Scope | Definition and ACL trace | Unresolved |
| --- | --- | --- |
| KYC checks | 025:3,23 creates six-argument command and revokes PUBLIC; 037:49 grants staff-review. 226:4–40 adds seven-argument SECURITY DEFINER command and revokes PUBLIC/grants staff-review. Its six-argument CREATE OR REPLACE wrapper delegates with null reference: identity/address supported; sanctions intentionally fail without a reference. Original ACL survives replacement absent other ACL changes; verify catalog. 226 checks active approval permission, independent assignment/version and records 168h expiry; manual reference is not external sanctions screening. | Test both overloads including sanctions rejection, revoked actor, stale/foreign request. Verify effective ACL and policy; no proof of runtime pass. |
| KYC submission | 048:71 revokes old submission command from onboarding; 233:17–32 adds expiry-aware `kyc_submit_complete`, revokes older complete overload from onboarding, grants new overload and denies PUBLIC. 233:36–44 rejects expired ID on approval; old revisions without expiry remain reviewable. | Verify effective login privileges and expiry boundary/rollback on synthetic DB; earlier wrappers and actor access must not bypass it. |
| Approval history | 049:3–14 revokes PUBLIC/grants two-argument history to staff-review. 227:3–25 adds three-argument history with request-bound cursor, active permission/assignment and owner override, revoked PUBLIC/granted staff-review. Its two-argument SECURITY DEFINER wrapper delegates with null cursor and removes nextCursor; original ACL is retained on CREATE OR REPLACE absent other ACL changes. | Verify both ACLs and denied/foreign cursors, revocation and pagination in runtime. |
| Treasury | 015:22–30 defines `treasury_validate_overdue` against live_at + configured overdue days and approved rules; no later CREATE/REPLACE of this named function found. 026 creates proposal/review and revokes PUBLIC; 038:59 grants trade role. 052:2–32 replaces execution/review; execution checks both finance gates, independent approval, locks request, revalidates and returns existing receipt on replay. 052:59–90 adds detail/cancel with PUBLIC revoke and trade execute. 019:18 also grants execution to funding-commands. | This is an overdue-after-live rule, not owner-approved five-calendar-day-before-start queue. Reconcile discovery and command authorization/date policy together; verify permissions, roles and gated replay/concurrency on disposable DB. |
| Staff IAM | 074:6–30,70–98 creates identity, owner directory/manage; PUBLIC revoked, staff-review granted. Management prevents owner/self target, uses lock/version and blocks revocation/suspension with pending assignment. 074:127–138 named staff provisioning is SECURITY INVOKER and PUBLIC-revoked, with no direct grant found in scanned migrations. Backend admin-iam.ts exposes identity/directory/manage only and says provisioning remains operator-only. | Do not infer no access through inherited membership or ownership. Verify restricted login and direct SQL denials, current role revocation, and identity/MFA design for ADW-054. |
| Finance boundary | 066:13–15 revokes direct table/old fund_listing execute from PUBLIC/trade/funding roles and grants reviewed replacements at :60. Later settlement v11 functions such as 209:480 explicitly revoke PUBLIC and trade. | Preserve closed gates; do not treat source revocations as proof of deployed effective privileges. |

### Generated API type comparison — bounded sample

Compared the actual path-specific declarations with route schemas and responses, not just field search: `production/admin/src/api/schema.d.ts` lines 9777 (GET approval history), 14479 (POST KYC checks), 27940 (GET Treasury overdue), 13364 (GET staff directory); compare `production/backend/src/kyc-admin.ts`, `treasury.ts`, `admin-iam.ts` and `admin-read-contracts.ts`. History cursor and result, KYC fields and result, overdue item fields, and directory query and result match at the inspected TypeScript field/type/optionality level. KYC's conditional requirement (sanctions lookup reference versus notes for other checks) is enforced in handler and is not represented by the generated optional fields. Numeric/string bounds, UUID patterns, security, status behavior, serializer and all other paths were not fully checked; generation/drift and runtime remain unverified. No blanket parity claim.

### Local Mac runner verification — prepared, not executed

Use only a separately provisioned, isolated and disposable local PostgreSQL cluster with synthetic fixtures, already migrated at the candidate SHA. Do not point these tests at staging, production, a shared local server or a live service. The treasury test deliberately enables funding gates and posts synthetic ledger entries inside that disposable database. This checkpoint does not authorize applying migrations or changing live financial gates. The following require Node 24, installed dependencies, `psql`, and the repository CI test login already provisioned on that disposable cluster. They do not create a database or apply migrations. Set `CI_PG_DIR` and `CI_PG_PORT` to that cluster and use local CI-only credentials.

```bash
set -euo pipefail
git rev-parse HEAD
# Confirm this is the intended checkpoint commit before proceeding.
test "$(git status --porcelain | wc -l | tr -d ' ')" = 0
: "${CI_PG_DIR:?set dedicated disposable cluster data directory}"
: "${CI_PG_PORT:?set its local port}"
case "$CI_PG_PORT" in *[!0-9]*|'') exit 1;; esac
test -f "$CI_PG_DIR/PG_VERSION"
export PGPASSWORD='ci-only'
export DATABASE_URL="postgresql://postgres:ci-only@127.0.0.1:${CI_PG_PORT}/shehnat_ci"
export RESTRICTED_ONBOARDING_DATABASE_URL="postgresql://shehnat_ci_onboarding:ci-onboarding-only@127.0.0.1:${CI_PG_PORT}/shehnat_ci"
test "$(psql "$DATABASE_URL" -X -At -v ON_ERROR_STOP=1 -c 'SHOW data_directory')" = "$CI_PG_DIR"
test "$(psql "$DATABASE_URL" -X -At -v ON_ERROR_STOP=1 -c 'SELECT current_database()')" = shehnat_ci
psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 <<'SQL'
SELECT p.oid::regprocedure AS signature, pg_get_userbyid(p.proowner) AS owner,
       p.prosecdef, p.proconfig, p.proacl,
       has_function_privilege('shehnat_ci_onboarding',p.oid,'EXECUTE') AS runtime_exec,
       has_function_privilege('shehnat_api_staff_review',p.oid,'EXECUTE') AS staff_exec,
       has_function_privilege('shehnat_api_trade',p.oid,'EXECUTE') AS trade_exec
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE n.nspname='public' AND p.proname IN
 ('kyc_record_check','kyc_submit_identity','kyc_submit_complete','kyc_decide_identity',
  'staff_application_review','staff_approval_history','treasury_validate_overdue',
  'treasury_propose_overdue','treasury_review_request','execute_overdue_treasury',
  'treasury_request_detail','treasury_cancel_approved','staff_self_identity',
  'owner_staff_directory','owner_staff_manage','iam_provision_named_staff')
ORDER BY 1;
SELECT r.rolname, r.rolsuper, r.rolinherit, r.rolbypassrls, r.rolcreaterole
FROM pg_roles r WHERE r.rolname IN ('shehnat_ci_onboarding','shehnat_api_onboarding',
 'shehnat_api_staff_review','shehnat_api_trade','shehnat_funding_commands');
SELECT member.rolname AS member, parent.rolname AS granted_role
FROM pg_auth_members m JOIN pg_roles member ON member.oid=m.member
JOIN pg_roles parent ON parent.oid=m.roleid
WHERE member.rolname IN ('shehnat_ci_onboarding','shehnat_api_onboarding',
 'shehnat_api_staff_review','shehnat_api_trade','shehnat_funding_commands');
SQL
cd production/backend
npm ci --no-audit --no-fund
npm run build
node --test --test-concurrency=1 tests/kyc-admin.test.mjs tests/restricted-admin-iam-matrix.test.mjs tests/restricted-treasury.test.mjs
```

Inspect catalog output including PUBLIC ACLs, owner, inherited memberships and all overloads; inspect test output for skips, and record SHA, PostgreSQL version, command exit codes and evidence. A successful process with skipped DB tests is not a pass. Destroy the disposable cluster after use according to the runner operator's isolated-cluster procedure. Repeat on independently provisioned PG17 and PG18; required complete CI remains separate.

For contract generation, on a clean checkout of the exact candidate (no DB required):
```bash
(cd production/backend && npm ci --no-audit --no-fund)
(cd production/admin && npm ci --no-audit --no-fund && npm run gen:api && npm run gen:api:check && npm run typecheck)
git diff --exit-code -- production/admin/src/api/schema.d.ts
(cd production/backend && node --test tests/admin-read-contracts.test.mjs tests/admin-domain-contracts.test.mjs tests/admin-master-contracts.test.mjs tests/admin-review-contracts.test.mjs tests/admin-listing-contracts.test.mjs tests/admin-treasury-contracts.test.mjs tests/admin-contract-coverage.test.mjs tests/admin-request-id.test.mjs tests/admin-batch-1-contracts.test.mjs tests/admin-queue-page-contract.test.mjs tests/admin-staff-identity-contract.test.mjs)
```

ADW-001 remains **PARTIAL**: sampled contracts and source ACLs are not comprehensive task-level reconciliation or effective-runtime evidence. Complete all remaining route/producer contracts, role/ACL catalog checks, exact candidate tests and ownership dispositions before acceptance. All 61 ADW tasks remain open.
