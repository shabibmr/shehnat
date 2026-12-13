# Backend Batch 4 — cycle-to-task execution and acceptance matrix

Recorded 2026-12-14. Draft PR #131 only. Reviewed baseline `8c824105c0ce56a3c9165996847c253b08ecd3d5`, main `0cd687f1e208ac2073fa34d87d0adced5993f2a3`.
This is a proposed execution control register, not a replacement for the canonical task tracker, signed policy, or release certificate. Cycle numbers are planning identifiers, not new BE task IDs. All 25 residuals stay open. Every canonical residual has one primary accountable cycle and may have multiple supporting cycles. Do not count implementation, CI deferral, or a documentation change as closure.

## Canonical sources
- [Root master TASKS.md](../../TASKS.md): canonical 32 BE parent tasks and 25 open residual IDs. There is no separate production/backend/TASKS.md at this baseline.
- [Batch 4 completion register](BACKEND-BATCH4-FINANCIAL-COMPLETION.md): historical cycle checkpoints, evidence, lock inventory, 25 residual register.
- [Financial policy v1.1 implementation register](financial-rules/SHEHNAT-FBR-001-v1.1-IMPLEMENTATION.md): 19 confirmed consolidated items of stated 22; no assumptions for missing decisions.
- [Investor dependencies](INVESTOR-BACKEND-DEPENDENCIES.md): cross-app traceability; preserve 18 parent tasks and 134 findings; no duplicate tasks.
- [Admin completion plan](../../production/admin/COMPLETION_PLAN.md), [Admin tasks](../../production/admin/TASKS.md), [Investor tasks](../../production/investor/TASKS.md), [Deal Broker tasks](../../production/deal_broker/TASKS.md), [CI policy](../../CI_POLICY_V2.md). Cross-app mappings require owner and contract reconciliation.

## Current critical path
Cycle 17 is in progress, not complete. At corrective engineering HEAD `db27b0e79c381282cd5872be62b541654b03e468`, PG17 run 49167523611/job 151250415919 and PG18 run 49167523582/job 151250416340 both 272/273, zero skipped. The new failure is SQLSTATE 42P01, missing public.ci_sale_race_fixture in the positive approval regression. Earlier alias error was corrected but complete regression remains red. DB 49167523585 and API 49167523661 succeeded; 8 engineering successes, 2 failures, 2 cancelled. Latest baseline adds Investor dependency documentation; its runs 49167810737/49167810704 were running at inspection. Fix actual regression failure and verify positive/negative approval cases before posting work; use self-contained disposable historical fixture, not an order-dependent shared fixture, without relaxing production checks. This register makes no code fix and no fresh CI pass claim. #124 previously reserves 149/150/170; coordinate #122 and recheck active/retained/deployed identities before allocating 168/169 or subsequent migrations. Keep all gates disabled outside disposable tests.

## Historical cycle traceability
The Batch 4 register retains exact commits and run evidence. These are delivered slices or attempted work, not closed residuals.

| Cycle | Canonical residuals advanced | Slice |
|---|---|---|
| 1 | BE-21-R2, BE-30-R1 | Draft allocation and posted-journal diagnostics |
| 2 | BE-21-R1/R2, BE-30-R1 | Immutable source fingerprint and amendment-aware snapshot |
| 3 | BE-21-R1, BE-22-R1, BE-30-R1 | Writer-lock inventory and command recovery |
| 4 | BE-21-R1/R2 | Detailed immutable preparation and nonfinancial review (now 157) |
| 5 | BE-22-R1, BE-30-R1 | Restricted exact outcome discovery (158) |
| 6 | BE-20-R2/R5, BE-21-R1, BE-22-R1/R2 | Confirmed v1.1 calculation and reference plans |
| 7 | BE-21-R1, BE-22-R2, BE-30-R1 | Liability evidence (159) |
| 8 | BE-21-R1, BE-22-R1/R2 | Exact candidate calculation and review (160) |
| 9 | BE-22-R2, BE-30-R1 | Retention floor and exact supplier discharge (161) |
| 10 | BE-20-R5, BE-22-R2 | Original-source correction evidence (162) |
| 11 | BE-22-R2, BE-30-R1 | Gated operational recoverable recognition (163) |
| 12 | BE-20-R5, BE-22-R2 | Exact late-recovery candidate (164) |
| 13 | BE-26-R2, BE-30-R1 | Reconcile merged #133, preserve accepted main and renumber draft SQL blobs 157–164 |
| 14 | BE-20-R5, BE-22-R1/R2 | Gated late-recovery approval and isolated distribution (165) |
| 15 | BE-20-R5, BE-25-R2, BE-30-R1 | Dedicated gated receipt and shared bank claim (166) |
| 16 | BE-21-R1, BE-22-R1/R2 | Typed general financial approval and exact plan (167); full test still red |
| 17 (in progress) | BE-21-R1, BE-22-R1 | Alias correction; verify prerequisite, then atomic settlement |

## Forward execution schedule
Maintain existing 17–28 labels; expand 25 into accountable implementation subcycles 25A–25G. Numbers describe planned sequencing, not a time estimate or guaranteed number of commits. Dependencies must be satisfied before the dependent work; independent policy/evidence collection can proceed in parallel, but no merge/activation is implied. An actual failing prerequisite is corrected before adding dependent financial execution.

| Cycle | Accountable deliverable | Exit / dependency |
|---|---|---|
| 17 | Atomic ordinary settlement execution | First pass 167 full regression; preserve historical 007 safeguards with additive disabled execution, persist exact allocations/distributions/journal/receipt/audit/outbox atomically. Provisional 168 subject to inventory. Positive disposable posting, zero no-journal, stale/replay/rollback tests. No claim of full lifecycle or writer acceptance until 18/26. |
| 18 | Complete financial writer locking | Reconcile existing mixed lock graph before introducing common protocol; races for funding, receipt, expenses, proceeds, amendments, cancellation, approvals, ledger and settlement; prevent stale snapshot, double execution and deadlock; no blanket inverse locks. Required before release of 17. |
| 19 | Corrections, recoverable discharge, compliance accounting | Exact original immutable journal, independent correction, positive additional credit and supported actual recovery/discharge; restrictions remain enforced. No unsupported offsets/fees or cumulative sequencing. |
| 20 | Late recovery and evidence handling | Safe post-settlement scoped evidence, original-source and Treasury classification, actual receipt/distribution, replay and approved cumulative/pre-settlement/shortfall treatment. Depends on 17–19 as applicable and policy authority. |
| 21 | Expense retention and exceptional/shareholder/Reserve cases | Preserve original cost/floor and exact supplier discharge; independently reviewed unused retention, excess/loss cases, shareholder floor/odd cent and owner-approved Reserve transfer. Block unresolved fee/allocation, reclassification and transition cases; no commercial inference. |
| 22 | Lifecycle, command recovery and reconciliation | Comprehensive source/journal/subledger, exact durable outcome and reporting; separate investor completion/listing closure and stage semantics; resolve supported discrepancies without mutating history. |
| 23 | Restricted runtime and permissions audit | Real restricted database/HTTP, actor binding, maker-checker, session/revocation/MFA where applicable, no direct ledger mutation, source evidence access, cross-party isolation; retain disabled gates. |
| 24 | Admin, Investor, Deal Broker contract integration | Read/write ownership, exact generation, authorized participant breakdown, actor-scoped recovery, app dependency register and all three app trackers; coordinate other PRs read-only unless separately authorized. |
| 25A | Remaining incident/resale/reclassification/insurance/salvage | BE-20-R1–R4; owner-approved rules and independent exact financial implementation; blocked cases stay open. |
| 25B | Notifications and workers | BE-23-R1/R2; domain event coverage, outbox/rollback/concurrency, provider/consent/supervision prerequisites. |
| 25C | Reporting and export | BE-24-R1/R2; full amendment-aware restricted reporting, approved retention/schedule and workload acceptance. |
| 25D | External payment integration | BE-25-R1/R2; preserve #133 manual banking; provider and policy decisions, signed event and journal/replay acceptance. |
| 25E | Restore, supply chain and observability | BE-26-R1, BE-27-R1, BE-28-R1/R2; disposable restore, actual artifact security/provenance and queue/worker operational acceptance. |
| 25F | Legal, staff comments and consent | BE-CS-R1/R2/R3; publication/mandatory consent policy authority, scoped lifecycle, audit/outbox, revocation and concurrency. |
| 25G | Comprehensive residual and parent audit | Verify all 25 rows and 19 confirmed policy items against latest source/tests; reconcile all 32 BE parents and remaining common-service/app dependencies; create no duplicate IDs; record blockers and responsible owner roles; return to unfinished workstream, never mark blocked work done. |
| 26 | Integrated financial and security verification | Fresh PG17/18, upgrades/restore, exact API and all relevant engineering workflows; positive and negative cases, rollback, races, performance and security. Resolve real failures only. |
| 27 | Consolidated application acceptance | Exact synchronized release-candidate browser journeys across all three apps, Android/iOS and policy gates per CI V2; skipped/deferred is not passed. Requires separate readiness/merge authorization where applicable; remain draft until authorized. |
| 28 | Staging UAT and release readiness | BE-26-R2/BE-30-R2 and release parents: operator-verified applied inventory, bank/provider reconciliation, approved staging UAT, signed policy and Sharia documentation, readiness decision. Separate authorization for live migration, deployment, worker/provider/financial activation. |

## All 25 residuals — primary owner cycle and acceptance
| Canonical ID | Primary cycle | Supporting cycles | Baseline state | Minimum requirement-specific acceptance |
|---|---|---|---|---|
| BE-20-R1 | 25A | 18, 22, 24, 26 | Blocked: resale policy | Approved replacement buyer and prior invoice/receipt/refund treatment; independent execution, compliance, market proof, immutable audit and exact reconciliation. |
| BE-20-R2 | 25A | 16–18, 21, 24, 26 | Blocked: reclassification policy | Approved effective-time and consent rules, pinned terms and Treasury economics; versioned independent decision; historical rule and allocation preservation. |
| BE-20-R3 | 25A | 18, 20, 22, 26 | Blocked: insurance policy | Approved claim/payer/bank proof, partial/excess/combined allocation and closure; verified receipt and exact independent journal. |
| BE-20-R4 | 25A | 18, 20, 22, 26 | Blocked: salvage policy | Approved proceeds and payer/bank evidence, combined recovery and original receipt reconciliation; independently authorized exact posting. |
| BE-20-R5 | 20 | 10–12, 14–15, 17–19, 22, 26 | Partial: gated narrow receipt/distribution | Actual original-contributor pre/post-settlement recovery, independently verified source and Treasury classification, no unauthorized fee/manager share/offset; supported corrections, replay and cumulative cases only under approved rules. |
| BE-21-R1 | 16 (reopen verification in 17) | 1–4, 6–8, 18, 24, 26 | Partial: typed approval; regression failing | Immutable exact latest source/rule/plan, independent financial approval, stale and self-approval denial, historical denial, return/replay and actual positive PG17/18 fixture. |
| BE-21-R2 | 24 | 1–4, 8, 16, 18, 22, 25C, 26 | Partial: amendment-aware evidence | Exact effective amendment/source reconciliation, completeness and immutable version, own/anonymized participant projection with cross-party denial and pagination. |
| BE-22-R1 | 17 | 16, 18, 22, 24, 25B, 26 | Pending: atomic execution | Approved proposal, allocations/distributions, exact balanced journal, immutable receipt, separate investor and listing completion, stage 6, audit/outbox; replay, failure rollback and concurrent winner. |
| BE-22-R2 | 19 | 6, 9–11, 16–18, 20–21, 23, 26 | Partial: correction/recognition and zero plan | Compliance-held/wallet accounting under confirmed policy, zero completion without journal, version-bound corrections and supported recoverable discharge; no automatic wallet debit or unapproved offset. |
| BE-23-R1 | 25B | 17, 22–24, 26 | Partial: prior Batch 3 foundation | Domain event coverage incl settlement/adjustment and staff comments; scoped recipients, transactional outbox, rollback, deduplication and concurrent delivery acceptance. |
| BE-23-R2 | 25B | 23, 25D–25E, 26, 28 | Partial; provider/consent/operator dependencies | Approved provider and consent rules, restricted worker lifecycle, lease/retry/shutdown, supervision and authorized disposable or staging delivery acceptance. |
| BE-24-R1 | 25C | 18, 22–24, 26 | Partial: reporting/export foundation | Amendment-aware exact aggregates, scoped reporting and real restricted login/HTTP export lifecycle; pagination, isolation, cancellation/retry and processor acceptance. |
| BE-24-R2 | 25C | 25E, 26, 28 | Partial; retention/schedule/workload decisions | Approved retention/scheduling, measured workload budgets, authorization and retention expiry; repeatable populated-data performance and operational acceptance. |
| BE-30-R1 | 22 | 1–5, 17–21, 24, 25C, 26 | Partial: diagnostics only | Comprehensive exact source-to-allocation-to-journal, external claims where applicable, protected balances, recoverables and lifecycle reconciliation; discrepancy detection, immutable reports and real posted fixtures. |
| BE-30-R2 | 28 | 22, 25D–25E, 26–27 | Partial; external/operator dependency | Provider/bank finality and independent reconciliation, release checklist with exact HEAD, deployed inventory, restricted runtime, UAT and signed authorization; no self-certification. |
| BE-25-R1 | 25D | 23, 25B, 26, 28 | Blocked: real provider selection/configuration | Approved provider, verified signed provider-bound webhook, durable identity, duplicate/replay and recovery, external reconciliation in approved sandbox; no live activation. |
| BE-25-R2 | 25D | 18–20, 22–23, 26, 28 | Partial; provider/fee/reversal policy | Preserve manual bank #133; approved external wallet credit/payout, fees, reversals/chargebacks and recovery, exact journal and authorization, duplicate/overdraft denial. |
| BE-26-R1 | 25E | 23, 26, 28 | Partial; operator procedures | Cross-cluster backup/restore of actual disposable data, roles/ACL and restricted-login/domain checks, documented recovery procedure with operator acceptance. |
| BE-26-R2 | 28 | 13, 25E, 26 | Blocked: operator deployed history | Compare operator-supplied deployed migration names, checksums and applied sequence to accepted repository history; reconcile collisions and approve rollout separately; no live migration. |
| BE-27-R1 | 25E | 23, 26, 28 | Partial: prior dependency evidence | Actual installed artifact/OS inventory, advisory coverage and exceptions, reproducibility, verified pins and provenance; independent artifact evidence and supply-chain acceptance. |
| BE-28-R1 | 25E | 25B, 26, 28 | Partial: queue metrics foundation | Bounded backlog/age/dead-letter metrics, real worker scenarios, retry and failure transitions, no high-cardinality sensitive labels; acceptance thresholds documented. |
| BE-28-R2 | 25E | 25B, 23, 26, 28 | Partial; operational authorization | Approved exporter and alert delivery, restricted worker supervision, service health and failure recovery evidence; staging operator acceptance without production activation. |
| BE-CS-R1 | 25F | 23–24, 26, 28 | Blocked: publication/content authority | Approved legal publication authority/content, versioned scoped HTTP lifecycle, audit, independent authorization, restricted runtime and concurrent/stale denial. |
| BE-CS-R2 | 25F | 22–24, 25B, 26 | Partial: comments/audit foundation | Scoped staff comments, audit and notification integration, role/reassignment isolation, exact replay, pagination and concurrency/rollback acceptance. |
| BE-CS-R3 | 25F | 23–24, 25B, 25D, 26, 28 | Blocked: mandatory/financial consent policy | Approved consent applicability, versioning/revocation and financial enforcement; no inferred mandatory consent; scoped read/write and stale/revoked denial. |

Coverage check: 25/25 unique IDs from the root unchecked canonical residual rows, each exactly one primary cycle; 0 residuals closed. Primary cycle accountability means that cycle must deliver or explicitly retain the blocker; it does not allow a broad audit to substitute for implementation.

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

## Parent-task boundary (32/32 BE parents)
The 25 residuals cover selected portions of 15 parent families plus common services; they are not the whole root tracker. The following additional parent dependencies are routed for reconciliation, not asserted as new #131 ownership or closure.

| Parent task | Cycle(s) / coordination |
|---|---|
| BE-01 staging security/auth | 23, 28; staging and Admin ownership |
| BE-02 IAM | 23, 24; staff permission and provisioning dependencies |
| BE-03 approval engine | 16–18, 23, 24; shared approval integration |
| BE-04 Investor KYC | 23, 24, 27–28; Investor/Admin coordinated scope |
| BE-05 Broker registration | 23, 24, 27–28; Broker/Admin scope |
| BE-06 master/config | 21, 23, 24; pinned rule/settings, existing ownership |
| BE-07 listing lifecycle | 17, 18, 22, 24; existing listing guards |
| BE-08 Investor read | 22, 24, 25C, 27; Investor dependency register |
| BE-09 wallet/investment | 18, 19, 23, 25D, 26; existing safeguards |
| BE-10 staging integration | 26–28; staging authorization/UAT |
| BE-11 Treasury | 18, 20–22, 24; Admin Group 07 |
| BE-12 shareholder/waiver | 21, 25A; pinned historical scope |
| BE-13 cancellation/refunds | 18–19, 22, 26; replay and races |
| BE-14 withdrawals | 18, 23, 25D, 26; preserve manual payout |
| BE-15 shipment execution | 18, 22, 24, 26; operations PR coordination |
| BE-16 expense management | 18, 21, 22, 24; actual liability/payment |
| BE-17 sales/receipts | 18, 20, 22, 24; bank claims and original receipts |
| BE-18 escrow/proceeds | 17–22, 26; retention and exact journal |
| BE-19 amendments/overrun | 18, 21–22, 24; reconcile numbering/ownership in root |
| BE-20 incident/writeoff | 20, 25A; R1–R5 |
| BE-21 settlement approval | 16–18, 24; R1/R2 |
| BE-22 distribution/posting | 17–22; R1/R2 |
| BE-23 notifications/workers | 25B; R1/R2 |
| BE-24 reporting | 25C; R1/R2 |
| BE-25 payments | 25D; R1/R2 |
| BE-26 restore/migration | 25E, 28; R1/R2 |
| BE-27 supply chain | 25E; R1 |
| BE-28 monitoring | 25E; R1/R2 |
| BE-29 performance/security | 18, 23, 26; full integrated acceptance |
| BE-30 reconciliation/release | 22, 28; R1/R2 |
| BE-31 production infrastructure | 28; separately authorized deployment, no execution in this PR |
| BE-32 UAT/release | 27–28; actual authorized staging acceptance |
| BE-CS common services | 25F, 23–24, 25B; R1–R3 |

Cycle 25G must distinguish parent-level remaining requirements outside the 25 from actual residual closure; follow canonical tracker and owning PRs, do not silently expand financial scope or claim global backend completion.

## Evidence and change-control checklist (every cycle)
1. Record exact starting and resulting HEAD, main baseline, affected canonical IDs and policy items; re-read source, relevant PRs, migration reservations and existing acceptance evidence. Preserve branches and accepted migration blob identities.
2. For each ID record concrete implemented behavior, changed files, tests and blocker; distinguish authored, verified, policy-blocked, operator-blocked, deferred and accepted. No checkbox closure without all requirement-specific acceptance and authority. A cycle may be engineering-complete while residual remains open.
3. Verify exact-HEAD workflow/job IDs and positive/negative test counts; required PG17/18, database upgrade/restore, exact API, restricted runtime, concurrency/rollback, all applicable CI. Record skipped/cancelled/deferred separately. Correct actual failures without weakening regression or protections; consolidate CI, no skip CI or unnecessary reruns.
4. For financial commands verify immutable source/approval, exact cents, current actor/capability, maker-checker, deterministic locks, idempotent replay/conflict, audit/outbox and atomic rollback. Test on disposable environment with gates restored; no live activation.
5. For external/operator dependencies record decision needed and responsible role (owner, compliance, Treasury, security/operations or app owner), evidence requested and current blocker. Do not invent policy, sign-off or a live result. Record technical assumptions explicitly.
6. Update root TASKS.md and both registers with exact evidence and links. Maintain this matrix if scope/order changes, retain canonical IDs and prior evidence. Keep draft PR #131; no unauthorized merge, deployment, live migration, provider/worker or financial activation. Consolidated browser and staging UAT remain mandatory.

## Cycle 17 — approval regression fixture isolation (2026-12-14)
Mapped BE-21-R1 prerequisite for BE-22-R1, supporting BE-30-R1. Exact HEAD 0c9a3fc77f7110486788a953530e992b6b9d4df5: PG17 49168133310/job 151252353162 and PG18 49168133092/job 151252352421 both 272/273, zero skipped; sole failure SQLSTATE 42P01 at test line 87, historical fixture relation ci_sale_race_fixture missing. Both runs reached that line after successful ordinary independent approval, same-actor denial, hash denial, replay/conflict, persisted immutable decision and zero-journal-plan assertions. Entire regression not green. DB 49168133094 16/16, API 49168133002 and six other engineering workflows passed; native gate 151252577361 deliberately deferred; Investor validation running at inspection. Correct test dependency by creating its own independently funded, fully collected historical-rule listing using existing fixture template under a separate table name and exact same collection workflow; assert distinct listing, actual original historical rule and equal distribution arithmetic before existing historical rejection/return assertions. Clean both fixture tables; no production SQL, gate, role, migration or existing assertion weakened. Fresh exact-HEAD CI required before implementing 168 atomic posting. All 25 residuals and 19 policy items open/tracked; no live activation, merge, deployment, manual rerun or bypass.

## Cycle 17 — atomic ordinary settlement execution (2026-12-14)
Mapped BE-21-R1, BE-22-R1 and BE-30-R1. Exact prior db4e5ea88b84173ab0ee1556ef32330ac0beddfa PG17 49168521389/151253606713 and PG18 49168521395/151253606684 both 273/273, zero skips/fails, complete positive independent approval and historical rule rejection/return regression passed. DB 49168521398 16/16, API 49168521456 and remaining ten engineering workflows successful; Web gate 151254451621 explicitly deferred with validation success, native pending at inspection. #124 reserves 149/150/170, 168 free among open PRs; #122 unchanged, full retained/live inventory pending. Provisional 168 adds separate false execution gate requiring existing approval/internal funding gates, exact immutable decision/candidate source revalidation in READ COMMITTED, conservative NOWAIT table write exclusion plus ordered account locks/key, persisted settlement/version/allocation/distribution, exact ledger_post or zero no-journal receipt, immutable posted identity, guarded ordinary listing completion and stage 6, atomic audit/outbox, exact replay and deferred commit integrity. Historical 007 file unchanged; new guard permits only exact typed receipt-backed draft-to-posted transition, zero posted timestamp with no journal only with exact zero receipt, other historical checks retained. Generic reversal of new settlement journal denied until correction adapter. No runtime grants. Real ordinary posting, rollback, replay, exact journal, stage 6, immutable history and gate/ACL regressions authored in existing disposable fixture; fresh CI pending. Zero actual end-to-end fixture, concurrency across all writers, scalable common lock protocol, correction/late recovery, specialized cases, client projections and outbox consumer acceptance remain open. Conservative globally serializing locks are a gated interim design, not scalable production acceptance. No new policy, no live actions/merge/activation; 25 residuals and 19 policies remain tracked. Cycle 17 pending fresh CI; Cycle 18 full locking remains necessary.

## Cycle 17 — atomic execution verification correction (2026-12-14)
Mapped BE-21-R1, BE-22-R1/R2, BE-30-R1. Exact prior 7e074698517d4e2ad9b05ee7bdb2db0bbedc5dc3: PG18 49169470879/151256673294 273/273 zero skips/fails, positive ordinary atomic execution, actual exact journal/allocations, rollback/replay, stage 6, audit/outbox and restricted denial passed in combined approval/execution regression. PG17 49169470881/151256673235 and DB 49169470950/151256673741 failed before backend tests, at restricted concurrent shareholder waiver COMMIT: check_v11_settlement_journal invoker deferred trigger denied SELECT on settlement_v11_execution_receipts (42501). DB other 15 jobs pass, API 49169470868 and six other engineering workflows pass; Investor Web/native unfinished at inspection. Correct unmerged 168 trigger using established 161 fixed-search-path SECURITY DEFINER pattern, no runtime grant, null reversal guard; journal binding and reversal rejection unchanged. Existing restricted waiver race remains mandatory. Add separate zero-distribution fully collected v1.1 fixture using real paid expense 230001 cents, original capital 100001 and verified cross-shipment receipts 130000, independently approved proceeds and goods overruns with no new capital; exact zero allocation payouts, no monetary journal, stage 6 and immutable execution/outbox, replay and runtime ACL assertions. Fixture authored, not yet executed; all gates confined to disposable CI and restored. No policy change or residual closure. Cycle 18 scalable lock protocol remains pending Cycle 17 fresh acceptance; preserve 007, main/other branches, 19 policies, 25 residual IDs. No deployment, merge, live migration or activation.

## Cycle 17 — migration syntax correction (2026-12-14)
Mapped BE-21-R1, BE-22-R1/R2 and BE-30-R1. Exact HEAD c9756c2e2fa033408960b992187ae441d4b05e36: PG17 49169860838/151257898694 and PG18 49169860878/151257898805 failed applying 168, syntax error near dollar at line 327; DB 49169860919 8/16 passed, affected apply/upgrade paths failed and restore jobs failed; API 49169860833/151257899088 and six other engineering workflows passed. Native gate 151258366658 intentionally deferred; Investor validation unfinished at inspection. Root cause: previous scripted replacement emitted one dollar instead of the opening double-dollar delimiter on line 323 of check_v11_settlement_journal. Correct the single character only, verify complete SQL bytes equal the original 7e074698 migration plus exactly the intended fixed-search-path SECURITY DEFINER and non-null reversal condition patch, verify balanced dollar tags; no change to predicates, runtime grants, gates or zero regression. No local PostgreSQL execution claim. Fresh CI required for restricted shareholder waiver, ordinary posting and positive zero completion, no regression weakening. Cycle 17 remains open; 18 scalable writer synchronization not started, all 19 policies and 25 residual identities preserved. No live migration, merge, deployment, activation, bypass or manual rerun.

## Cycle 18 — scoped financial writer synchronization, first slice (2026-12-14)
Cycle 17 engineering acceptance verified on exact b557f076434125607d30ec313e19275660f87f64: backend 49170234299/151259073877 and PG18 49170234205/151259074087 each 273/273, zero skipped/failures; restricted concurrent shareholder waiver passed both, full combined ordinary/zero approval and atomic execution regression passed. DB 49170234411 16/16, API 49170234241/151259073823 plus six engineering workflows pass. Investor validation 151259370955 passed, web gate 151260181045 explicitly deferred. Native Android 151259244040 failed twice downloading Kotlin artifacts due to Maven Central HTTP 429, not app compilation; iOS skipped, no speculative dependency changes/retry. #122 36c444a6 unchanged, #124 reserves 149/150/170, 169 unreserved among open PRs; retained/deployed inventory still pending. Mapped BE-22-R1, BE-21-R1, BE-30-R1, BE-13/15–19/29 supporting. 169 introduces transaction-scoped shared writer and exclusive settlement advisory barriers over listing-resolved source DML, exact old/new identities, escrow entries, shared bank claims, fail-fast 55P03 to avoid inverse blocking, truncate boundary and compatible SHARE locks for genuinely shared mutable metadata. Trigger-only fixed-path definer, no runtime grants. Existing domain/key/sorted account locks remain. Separately disabled scoped mode selects the new path; existing verified global fallback is still the default. No financial gate enabled. Authored actual two-session listing write/lock and escrow-journal contention, unrelated listing progress, exact ordinary and zero execution via scoped mode, absence of global exclusive domain table locks and ACL tests; prior rollback continues exercising fallback. Fresh CI pending. Global document/rule/authority/approval/account-identity mutations still protected by shared metadata locks; existing ledger account contention remains. Full command/race inventory (including approval request ordering, funding, cancellation, receipt, expense, proceeds, amendment, recovery, wallet and manual banking), stale/retry and throughput acceptance remain before fallback removal. 25 residuals remain open; 19 policies preserved, no merge, deployment, live migration or activation.

## Cycle 18 — opaque bank claim compatibility correction (2026-12-14)
Mapped BE-22-R1, BE-21-R1, BE-30-R1, BE-25-R2 and supporting BE-13/15–19/29. Exact HEAD 2cd446fe437895cf178bff07e5721b905465ae62: backend 49171050661/151261700110 and PG18 49171050602/151261699819 both failed before Node regressions, in existing 157_manual_bank_acceptance_smoke.sql at line 174, SQLSTATE P0002 from v11_resolve_writer_listing line 29, INSERT synthetic shipment_receipt claim with uuidv7() source and non-escrow journal. Database 49171050663/151261700851 same failure; 15/16 jobs pass. API 49171050605/151261699616 plus six other engineering workflows pass. Investor validation 151261751790 success, Web 151262469007 deferred, native iOS running at inspection. #122 36c444a6 unchanged; #124 retains 149/150/170; no new migration reservation. Historical polymorphic external_incoming_payment_claims intentionally lacks source FK; original manual-bank duplicate claim fixture must remain unchanged. Correct unmerged 169 so an unresolved shipment claim takes the existing exclusive global maintenance advisory barrier, conflicting with every scoped settlement (shared maintenance barrier); actual shipment/recovery claims remain listing-scoped and existing uniqueness, immutability and receipt proof checks unchanged. No new direct grants or financial policy. Authored two-session opaque claim contention in both directions and rollback, and catalog assertions for all 47 row guards plus 47 truncate guards; existing manual-bank smoke unchanged. Fresh CI required, not locally executed. Scoped mode remains false, verified global fallback retained; full cross-command acceptance still pending. All 19 confirmed policies and 25 residual IDs preserved; no merge, deployment, live migration, activation, CI bypass or unnecessary reruns.

## Cycle 18 — real command contention acceptance (2026-12-14)
Verified baseline f3d3cf5744d3ea682200bf9f790887b5e4799f5d: backend 49171615003/151263499656 and PG18 49171614951/151263499750 each 273/273, zero skipped/fails, combined ordinary/zero settlement and 47+47 catalog guards, opaque bank claim and unrelated-listing/escrow contention passed; DB 49171614993 16/16, API 49171615055/151263499755 and six other engineering workflows passed. Native gate 151263829694 intentionally deferred, Investor validation workflow 49171615062 completed failure (policy gate to be distinguished from validation). Add independent disposable test settlement-v11-writer-commands.test.mjs for actual receipt confirmation, expense proposal, amendment proposal, investor funding, cancellation proposal and listing review approval commands, bidirectional barrier contention, exact successful retry after release, no partial ledger/domain/audit/outbox writes on rejection or rollback, and concurrent scoped locks on different listings. Forward contention isolates the actual exclusive listing advisory key because configuration gates are changed only in the writer's disposable transaction; reverse uses full scoped lock helper. No production migration changes, existing global fallback retained and scoped mode disabled. Remaining: fresh test verification, complete execution/decision races (expense payment, amendment decision, cancellation execution, Treasury funding, recovery/overrun/proceeds and stale-source/throughput), assess all shared metadata and post-settlement writer paths before fallback removal. BE-21-R1, BE-22-R1/R2, BE-30-R1 and supporting BE-13/15–19/29 remain open. No new policy, migration reservation, merge, activation, deployment or live migration. All 19 policies and 25 residual identities retained.

## Cycle 18 — decision/execution and stale-source contention (2026-12-14)
Exact HEAD 4dc492e05805fbe4f1c89076d164c3a87338b9ef verified PG17 49172604165/151266667422 and PG18 49172604174/151266667411 each 274/274, zero skipped/fails; six real command races (funding, receipt confirmation, expense/amendment/cancellation proposals, independent listing approval) passed in both directions, no partial writes, retry and rollback. DB 49172604194 16/16, API 49172604158 and all ten engineering workflows pass; Investor Web/native unfinished at inspection. Extend disposable regressions for actual expense payment, amendment decision, cancellation execution, Treasury overrun and overdue execution, proceeds approval, and shared metadata contention; existing historical overdue clock simulation confined to existing synthetic fixture, no production guard change. Add scoped stale approved source regression: actual listing version change, exact prior candidate/plan rejection, rollback and no posting. Retain original 47 source barriers, immutable claim and journal guards, global fallback default, disabled scoped/financial gates. No migration changes. Test authoring only at new HEAD, fresh CI required. Remaining: exact fresh results, recovery/correction paths, all source dependency and lock-order audit, simultaneous full executions and measured workload/scalability; no fallback removal until equivalent protection. All four registers updated; BE-21-R1, BE-22-R1/R2, BE-30-R1 and supporting BE-13/15–19/29 open, all 25 residual identities and 19 confirmed policies preserved. No merge, deployment, live migration, activation or CI bypass.


## Cycle 18 — Treasury fixture isolation correction (2026-12-14)
Exact HEAD 5ec02626af9014f40ca0964293172072ad138a82: PG17 49173032258/151268028637 and PG18 49173032333/151268029169 each 273/274, sole failure writer-command regression at line 119, SQLSTATE 23505 on financial_rule_versions_code_revision_key (synthetic_funding_test,1). Historical Treasury race fixture already inserts that fixed code; namespace only the new test's in-memory fixture copy using uuidv7, retaining original fixture and every command/assertion. DB 49173032089 and API 49173032077 plus six other engineering workflows passed; Investor validation job 151268180836 passed, exact Web gate 151268870086 explicitly deferred, native 49173032220 running at inspection. Fresh CI required; no local execution or claim of complete writer, recovery/correction, stale-source or scalability acceptance. Global fallback retained, scoped and financial gates disabled; all 25 residual identities and 19 policies retained. No merge, deployment, live migration, activation or CI bypass.
