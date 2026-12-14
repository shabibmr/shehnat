# Backend — remaining implementation and acceptance tasks

Status date: 2026-12-14 (IST). Baseline main and Batch 4B: `a9b768bd3acb35f2553dc9e1a5be38d0cefd53eb`. This is the consolidated **remaining-work execution tracker**, not a replacement for the root canonical requirements or signed policy. All IDs retain their original meaning. Do not count a parent, residual, cycle, and its subtask as four separate deliverables. No release authorization.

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

## 2. Whole-group execution sequence

Group labels below are execution aliases, not new canonical BE IDs. Groups can be split into independent draft PRs only with explicit scope and dependency traceability. Complete one whole safe implementable group per iteration; retain blocked items and never fabricate documentary evidence. Independent engineering can proceed while an external decision is pending.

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
