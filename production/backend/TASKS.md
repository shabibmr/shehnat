# Backend — parallel development and integrated acceptance tracker

Status date: 2026-12-14 (IST). Baseline main and Batch 4B: `a9b768bd3acb35f2553dc9e1a5be38d0cefd53eb`. This is the consolidated **remaining-work execution tracker**, not a replacement for the root canonical requirements or signed policy. All IDs retain their original meaning. Do not count a parent, residual, cycle, and its subtask as four separate deliverables. No release authorization.

## 0. Investor-first execution priority — controlling development queue

Owner-directed priority: unblock the entire Investor app first, not just a date-limited release. This is a **priority overlay**, not new canonical tasks, revised financial policy, or a transfer of file/SQL ownership. Read [Investor dependency matrix](../../docs/production/INVESTOR-BACKEND-DEPENDENCIES.md), [Investor roadmap](../investor/TASKS.md) and [completion plan](../investor/COMPLETION_PLAN.md). The IBD register predates merged #131; its draft-era status is historical. Reconcile each row against exact accepted main and current app PRs before adding code. Merged #131 and manual bank #133/#136 are scoped foundations, not missing wholesale. Active Investor #139 (discovery/participation), #144 (communications/statements) and #135 (reconciliation) are coordination references, not authorization to modify those PRs.

### Numbering crosswalk (effective now)
New A01–A10 are the execution numbers in Investor-first order. Old A identifiers are retired as execution labels but remain only in existing branch names; tracker filenames use the new numbers. Do not infer owner from a legacy filename or rename an existing branch. B01–B03 and canonical BE/IBD/SHS/RDC/Investor IDs are unchanged.

| New number | Previous number | Scope |
|---|---|---|
| A01 | A04 | IAM, KYC and runtime security |
| A02 | A09 | Legal and common services |
| A03 | A03 | Banking and payment adapters |
| A04 | A05 | Application API contracts |
| A05 | A01 | Settlement and financial engine |
| A06 | A06 | Notifications and workers |
| A07 | A07 | Reporting and exports |
| A08 | A02 | Incidents and exceptional recovery |
| A09 | A08 | Infrastructure and observability |
| A10 | A10 | Retained-code reconciliation |

### First-wave scheduling (parallel, not a serial wait list)
| Priority | Workstream | First deliverable |
|---|---|---|
| P0 immediate | A01 | Authentication/KYC/session/eligibility and restricted runtime gaps |
| P0 immediate | A02 | Legal versions, disclosure and consent dependencies |
| P0 immediate | A03 | Bank accounts, manual funding, withdrawal and durable own command outcomes |
| P0 immediate | A04 | Investor API contract/evidence/portfolio read gaps and app integration |
| P0 immediate | A05 | Verify Batch 4A ordinary settlement producer, close genuinely missing approved settlement, posted allocation, receipt and reconciliation dependencies; continue SHS/RDC in parallel within owned dependency order |
| P0 immediate | A06 | Investor inbox, domain event handoffs and authorized delivery |
| P0 immediate | A07 | Exact wallet/portfolio statements, ledger details, receipts, exports and approved metrics |
| P0 support | A08 | Listing/evidence and classification facts needed by Investor and financial producer |
| P0 support | A09 | Security/restore/monitoring readiness and deployment evidence |
| P0 support | A10 | Investor-relevant retained-code audit first; then complete all backend comparisons |
| P0 coordination | B01 | Shared file/migration leases, contract generation and integration; producer before consumer |
| Progressive acceptance | B02/B03 | Investor journeys first when candidate is ready; preserve Admin/Broker and full release gates |

P0.1 = onboarding/access/money movement prerequisites; P0.2 = portfolio/settlement/communications/statement blockers; both start concurrently where leases and accepted contracts allow. P1 = equity, exceptional financial cases and remaining policy-dependent scope; P1 does not mean excluded. A05 must keep SHS→RDC and required lock/source dependencies intact, but must not defer independently deliverable ordinary Investor posted-return contracts until all equity or exceptional policies are approved. A10 must not block owner-local implementation merely to finish the whole branch audit. All remaining backend obligations continue after Investor-priority slices; no workstream ownership or original group ID is reassigned.

### All Investor backend dependencies (35/35) — accountable priority map
One accountable coordinator per IBD row; the listed support streams own their existing file/function implementations. These proposed mappings require source-level confirmation, not evidence of completion. Status remains open for reconciliation/acceptance unless exact scope proven. No new canonical ID.
| Priority | Dependency | Investor requirement | Contract / required behavior | Accountable | Support |
|---|---|---|---|---|---|
| P0.1 | IBD-27 | INV-04–06; B03-01–12; GAP-009–014/018 | Configurable jurisdiction KYC fields, expiry, renewal and restrictions | A01 | A02, A04 |
| P0.1 | IBD-28 | INV-04/05/09; B03-16–23/B06-17/18; GAP-016/017/025 | Versioned legal publication, consent history/reacceptance and investment disclosure binding | A02 | A01, A05, A04 |
| P0.1 | IBD-22 | INV-09/12/13; B06-22/B08-05/07 | Durable actor-bound outcome discovery for ambiguous money commands | A03 | A05, A01, A04 |
| P0.1 | IBD-M1 | MB-02/03/46; BE-25-R2/BE-30-R2; INV-12/13, B04/05/08 | Legal authority to hold funds, actual receiving accounts/authorized staff, synthetic staging acceptance and daily reconciliation. Both existing financial switches remain off. | A03 | A05, A01, A04 |
| P0.1 | IBD-M2 | PR #133 known gaps; BE-25-R2/BE-30-R2 | Resolve misclassified reversed top-up bank-reference treatment only under approved rule; repeated withdrawal refusal recovery; comprehensive reconciliation operator tooling. Coordinate Admin payout claim fix #134. | A03 | A05, A01, A04 |
| P0.1 | IBD-26 | INV-08/10; B06-14/B07-09/B10-20/23/24; GAP-027/036 | Secure approved shipment/investment documents and historical versions | A04 | A08, A01, A02 |
| P0.2 | IBD-01 | INV-10; B07-10–13; GAP-032 | Immutable, amendment-aware settlement inputs; independently reviewed and approved exact version | A05 | A08, A03, A01, A04, A06 |
| P0.2 | IBD-02 | INV-10; B07-13; GAP-032 | Typed independent financial approval bound to candidate, rule and source revision | A05 | A08, A03, A01, A04, A06 |
| P0.2 | IBD-03 | INV-10/11; B07-11/18–20; GAP-032/033 | Atomic settlement posting, listing lifecycle, audit/outbox, immutable outcome | A05 | A08, A03, A01, A04, A06 |
| P0.2 | IBD-04 | INV-10/11; B07-14; GAP-033 | Authoritative capital return per original contributor | A05 | A08, A03, A01, A04, A06 |
| P0.2 | IBD-05 | INV-10/11; B07-15; GAP-033 | Profit allocation and wallet credit under pinned approved rules | A05 | A08, A03, A01, A04, A06 |
| P0.2 | IBD-06 | INV-10; B07-15/17; GAP-034/035/038 | Loss, zero, exceptional and compliance-held allocation | A05 | A08, A03, A01, A04, A06 |
| P0.2 | IBD-07 | INV-10; B07-16; GAP-035 | Approved service fee and manager share calculation and execution | A05 | A08, A03, A01, A04, A06 |
| P0.2 | IBD-08 | INV-10; B07-20/22; GAP-037 | Immutable settlement execution receipt | A05 | A08, A03, A01, A04, A06 |
| P0.2 | IBD-09 | INV-10; B07-06/22; GAP-039 | Authoritative investor-visible settlement lifecycle and posted status | A05 | A08, A03, A01, A04, A06 |
| P0.2 | IBD-21 | INV-09–15; B07-28/B09-22; DEP-09 | Source, settlement, external bank and journal reconciliation | A05 | A08, A03, A01, A04, A06 |
| P0.2 | IBD-10 | INV-10; B07-21/22; GAP-034/035 | Own-participant capital, profit/loss, fees and posted allocation breakdown | A04 | A05, A08, A07 |
| P0.2 | IBD-11 | INV-08; B06-05; GAP-021 | Authorized expected settlement date/status projection | A04 | A05, A08, A07 |
| P0.2 | IBD-12 | INV-08/10; B06-01/03; GAP-019/020 | Account-wide realized return aggregate | A04 | A05, A08, A07 |
| P0.2 | IBD-13 | INV-08; B06-01/07; GAP-019/023 | Approved performance period metrics and analytics | A07 | A05, A03, A04 |
| P0.2 | IBD-23 | INV-11; B10-16; DEF-10/GAP-049 | Individual ledger-entry detail under own journal | A07 | A05, A03, A04 |
| P0.2 | IBD-24 | INV-11/15; B10-15/18/19/22/25; GAP-049/051/078 | Authoritative date-bound statements, PDF/CSV export and verifiable identity | A07 | A05, A03, A04 |
| P0.2 | IBD-25 | INV-10/11/13; B10-17/21; GAP-037/050/059 | Downloadable authoritative investment, settlement, wallet and payout receipts | A07 | A05, A03, A04 |
| P0.2 | IBD-29 | INV-14; B10-01–04/09–11; GAP-060/061/066 | Domain notification producers, allowed content and own inbox | A06 | A05, A03, A01, A09, A02 |
| P0.2 | IBD-30 | INV-14; B10-05–08/12–14; GAP-062–065/067 | Push/email provider, device token/preferences, retries and supervised worker | A06 | A05, A03, A01, A09, A02 |
| P1 | IBD-14 | INV-15; B09-04/05; GAP-069 | Authoritative equity balances and approved valuation | A05 | A08, A01, A04 |
| P1 | IBD-16 | INV-15; B09-06/07; GAP-070 | Equity contribution, withdrawal or capital adjustment | A05 | A08, A01, A04 |
| P1 | IBD-17 | INV-15; B09-13/14; GAP-074 | Authoritative Treasury profit and distributable amount | A05 | A08, A01, A04 |
| P1 | IBD-18 | INV-15; B09-15–18/20; GAP-075/076 | Shareholder allocation, independent execution and receipts | A05 | A08, A01, A04 |
| P1 | IBD-19 | INV-15; B09-19/22; GAP-079 | Reserve allocation, approved use/transfer and reconciliation | A05 | A08, A01, A04 |
| P1 | IBD-15 | INV-15; B09-01/05; GAP-069 | Shareholder eligibility and ownership calculation | A08 | A05, A01, A04 |
| P1 | IBD-M4 | BE-20-R1–R5, BE-22-R2; B07-24–27 | Resale, reclassification, insurance, salvage, late recovery, corrections, compliance holds and unpaid-expense retention. Use approved pinned v1.1 decisions; remaining policy and positive posting tests explicitly tracked. | A08 | A05, A01, A04 |
| P1 | IBD-20 | INV-15; B09-10–12; GAP-071–073 | Authorized Treasury-funded listing/detail/exposure reads | A04 | A05, A08, A07 |
| P1/external | IBD-M3 | BE-25-R1/R2; B05/B08 | Future provider selection, authenticated events, finality, fees, refunds/chargebacks, external payout and reconciliation. Track separately from manual banking; do not assume launch exclusion without approval. | A03 | A05, A01, A06 |
| P0 parallel / release | IBD-M5 | BE-26-R1/R2, BE-27-R1, BE-28-R1/R2, DEP-01–20 | Verified applied migration inventory, restricted roles, backups/restore, provenance, monitoring, exact-main CI/browser and staging UAT. No live migration or release authorization. | A09 | A01, A10, B01–B03 |

### Implementation boundaries for first-wave handoffs
- **A01 / IBD-27:** Secure registration/KYC/access first; enforce existing approved rules; retain POL-02 and evidence blockers.
- **A02 / IBD-28:** Versioned legal disclosure and consent; approved content and mandatory applicability only.
- **A03 / IBD-22, IBD-M1, IBD-M2:** Investor-owned money-command outcome, verified beneficiaries, top-up and withdrawal recovery. A05 owns settlement/funding command producers; A03 owns bank/payout producers. MB-02/03/46 are external/UAT blockers, not permission to activate.
- **A04 / IBD-26:** Scoped shipment/investment evidence and historical versions; producer retains source authorization.
- **A05 / IBD-01, IBD-02, IBD-03, IBD-04, IBD-05, IBD-06, IBD-07, IBD-08, IBD-09, IBD-21:** Verify merged ordinary and specialized nonshareholder Batch 4A producer before adding missing code; deliver own posted outcome and exact settlement reconciliation for INV-10/11; do not wait for all shareholder policies to deliver supported ordinary scope. Preserve SHS/RDC internal dependencies.
- **A04 / IBD-10, IBD-11, IBD-12:** Own participant breakdown, authoritative settlement status/date and full-account realized returns; explicit unavailable where no approved schedule.
- **A07 / IBD-13, IBD-23, IBD-24, IBD-25:** Investor ledger entry detail, dated statements/receipts/export and approved analytics; A03 owns wallet route implementation, A04 owns read contract, A05 owns posted financial source. A07 owns reporting/processor, not wallet or ledger mutation.
- **A06 / IBD-29, IBD-30:** Investor inbox producer handoffs, token/preferences, retry and worker delivery; provider and POL-15 blockers retained. In-app delivery can proceed independently.
- **A05 / IBD-14, IBD-16, IBD-17, IBD-18, IBD-19:** Equity valuation, adjustments, Treasury profit, shareholder settlement and Reserve; SHS-01–10 then RDC-07/08 as supported. No documentary or valuation policy bypass.
- **A08 / IBD-15, IBD-M4:** Shareholder classification/consent facts and incidents, resale/insurance/salvage evidence; A05 owns all monetary settlement, correction, retention and recovery commands.
- **A04 / IBD-20:** Authorized Treasury-funded listing and exposure projection; no new financial mutation.
- **A03 / IBD-M3:** External provider policy, signed events/finality, fees, reversals and payout; not a prerequisite to supported manual bank engineering, not a scope exclusion.
- **A09 / IBD-M5:** Runtime/restore/provenance/monitoring now; operator applied history and staging acceptance remain separate. B01–B03 own integrated gates.

### Investor dependency completion protocol
- B01 queues exact-path/function leases and additive migration reservations for P0 requests before unrelated backend work, while preserving active PR ownership. No new migration ID is allocated here. Existing shared code remains locked; no duplicate writes.
- Each A-stream records the relevant IBD IDs, canonical BE/residual IDs, Investor batch/finding, source/SQL/API operation, current actor/permission, exact implementation and test evidence in its own tracker. Record merged/partial/blocked separately. B01 maintains this priority overlay, reconciles with Investor owners, and generates exact shared contracts.
- Producer-first integration: approved auth/consent and verified banking facts → authorized investment/funding and genuine posted settlement/receipt → own portfolio/ledger/statement/notification consumers. Independent read/contract, notification, legal, reporting and security work proceeds concurrently. Use explicit unavailable state when authoritative data or policy is absent; no inferred schedule, valuation, fees, entitlement, or fabricated ledger record.
- Verify actual restricted actor isolation, immutable approved source, exact cents, replay/rollback, concurrency, PG17/18, exact API and applicable full CI. B02 prioritizes Investor browser/device journeys on accepted candidate without dropping other apps; B03 retains legal authority, actual bank/operator evidence, applied history and staging UAT. No deployment, live migration, financial/provider activation or release authorization.
- Do not close any of the 25 canonical residuals or 18 Investor parents/134 findings solely because an IBD row or narrow engineering slice passes. Preserve all 32 backend parents, 18 legacy groups, 19 policy items and complete backend scope.

## 1. Baseline and scope

- PR #131 (Batch 4A) merged at the baseline above from accepted HEAD `128207d79b5ff4ce4c818c5081b38c54fb52bb7d`; 12/12 pre-merge workflows passed, database 16/16, actual Investor and Deal Broker Web/Android/iOS compile steps passed, all three final policy gates passed.
- At inspection main push: 8/11 workflows successful, 3 application workflows running (49214500838, 49214500837, 49214500798). Do not infer post-merge, browser or staging acceptance. Recheck exact main and any later commits before implementation.
- Current Batch 4A migrations 198–210 are immutable merged history. Old 171–183 references in historical trackers are provisional aliases. Future migration reservations require fresh active/retained/deployed inventory; no reservation is made by this document.
- Merged gated slices: immutable preparation, command outcome discovery, liability/retention, v1.1 calculation, correction/recoverable recognition, ordinary and specialized nonshareholder approval and execution, first nonshareholder late recovery, owner-approved Reserve-to-Treasury transfers, scoped writer synchronization. No production posting authorization. Retain 56 writer barriers, 112 triggers, global fallback and disabled financial gates.
- Recorded scoped acceptance LRC 30/30, LRA 7/7, RDC 6/8 = 43/45. SHS 0/10 formally accepted. Four Cycle 18 parents remain. All 25 canonical residuals remain open; no new closure asserted.
- PR #146 is an unmerged documentation checkpoint, not authoritative main. Its 165-branch inventory records 84 comparisons (52 ancestor, 30 diverged, 2 earlier ahead), 80 inventory-only and one baseline. Nine SQL equivalence checks are recorded; full semantic audit remains incomplete.
- Manual bank #133 and #136 fix are merged; 23/26 source checklist entries checked, MB-02/03/46 open. Preserve actual bank claims, independent review, ledger and both disabled switches.

### Sources
- [Root TASKS.md](../../TASKS.md)
- [Cycle execution matrix](../../docs/production/BACKEND-BATCH4-CYCLE-TASK-MATRIX.md)
- [Batch 4 completion register](../../docs/production/BACKEND-BATCH4-FINANCIAL-COMPLETION.md)
- [Reserve and SHS checklist](../../docs/production/settlement/RESERVE-DOMAIN-COMMAND-CONCURRENCY.md)
- [Financial policy implementation](../../docs/production/financial-rules/SHEHNAT-FBR-001-v1.1-IMPLEMENTATION.md)
- [Investor backend dependencies](../../docs/production/INVESTOR-BACKEND-DEPENDENCIES.md)
- [PR #146 supplemental partial reconciliation](https://github.com/shabibmr/shehnat/blob/03756ebd3796c13677a782ad9fa73bb449173e36/docs/production/BACKEND-RECONCILIATION-20261214.md)
- [CI Policy V2](../../docs/development/CI_POLICY_V2.md)

## 2. Parallel workstreams — exclusive write ownership

A05–A10 can begin concurrent work against pinned accepted interfaces; **not all can finish or merge independently**. A05 keeps internal financial sequencing. B01–B03 are integrated acceptance, not independent feature development. Existing draft #147 is A05; do not create a duplicate. Branch names below are designated, not a claim they have already been created. Each workstream uses its existing tracker path in the table below; filenames retain original aliases, not revised execution numbers. Master TASKS.md and common registers are B01-only writes after this restructuring.

| Stream | Scope | Original groups | Dedicated branch | Tracker |
|---|---|---|---|---|
| A01 | IAM, KYC and runtime security | 07 | `feat/backend-a04-security` | [A01](workstreams/A01.md) |
| A02 | Legal and common services | 14 | `feat/backend-a09-legal` | [A02](workstreams/A02.md) |
| A03 | Banking and payment adapters | 12 | `feat/backend-a03-banking` | [A03](workstreams/A03.md) |
| A04 | Application API contracts | 08 | `feat/backend-a05-api-contracts` | [A04](workstreams/A04.md) |
| A05 | Settlement and financial engine | 01–06 | `feat/backend-batch4b-financial-completion` | [A05](workstreams/A05.md) |
| A06 | Notifications and workers | 10 | `feat/backend-a06-notifications` | [A06](workstreams/A06.md) |
| A07 | Reporting and exports | 11 | `feat/backend-a07-reporting` | [A07](workstreams/A07.md) |
| A08 | Incidents and exceptional recovery | 09 | `feat/backend-a02-incidents` | [A08](workstreams/A08.md) |
| A09 | Infrastructure and observability | 13 | `feat/backend-a08-infrastructure` | [A09](workstreams/A09.md) |
| A10 | Retained-code reconciliation | 15 | `feat/backend-a10-reconciliation` | [A10](workstreams/A10.md) |
| B01 | Integrated engineering | 16 | `integration/backend-b01-acceptance` | [B01](workstreams/B01.md) |
| B02 | Application acceptance | 17 | `integration/backend-b02-app-acceptance` | [B02](workstreams/B02.md) |
| B03 | Staging and release readiness | 18 | `integration/backend-b03-release-readiness` | [B03](workstreams/B03.md) |

### Source and SQL ownership audit (pinned main a9b768bd3acb35f2553dc9e1a5be38d0cefd53eb)
Inspected app.ts imports/inline routes, 42 route/runtime modules and all 13 migrations 198–210 at exact main, plus changed-file lists for open PRs #118, #121, #122, #124, #126, #132, #135, #139, #142, #143, #144, #146, #147. Module names below are under production/backend/src/ with .ts extension unless stated. Function names denote public SQL objects; wildcards are proposed ownership namespaces, not a claim all matching functions exist or were audited. SQL caller inventory is not a complete definition/dependency graph. Unlisted paths/functions and all shared artifacts are locked to B01 until individually assigned in the reservation ledger; no implicit ownership by filename prefix. This fail-closed rule makes write sets mutually exclusive without claiming the code is physically decoupled.

| Stream | Exclusive module candidates (subject to active locks) | SQL ownership / observed function examples |
|---|---|---|
| A01 | auth, db, config, server, kyc-routes, kyc-admin, manager, admin-iam, admin-deal-brokers | iam_*, kyc_*, owner_staff_*, staff_self_identity, manager_* registration, owner_set_manager_exposure, owner_deal_broker_*; shared approval role/ACL routines |
| A02 | legal-consent, staff-application-comments, application-comments | read_effective_legal_document, list_own_legal_consents, read_own_effective_consent, accept_effective_legal_document, list_staff_application_comments, add_staff_application_comment, list_own_application_comments, add_own_application_comment |
| A03 | wallet, bank-accounts, manual-topups, manual-payouts | manual_topup_*, bank_account_*, withdrawal_*, investor_withdrawal_*, investor_bank_history, investor_top_up_history_page, investor_recent_activity |
| A04 | admin-read-contracts, investor-read, admin-batch2-read-models, admin-queue, master-data | investor_listing_progress, investor_holding_progress, investor_posted_returns_page, staff_cancellation_discovery/review, staff_treasury_exposure, staff_operations_overdue, staff_approval_queue_page, master_* and owner_configuration_catalogue |
| A05 | settlement-diagnostic-routes, financial-command-outcome-routes, funding, treasury, proceeds, overrun, expenses, sales, equity | settlement_v11_*, v11_*, lock_v11_*, execute_v11_*, calculate_v11_late_recovery, calculate_settlement_v11_reference, listing_retention_remaining, guard_listing_expense_retention, authorize_listing_expense_retention, ledger_assert_listing_retention; staff_financial_command_outcome, staff_settlement_diagnostics; funding/treasury/proceeds/expense/sale/overrun domain commands |
| A06 | notifications, admin-audit-inbox | investor_inbox, investor_notification_read, staff_notification_inbox, staff_notification_read, owner_audit_search/export; notification worker/outbox delivery functions after reservation |
| A07 | treasury-export-jobs, operational-activity-reports, financial-activity-report, listing-activity-report, financial-reporting, domain-reporting, management-reporting | list_treasury_export_jobs, enqueue_treasury_export, read_treasury_export_job, cancel_treasury_export_job, staff_operations_activity, staff_compliance_activity, staff_treasury_export, staff_treasury_activity, staff_financial_activity, listing_activity_report, staff_treasury_overview, staff_financial_overview, own_broker_overview, staff_operations_overview, staff_compliance_overview, management_overview |
| A08 | amendments, listings, listing-review, shipment-execution | incident_report, incident_decide, incident_execute_zero_writeoff, incident_resale_preflight, amendment_read/propose/decide, trade_* listing lifecycle, listing_decide_review, shipment_execution_read, shipment_execute |
| A09 | readiness-probe, request-telemetry | No financial SQL ownership; new metrics/restore tooling only, reserve any database objects with B01 |
| A10 | none: read-only production source; tracker and evidence only | none |
| B01 | app, shared generated contracts, shared CI, package/config/test harness composition | shared ledger_post, fund_listing, bank claim primitives and unassigned objects: coordinate domain owners, no independent semantic rewrite |
| B02 | no backend domain writes; integrated browser/device test scope | none |
| B03 | no production domain writes; release evidence only | none |

**Shared boundary rules:** B01 alone edits app.ts composition/inline handlers, common generated API artifacts, package manifests/lockfiles, shared test fixtures/runner, CI workflows, root/master trackers, migration reservation ledger and global financial primitives. A01 owns db/config/server/auth domain proposals but db.ts, config.ts and server.ts changes require B01 checkout/lease; B01 is sole writer while leased, A01 supplies patch request. A04 owns admin-read-contracts.ts but shared response schema changes are B01 integration-only until relevant consumers approve. A08 owns listing review/classification evidence, A05 owns shareholder settlement economics; A04 owns master configuration HTTP projections, A05 owns pinned financial rule execution. A06 owns delivery and notification inbox, domain owners alone change their own transaction/event producers. A07 consumes financial data, cannot modify ledger. A10 cannot edit production files. All other files (including tests not explicitly assigned) require exact-path reservation; domain-specific new tests in unique workstream-named files can be reserved by B01. Shared SQL objects require exact signature/definition ownership, grants and dependent caller analysis; no competing CREATE OR REPLACE.

### Immutable migration inventory and reservation protocol
- Merged 198–210 remain byte-identical; A05 owns future additive settlement definitions, never old files. 198 preparation; 199 outcome; 200 liability; 201 allocation; 202 retention; 203 correction; 204 recoverables; 205–207 recovery; 208 approval; 209 execution; 210 scoped writer/Reserve. Preserve original 171–183 historical aliases, 56 barriers, 112 triggers, global fallback.
- Known active reservations #124 149/150/170, #121 184/185. At inspection other listed open PRs add no migrations. Prior retained inventory remains partial; deployed inventory unverified. **No numeric range is allocated by this plan.** B01 sole allocator, first refresh main/open PRs/all retained branches and operator-supplied deployed names/checksums/order, then reserve exact ID, filename, function signatures, dependency ordering and owner/PR in [MIGRATION-RESERVATIONS.md](workstreams/MIGRATION-RESERVATIONS.md). No SQL until approved collision-free reservation. No renumbering merged/applied identities. No live migration.
- Active file leases: #124 db.ts, expenses.ts, shipment-execution.ts, expense-evidence.ts, step-operations.ts and associated SQL/tests/scripts; #121 app.ts, db.ts, listings.ts, configuration proposal/template files and tests; #122 restricted-treasury.test.mjs and 014_treasury_execution_smoke.sql; #139 restricted-waiver.test.mjs and native policy scripts; #132 native workflow files; #142/#143 admin integration workflow and browser installer scripts. Existing PRs retain priority; no A/B stream writes these until released or explicit coordination. Refresh changed-file lists at every iteration.

### Dependency contracts
| Owner | Consumers / required dependencies | Deliverable boundary |
|---|---|---|
| A01 | B01 controls edits to common runtime/config composition; all domains consume authenticated actor interface | IAM, KYC, approval, least privilege, security, evidence/scanner and runtime acceptance. |
| A02 | A01 actor/eligibility; A06 event delivery; A05 enforces approved financial consent via agreed interface | Legal publication, comments, consent lifecycle and policy. |
| A03 | A05 ledger and shared bank claim contract; A01 actor/eligibility; A06 events | Manual bank MB-02/03/46, reversal/refusal gaps, external provider contracts and authorized sandbox. |
| A04 | Read-only consumers of A05–A01, A06–A02; no domain mutation edits; B01 composes app.ts and generated declarations | Authoritative scoped projections, schema/cursor/version and cross-app dependency traceability. |
| A05 | A08 incident facts; A03 verified bank claims; A01 actor authorization; A06 transactional event interface | SHS then RDC; corrections and recovery; retention; lifecycle and reconciliation. Preserve old groups 01–06 internal order. |
| A06 | Domain owners insert events via agreed transaction contract; A02 owns consent rules; A09 operational monitoring | Event producers via owner handoff, delivery worker and preferences; no domain-owned code edits. |
| A07 | A05 posted journal/read contracts; A03 bank facts; A01 access; A04 API composition | Amendment-aware reports, exports, retention and workload evidence. |
| A08 | A05 owns all ledger effects and shareholder economics; A01 eligibility; A04 versioned contracts | Resale, insurance, salvage, reclassification and incident evidence. Only policy-approved decisions; A05 implements monetary execution. |
| A09 | A01 runtime security; A06 worker metrics; B01 CI/config integration | Restore, supply chain, operational monitoring, metrics and operator acceptance. |
| A10 | Routes verified findings to owning A stream; cannot implement cross-domain fixes independently | All 32 parents, 25 residuals, 19 policies and retained-branch semantic audit. |
| B01 | Consumes accepted domain changes; resolves cross-domain integration and reservations | Integration, full CI, security, financial race/rollback, performance. |
| B02 | B01 accepted candidate and app owners | Consolidated browser and actual Web/Android/iOS, signing/device acceptance. |
| B03 | B01/B02 and operator/legal authorization | Applied inventory, UAT, hosting/security and explicit release decision; no activation. |
Contract handoff records producer, consumer, exact route/SQL signature, version, source SHA, actor/permission, input/output schema, errors, idempotency, transaction boundary, lock order, exact cents where relevant, event schema and test evidence. Consumers use existing contracts or local fixtures clearly marked provisional; never infer approved financial rules, invent endpoint contracts or claim fixture-only integration. Producer owns implementation; B01 integrates shared registration/generated artifacts. Breaking changes require producer/consumer approval and compatibility tests.

### Merge and execution sequencing
1. B01 publishes current shared baseline and leases; all branches derive from latest accepted main plus reviewed tracker baseline (do not merge unaccepted A05 into other streams). Until plan merges, other branches may reference this tracker by exact commit; no copying A05 source. A05 continues #147.
2. A10 audit and A09 operational preparation can run alongside A05–A02. A01, A06, A07, A02 can implement bounded owner-local work immediately; A08/A03/A04 dependent financial slices wait for producer contracts, not all financial implementation. No concurrent edits to shared files. One whole safe implementable group per session, no routine approval pauses.
3. B01 reviews dependency DAG and merges accepted independent PRs individually into main in producer-before-consumer order; A05 financial prerequisites before dependent A08/A03/A04/A07 slices. A06 event interface before dependent producers; A01 authorization contract before dependent routes; A02 consent authority before enforcement. Cycles resolved through versioned additive interfaces, not bypasses. Exact-head synchronized mandatory CI and separate owner merge authorization apply. Do not merge blocked consumers or mark deferred jobs passed.
4. B01 integrates remaining cross-domain patches and runs integrated acceptance, then B02 consolidated real-browser/platform acceptance, then B03 staging UAT/release evidence. No automatic deployment or live migration/financial activation. Browser batch obligations remain mandatory throughout.
5. Each stream updates only its own tracker with file/function leases, dependency handoffs, blockers, implementation, exact SHA/run/job/test evidence and next action. B01 reconciles root and master requirements; A10 supplies audit findings, not duplicate task IDs. Preserve 32 parents, 25 residuals, 19 policy items and 18 old groups. Review all affected parent/residual mappings before closure.

## Legacy group requirements — retained traceability (not independent work assignments)

Original 18 groups preserved verbatim below for requirement coverage. Execute only through the assigned A/B owner above; overlapping acceptance is a dependency/handoff, not duplicate implementation authority.

### Group 01 — Cycle 18.2: shareholder settlement (critical path)
- [ ] **SHS-01** — Independently approved pinned shareholder classification, eligibility and exact version/terms. Existing status: Pending.
- [ ] **SHS-02** — Genuine Treasury funding approval, immutable journal and original contribution weights. Existing status: Pending.
- [ ] **SHS-03** — Exact positive profit split, principal/loss treatment, buyer odd cent, destination identity and conservation. Existing status: Arithmetic regression candidate cb4141a78541bd5a232ab5f97a215b172c4185fc; typed distribution and persisted destination verification pending.
- [ ] **SHS-04** — Immutable typed independent approval with source/candidate/plan digest and post-lock authorization. Existing status: Pending.
- [ ] **SHS-05** — Dedicated gated atomic execution, persisted allocations, journals, immutable receipt and closure checks. Existing status: Pending.
- [ ] **SHS-06** — Genuine posted shareholder shortfall through approved domain workflows. Existing status: Pending.
- [ ] **SHS-07** — Verified receipt-bound recovery principal/profit classification and original weights. Existing status: Pending.
- [ ] **SHS-08** — Genuine Reserve income contention, rollback and replay against authorized transfers. Existing status: Pending.
- [ ] **SHS-09** — Direct generic reversal denial and original record preservation. Existing status: Regression candidate c051258e3b42367070ec22bc063b53a35072e5df; CI acceptance pending.
- [ ] **SHS-10** — Fresh exact-HEAD PG17/18, migration and applicable CI evidence and register reconciliation. Existing status: Pending.
- Keep nonshareholder exclusions in 208/209/210; migration 201 retains related-party and Sharia documentary verification blockers. Reuse pinned shareholder terms and Treasury funding sources; dedicated typed path only. New additive migration if required, no changes to 198–210.
- SHS-09 existing Reserve reversal regression is not proof of shareholder reversal acceptance. SHS-03 calculator arithmetic is not actual persisted distribution.

### Group 02 — Finish Cycle 18: synchronization and Reserve domain
- [ ] RDC-07: genuine qualifying Treasury profit classification and Reserve income contention versus actual authorized transfers; no synthetic opening balance presented as income.
- [ ] RDC-08: fresh PG17/18, upgrades, applicable CI and formal register acceptance.
- [ ] Reconcile four remaining parents: Reserve domain contention, global fallback disposition, final integrated engineering, register closure. Preserve fallback until equivalent safe behavior proven and authorized.
- [ ] Verify bounded contention, stale source/cash, role revocation, distinct actor, replay, exact journal, rollback, locks and immutable receipts; reconcile 56/112 inventory.

### Group 03 — Cycle 19: corrections and recoverable discharge
- [ ] Extend merged correction/recoverable foundations to actual approved adjustments, positive additional credit, recovery/discharge and original-source reconciliation.
- [ ] Verify suspended/held wallet accounting, no negative spendable balance, no automatic offset/debit, zero-distribution completion and approval/replay. Block unresolved recovery offsets and correction sequencing.
- [ ] Prove actual persisted correction/recovery journals and no mutation of original settlement, audit and outbox; actor/role, concurrency and failure regressions.

### Group 04 — Cycle 20: late recovery and evidence
- [ ] Extend accepted first nonshareholder recovery to genuine shareholder Treasury principal/profit and original contribution weights.
- [ ] Implement only authorized pre-settlement, cumulative, partial/excess and post-settlement disposition; preserve no new fee/manager share and verified bank claim identity.
- [ ] Reconcile paid distributions, receipts, closure, recovery and correction; no unsupported allocation/refund policy. Test replay, duplicate bank references across modules and exact balances.

### Group 05 — Cycle 21: expenses, exceptional loss and shareholder/Reserve
- [ ] Reconcile approved unpaid expense cost, retention floor and exact supplier payment once, no double deduction.
- [ ] Independently approved unused-retention settlement adjustment and insufficient/excess retention case; do not infer fee/allocation/funding rules.
- [ ] Qualifying shareholder floor, buyer odd cent, loss/principal and Reserve remainder; coordinate SHS and RDC evidence rather than duplicate tasks.
- [ ] Related-party market comparison and independent review, exceptional loss beyond capital, Sharia documentary prerequisite and active-listing transition policy; retain blockers.

### Group 06 — Cycle 22: lifecycle, durable outcomes and reconciliation
- [ ] Reconcile source, effective amendment, allocation, journal, subledger, escrow, bank claims and protected balances; comprehensive exact discrepancy detection and immutable reporting.
- [ ] Complete actor/request/version/payload-bound command outcome discovery and recovery, no cross-party reads or duplicate writes.
- [ ] Separate investor completion from listing closure, stage 6 semantics, audit/outbox and actual posted status; own participant projection and restricted pagination.
- [ ] Prove real posted fixtures, original-source refunds, corrections and unresolved discrepancy handling without rewriting history.

### Group 07 — Cycle 23: restricted runtime/security
- [ ] Inventory all effective grants, definer ownership/search_path, indirect role reachability, raw ledger/table mutation and restricted DB/HTTP paths.
- [ ] Verify IAM/approval/onboarding provisioning, evidence isolation/scanner, current role/revocation/session/MFA, maker-checker, cross-party denial, TLS and fail-closed configuration.
- [ ] Reconcile actual deployment requirements (Supabase Data API exposure, production ClamAV, secret/network/storage security) separately from disposable tests; no live changes.

### Group 08 — Cycle 24: all application contracts
- [ ] Reconcile every IBD-01–30 and IBD-M1–M5 to actual current routes/schema/migration and canonical parent; map all 18 Investor parents and 134 findings without duplicating IDs.
- [ ] Admin Treasury TRS-01–10 / ADM-076–081, configuration #121, operations #124; Deal Broker #118; Investor #135/#139/#144; verify exact current PRs and coordinate ownership, no unrelated PR edits.
- [ ] Complete authoritative own allocations/receipts/ledger entry detail, date-bound statements/export and period metrics, equity/valuation and schedule only under approved policy; secure legal/evidence/consent and event contracts.
- [ ] Exact generated API drift, restricted HTTP, errors/cursors/versioning, actual app integration and authorization; no invented endpoints or expected return/date.

### Group 09 — Cycle 25A: incidents, resale, reclassification, insurance, salvage
- [ ] BE-20-R1–R4 and R5 cross-links: approved buyer/market/evidence/previous invoice treatment, reclassification effective-time and consent, insurance/salvage verified bank claims and combined recovery; implement gated independent exact commands only after policy approval.

### Group 10 — Cycle 25B: notifications and workers
- [ ] Domain producers including settlement/adjustment and staff comments, transactional outbox, authorized recipient, rollback/dedup/replay.
- [ ] Provider/consent/token/preferences, leases/retry/dead letter, restricted worker lifecycle/shutdown/supervision and authorized sandbox acceptance. Coordinate #144. No external activation.

### Group 11 — Cycle 25C: reporting and exports
- [ ] Amendment-aware scoped aggregate/report, full account totals and own statement/receipt exports; actual restricted login/HTTP processor lifecycle, pagination/cancellation/retry.
- [ ] Approved retention/schedule, expiration and populated-data workload budgets/benchmarks. Avoid fabricated analytics or totals.

### Group 12 — Cycle 25D: payments and manual banking
- [ ] MB-02 legal confirmation holding client funds; MB-03 actual receiving accounts and authorized record/approve staff; MB-46 synthetic staging two-staff run (procedure exists).
- [ ] Reconcile #133/#136 reversal reference treatment, repeated withdrawal refusal recovery, actual manual bank and payout operator reconciliation; approved rules only.
- [ ] External provider selection, signed provider-bound webhooks, durable event ingestion/finality/replay, fees/refunds/chargebacks, external payouts, exact journal and sandbox reconciliation. Separate future provider decisions from manual bank completion.

### Group 13 — Cycle 25E: restore, supply chain, monitoring
- [ ] Real disposable cross-cluster restore including roles/ACL, restricted login/domain checks and operator recovery procedure.
- [ ] Installed artifact/OS inventory, advisories/exceptions, reproducibility, verified pins/provenance.
- [ ] Queue backlog/age/dead letter thresholds, actual worker scenarios and failure transitions; restricted supervision, exporter/alert delivery and operational evidence; no sensitive metric labels or unauthorized production activation.

### Group 14 — Cycle 25F: legal and common services
- [ ] Approved publication authority/content, versioned legal administration HTTP lifecycle, independent authorization, stale/concurrent denial.
- [ ] Staff comment scope, reassignment isolation, audit/outbox, replay/pagination/rollback.
- [ ] Mandatory consent applicability/reacceptance/revocation and financial enforcement only with approved policy; preserve KYC jurisdiction/configuration dependencies.

### Group 15 — Cycle 25G: full backend reconciliation
- [ ] Complete remaining 80 inventory-only comparisons and semantic source/test review of divergent and prior ahead branches; refresh exact refs and migration inventory. Prior counts from #146, not a new full audit.
- [ ] Reconcile all historical subtask rows, 32 parents, 25 residuals, 19 confirmed policy items and common services; preserve original BE-19 numbering alias.
- [ ] For each item record source/SQL/API, actual missing behavior, owner, tests, PR, SHA, CI evidence and blocker. Close only verified scope, no duplicated IDs or blanket completion.

### Group 16 — Cycle 26: integrated engineering
- [ ] Fresh exact-HEAD PG17/18 and applicable upgrade/restore checks, exact API, restricted runtime, all relevant backend/security/financial checks.
- [ ] Actual positive/negative financial fixtures, deterministic race/rollback/replay and performance/load/security acceptance; correct confirmed failures only.

### Group 17 — Cycle 27: application acceptance
- [ ] Full applicable Web/Android/iOS and three mandatory policy gates on synchronized candidate under CI V2 (or separately approved successor).
- [ ] Consolidated real-browser journeys across Investor/Admin/Deal Broker. Reconcile batch counter and browser infrastructure #142/#143; deferred/skipped is not passed. Verify device/signing acceptance separately.

### Group 18 — Cycle 28: staging and release readiness
- [ ] Operator-verified applied migration names/checksums and sequence, compare accepted repository history; no live migrations.
- [ ] Approved staging synthetic UAT across all three apps, two-person financial flows, bank/provider reconciliation, backup/restore and operational security.
- [ ] Signed policy and Sharia documentation, legal/compliance, production hosting/data residency/TLS/secrets/scanner/monitoring and explicit release decision.
- [ ] Deployment, live migration, provider/worker and financial activation each require separate authorization; do not execute as part of this tracker.


## Canonical residuals — all open

- [ ] BE-20-R1 — Financial resale execution: approve replacement buyer identity evidence, treatment of previous invoices/receipts/refunds/allocations, market-price proof and versioned owner approval; implement gated independently authorized execution with rechecked compliance, evidence, immutable history and reconciliation.

- [ ] BE-20-R2 — Shareholder reclassification: approve prospective/retrospective treatment, pinned terms, consent and existing treasury economics before implementation; preserve owner approval and market-price review.

- [ ] BE-20-R3 — Insurance recovery: approve claim/payer/bank proof, verified receipt allocation, partial/excess/combined recovery and closure/reconciliation; implement only after policy approval.

- [ ] BE-20-R4 — Salvage recovery: approve verified proceeds evidence, payer/bank proof, allocation and closure including combined recovery and original receipt reconciliation; implement only after policy approval.

- [ ] BE-20-R5 — Late recovery disposition: approve pre-/post-settlement allocation, refund, correction journals, beneficiary and paid-distribution adjustments; implement only after policy approval.

- [ ] BE-21-R1 — Trusted settlement proposal, immutable inputs and independent financial approval.

- [ ] BE-21-R2 — Amendment-aware settlement preparation and anonymized participant breakdown.

- [ ] BE-22-R1 — Atomic distribution posting, listing completion, stage 6, audit and outbox; exact replay and rollback.

- [ ] BE-22-R2 — Compliance hold accounting, zero-escrow completion and correction handling.

- [ ] BE-23-R1 — Remaining domain notification integration, rollback and concurrency acceptance.

- [ ] BE-23-R2 — External providers, consent, restricted worker lifecycle and supervision.

- [ ] BE-24-R1 — Amendment-aware reporting and restricted export processor acceptance (including real restricted login/HTTP lifecycle).

- [ ] BE-24-R2 — Reporting retention, scheduling and performance acceptance.

- [ ] BE-30-R1 — Comprehensive source, settlement and journal reconciliation.

- [ ] BE-30-R2 — External payment reconciliation and financial release validation.

- [ ] BE-25-R1 — Real payment provider selection/configuration, provider-bound signed webhook attestation, durable event ingestion and replay/recovery acceptance.

- [ ] BE-25-R2 — Approved wallet credit, external payout, fees, reversals/chargebacks, recovery and exact journal reconciliation; no invented policy or activation.

- [ ] BE-26-R1 — Cross-cluster backup/restore, role recovery and approved operator procedures with domain/security acceptance.

- [ ] BE-26-R2 — Operator-verified deployed migration history/inventory before any separately authorized live migration.

- [ ] BE-27-R1 — Installed artifact/OS package security inventory, reproducibility and provenance; action modernization and supply-chain certification remain separate.

- [ ] BE-28-R1 — Queue backlog, age and dead-letter metrics and acceptance.

- [ ] BE-28-R2 — Production exporter, alert delivery, restricted worker supervision and operational acceptance; no launch authorization.

- [ ] BE-CS-R1 — Legal administration HTTP endpoints and lifecycle acceptance under approved publication authority and content policy.

- [ ] BE-CS-R2 — Staff comments, audit and notification integration with scoped authorization and concurrency acceptance.

- [ ] BE-CS-R3 — Approved mandatory consent enforcement, revocation and applicable financial consent rules.

## 3. Residual ownership and exit criteria
| Canonical ID | Primary cycle (historical matrix) | Supporting cycles | Minimum acceptance |
|---|---|---|---|
| BE-20-R1 | 25A | 18, 22, 24, 26 | Approved replacement buyer and prior invoice/receipt/refund treatment; independent execution, compliance, market proof, immutable audit and exact reconciliation. |
| BE-20-R2 | 25A | 16–18, 21, 24, 26 | Approved effective-time and consent rules, pinned terms and Treasury economics; versioned independent decision; historical rule and allocation preservation. |
| BE-20-R3 | 25A | 18, 20, 22, 26 | Approved claim/payer/bank proof, partial/excess/combined allocation and closure; verified receipt and exact independent journal. |
| BE-20-R4 | 25A | 18, 20, 22, 26 | Approved proceeds and payer/bank evidence, combined recovery and original receipt reconciliation; independently authorized exact posting. |
| BE-20-R5 | 20 | 10–12, 14–15, 17–19, 22, 26 | Actual original-contributor pre/post-settlement recovery, independently verified source and Treasury classification, no unauthorized fee/manager share/offset; supported corrections, replay and cumulative cases only under approved rules. |
| BE-21-R1 | 16 (reopen verification in 17) | 1–4, 6–8, 18, 24, 26 | Immutable exact latest source/rule/plan, independent financial approval, stale and self-approval denial, historical denial, return/replay and actual positive PG17/18 fixture. |
| BE-21-R2 | 24 | 1–4, 8, 16, 18, 22, 25C, 26 | Exact effective amendment/source reconciliation, completeness and immutable version, own/anonymized participant projection with cross-party denial and pagination. |
| BE-22-R1 | 17 | 16, 18, 22, 24, 25B, 26 | Approved proposal, allocations/distributions, exact balanced journal, immutable receipt, separate investor and listing completion, stage 6, audit/outbox; replay, failure rollback and concurrent winner. |
| BE-22-R2 | 19 | 6, 9–11, 16–18, 20–21, 23, 26 | Compliance-held/wallet accounting under confirmed policy, zero completion without journal, version-bound corrections and supported recoverable discharge; no automatic wallet debit or unapproved offset. |
| BE-23-R1 | 25B | 17, 22–24, 26 | Domain event coverage incl settlement/adjustment and staff comments; scoped recipients, transactional outbox, rollback, deduplication and concurrent delivery acceptance. |
| BE-23-R2 | 25B | 23, 25D–25E, 26, 28 | Approved provider and consent rules, restricted worker lifecycle, lease/retry/shutdown, supervision and authorized disposable or staging delivery acceptance. |
| BE-24-R1 | 25C | 18, 22–24, 26 | Amendment-aware exact aggregates, scoped reporting and real restricted login/HTTP export lifecycle; pagination, isolation, cancellation/retry and processor acceptance. |
| BE-24-R2 | 25C | 25E, 26, 28 | Approved retention/scheduling, measured workload budgets, authorization and retention expiry; repeatable populated-data performance and operational acceptance. |
| BE-30-R1 | 22 | 1–5, 17–21, 24, 25C, 26 | Comprehensive exact source-to-allocation-to-journal, external claims where applicable, protected balances, recoverables and lifecycle reconciliation; discrepancy detection, immutable reports and real posted fixtures. |
| BE-30-R2 | 28 | 22, 25D–25E, 26–27 | Provider/bank finality and independent reconciliation, release checklist with exact HEAD, deployed inventory, restricted runtime, UAT and signed authorization; no self-certification. |
| BE-25-R1 | 25D | 23, 25B, 26, 28 | Approved provider, verified signed provider-bound webhook, durable identity, duplicate/replay and recovery, external reconciliation in approved sandbox; no live activation. |
| BE-25-R2 | 25D | 18–20, 22–23, 26, 28 | Preserve manual bank #133; approved external wallet credit/payout, fees, reversals/chargebacks and recovery, exact journal and authorization, duplicate/overdraft denial. |
| BE-26-R1 | 25E | 23, 26, 28 | Cross-cluster backup/restore of actual disposable data, roles/ACL and restricted-login/domain checks, documented recovery procedure with operator acceptance. |
| BE-26-R2 | 28 | 13, 25E, 26 | Compare operator-supplied deployed migration names, checksums and applied sequence to accepted repository history; reconcile collisions and approve rollout separately; no live migration. |
| BE-27-R1 | 25E | 23, 26, 28 | Actual installed artifact/OS inventory, advisory coverage and exceptions, reproducibility, verified pins and provenance; independent artifact evidence and supply-chain acceptance. |
| BE-28-R1 | 25E | 25B, 26, 28 | Bounded backlog/age/dead-letter metrics, real worker scenarios, retry and failure transitions, no high-cardinality sensitive labels; acceptance thresholds documented. |
| BE-28-R2 | 25E | 25B, 23, 26, 28 | Approved exporter and alert delivery, restricted worker supervision, service health and failure recovery evidence; staging operator acceptance without production activation. |
| BE-CS-R1 | 25F | 23–24, 26, 28 | Approved legal publication authority/content, versioned scoped HTTP lifecycle, audit, independent authorization, restricted runtime and concurrent/stale denial. |
| BE-CS-R2 | 25F | 22–24, 25B, 26 | Scoped staff comments, audit and notification integration, role/reassignment isolation, exact replay, pagination and concurrency/rollback acceptance. |
| BE-CS-R3 | 25F | 23–24, 25B, 25D, 26, 28 | Approved consent applicability, versioning/revocation and financial enforcement; no inferred mandatory consent; scoped read/write and stale/revoked denial. |
Cycles 16/17 were advanced by Batch 4A; remaining broad BE-21-R1/BE-22-R1 closure is carried by Groups 01–08 and 15–18. No old red baseline or unmerged status overrides the current merged scoped evidence.

## Parent requirements
| ID | Requirement | Reconciled evidence |
|---|---|---|
| BE-01 | Staging security and authentication | TLS and restricted startup present; MFA/staging acceptance remains |
| BE-02 | IAM and user administration | 041 SQL identical to main 047; provisioning acceptance remains |
| BE-03 | Approval engine completion | 041/042/043/049 lifecycle/history slices; full legacy equivalence pending |
| BE-04 | Investor registration and KYC | 043 SQL identical to main 048; KYC policy and staging acceptance remain |
| BE-05 | Deal Broker registration | 044 function inventory matches; body differences pending review |
| BE-06 | Master data and configuration | 045 SQL identical; #121 configuration candidate unmerged |
| BE-07 | Listing lifecycle completion | 046 and 042/052/059 SQL identical; policy and cross-domain acceptance remain |
| BE-08 | Investor read API completion | Read APIs integrated in slices; #138 merged; client dependencies remain |
| BE-09 | Wallet and investment validation | Manual bank and #136 fix ancestors of main; gated and operational acceptance remains |
| BE-10 | Staging integration and regression testing | Staging UAT remains |
| BE-11 | Treasury funding completion | Treasury funding integrated gated; #122 ongoing; #131 merged; reconcile overlap |
| BE-12 | Shareholder management and deposit waivers | 059 SQL identical; shareholder settlement/classification incomplete |
| BE-13 | Listing cancellation and refunds | Cancellation/refund integrated gated; edge cases and UAT remain |
| BE-14 | Withdrawal and approval engine | Manual payout integrated gated; MB-02/03/46 and external provider remain |
| BE-15 | Shipment execution and step management | Shipment execution integrated; #124 149/150/170 unmerged |
| BE-16 | Expense management and approvals | Expense approvals integrated; #124 evidence and merged #131 liability overlap |
| BE-17 | Sales invoices and receipt management | Sales/receipt integrated; actual bank acceptance remains |
| BE-18 | Escrow and proceeds utilization | Proceeds integrated; combined reconciliation remains |
| BE-19 | Live shipment plan amendments | Overrun #57 and amendment #58 integrated; retain historical numbering alias |
| BE-20 | Incident, loss and write-off management | Amendments integrated; BE-20-R1–R5 remain; #131 recovery slices merged, gated; broader recovery remains |
| BE-21 | Settlement calculation and approval | Settlement diagnostics integrated; #131 approval and preparation merged for scoped cases; broader approval remains |
| BE-22 | Profit distribution and ledger posting | Distribution previews integrated; #131 gated atomic execution/recovery merged for nonshareholder scope |
| BE-23 | Notifications and background workers | Worker foundations integrated; remaining event/provider/supervision scope open |
| BE-24 | Dashboards and reporting APIs | Reporting foundations integrated; retention/workload/amendment coverage open |
| BE-25 | External payment integration adapters | Manual bank integrated; external provider/webhook/fee/reversal acceptance open |
| BE-26 | Database backup, restore and migration management | Upgrade foundations; deployed inventory and operator restore acceptance open |
| BE-27 | Dependency security and reproducible builds | Dependency evidence integrated; final provenance/acceptance open |
| BE-28 | Monitoring, logging and alerting | Metrics foundations; production alerts/supervision open |
| BE-29 | Performance, concurrency and security testing | Concurrency slices; integrated security and workload acceptance open |
| BE-30 | Financial reconciliation and release validation | Diagnostics integrated; #131 financial reconciliation slices merged; comprehensive reconciliation remains |
| BE-31 | Production infrastructure and deployment | Production infrastructure and authorization remain |
| BE-32 | Final UAT and release acceptance | Consolidated browser, staging UAT and release authorization remain |

All 32 parents are accounted for in the table, not independently certified. Parent rows inherit group verification and remaining UAT; no blanket completed percentage.

## All 19 confirmed policy items — implementation trace
| Item | Primary delivery / verification cycle | Concrete acceptance |
|---|---|---|
| 1 Half-up capped fee | 17, 26 | Exact half-up on approved receipts, capped at gross; pinned rule and actual journal |
| 2 Signed largest remainder | 17, 18, 26 | All original contributor weights, deterministic exact cents incl loss |
| 3 Exceptional loss beyond capital | 21, 26 | Independently approved case, no invented negative payout |
| 4 Zero distribution | 17, 26 | Independent approval and completion, no artificial ledger movement |
| 5 Suspended wallet credit | 19, 23, 26 | Correct wallet credit and withdrawal restriction, no unauthorized spend |
| 6 Shareholder floor and Reserve remainder | 21, 26 | Trusted pinned terms, exact aggregate floor and reserve journal |
| 7 Buyer odd cent | 21, 26 | Verified buyer/manager identities, correct split including same beneficiary |
| 8 Reserve to Treasury | 21, 26 | Independent owner approval, exact balance-bound transfer |
| 9 Late recovery | 20, 26 | Original contributors, no additional fee or manager share |
| 10 Treasury late recovery | 20, 26 | Independently attested principal/profit, split positive profit only |
| 11 Immutable correction | 19, 26 | Original version and journal preserved, exact independent adjustment |
| 12 Unrecovered overpayment | 19, 26 | Audited recoverable recognition and supported discharge, no automatic wallet debit or offset |
| 13 Unpaid approved expense | 21, 26 | Recognized cost and enforced listing-specific floor |
| 14 Expense payment | 21, 26 | Exact unreversed supplier journal reduces liability/floor once, no double cost |
| 15 Unused retention | 21, 26 | Independent release bound; fee/allocation unresolved until approved |
| 16 Excess retained expense | 21, 26 | Case-specific approval, no invented funding treatment |
| 17 Separate completion/closure | 22, 24, 26 | Investor completion and listing closure independent, authoritative projection |
| 18 Related-party comparison | 21, 23, 26 | Actual comparison evidence and independent review; no fixed tolerance inferred |
| 19 Sharia approval | 28 | Documentary verification of owner confirmation, before release |

Unresolved expense-adjustment fee, recovery offset, active-listing transition, provider-specific policies and remaining three decisions are not approved by this map. Keep specialized controls fail closed until authoritative decisions. Preserve historical v1.0 and existing approved rule identities.

## 4. Change control and acceptance record (per group)
- [ ] Re-read exact main, branch, source specs and relevant existing PRs; verify reservations before any additive SQL. Preserve merged migration blobs and original branches.
- [ ] Record canonical IDs and exact implemented scope, affected files, tests, policy authority, owner and blockers; use authored/verified/merged/blocked/deferred/accepted distinctly.
- [ ] Actual exact-head workflow/job evidence and positive/negative test counts; no skip CI, fabricated results or unnecessary reruns. Use draft PR for development; mark ready only after group scope is implemented and authorized.
- [ ] Financial controls: immutable source/rule/approval, actor and maker-checker, exact cents, deterministic locking, idempotency, rollback, protected journal and audit/outbox. Disposable test gates only; disabled outside test.
- [ ] Maintain canonical root tracker, cycle matrix and policy register through reviewed evidence; coordinate open #146 without replacing its work. No release or staging acceptance by documentation alone.

No code, migrations, deployment or financial gates changed by creation of this file.


## B01 working coordination overlay — 2026-12-14

Imported verbatim from #147 planning HEAD `dc123604959fc50a2cacac37933fe82c21689b1f` (blob `f756610b1b230a7ee6a42dfac6f4ce2dddbdff9d`), plus this overlay only. See [B01](workstreams/B01.md) and [reservation ledger](workstreams/MIGRATION-RESERVATIONS.md), draft #152. Existing 34 A01–A05 source/test leases retained; 16 additional A06–A09 source/test leases and one A10 evidence path. Cumulative 50 source/test paths + 1 evidence path, 12 SQL intent reservations, zero migration allocations. A01 #148, A02 #149, A03 #150, A04 #151, A05 #147; A06–A10 may activate designated branches with scope limits and fresh conflict check. All ten have bounded independent work available; shared/SQL/financial policy/acceptance gates remain. B01 controls master/ledger/B01; semantically reconcile #147 and retain every original row and individual execution evidence. No implementation/engineering completion implied.


## B01 third coordination overlay — 2026-12-14

Draft #152: 177 verified branch heads (172 scanned plus 5 newly activated from same exact main), 151 main SQL files, max retained ID 210, fresh staging 51 receipts/39 exact numbered. Reserved new additive IDs 211 A04 #151 and 212 A05 #147, 26 cumulative exact SQL ownership intents, no new live migration. Existing 51 file reservations preserved; B01 exclusive integration guard/test adds two shared paths. A06–A10 branches created at exact main, no draft PRs yet. [Ledger](workstreams/MIGRATION-RESERVATIONS.md) controls scope, handoffs, shared-write decisions, bootstrap blocker and prior CI. No canonical requirement or acceptance count changed.

## B01 coordination overlay — 2026-12-15

Current owner mandate supersedes individual domain-file leases; shared coordination remains B01. See [tenth ledger checkpoint](workstreams/MIGRATION-RESERVATIONS.md). A01 confirmed fixture correction assigned #148; IBD-24 A03/A07 producer-consumer contract assigned, IBD-12 additive review pending. B01 shared runtime guard now includes three merged immutable settlement/Reserve relations with real restricted-grant regression authored; fresh exact-head acceptance required. Existing 211–216 preserved. No canonical parent, residual, financial policy or staging acceptance count changed. Prior B01 main synchronized at `0be2f5ab36c241908fae6ffb8e8f771539ead5d6`.
