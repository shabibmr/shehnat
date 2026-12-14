# Cycle 18 — late-recovery receipt concurrency

Scope: draft PR #131 only. Baseline 0f6e5df454ae2f180beb7d2e8c4316cac886d43c. Actual first recovery only; no cumulative recovery, zero-original, unsupported exceptional case, currency conversion, distribution, receivable recognition or final listing closure. All monetary inputs are integer cents in the existing USD-only ledger contract. No new currency policy.

## Group 01 — original settlement and source integrity

| ID | Requirement | Status |
|---|---|---|
| LRC-01 | Exact posted execution, original journal/version and immutable financial decision | Verified — Group 01 accepted |
| LRC-02 | Exact approved reviewed shortfall, invoice/shipment/listing/version and original receipt digest | Verified — Group 01 accepted |
| LRC-03 | Amount/time/clean scoped evidence and approved receiving account, existing currency contract | Verified — Group 01 accepted |
| LRC-04 | Reject unrelated/stale/reversed/unsupported source and reused evidence | Verified — Group 01 accepted |
| LRC-05 | First recovery escrow isolation and retention floor | Verified — Group 01 accepted |

Prior exact HEAD PostgreSQL 17 and 18 both 274/274; DB 16/16. Actual durable specialized original and first recovery receipt with same-key contention and replay verified. Fresh exact-HEAD integration checks passed; Group 01 is complete for its defined engineering scope. See acceptance evidence below. Reader and submission/confirmation now bind to exact typed execution and shortfall evidence rather than accepting any independently approved shortfall in the same listing. Historical legacy receipt projection unchanged; unsupported historical specialized postings not silently accepted.

## Group 02 — locking and synchronization

| ID | Requirement | Status |
|---|---|---|
| LRC-06 | Lock graph audit and canonical order | Verified — Group 02 accepted |
| LRC-07 | Early scoped writer and maintenance exclusion | Verified — Group 02 accepted |
| LRC-08 | Receiving account and cross-module claim identity | Verified — Group 02 accepted |
| LRC-09 | Sorted original journal and incoming ledger accounts | Verified — Group 02 accepted |
| LRC-10 | Bounded contention, rollback and retry | Verified — Group 02 accepted |

Order: maintenance → listing writer → sorted metadata SHARE → listing row → receiving account → confirmation journal key → sorted ledger accounts → revalidate and write. Claim uniqueness and global settlement fallback unchanged. Actual cross-module command collisions and complete fallback equivalence remain later acceptance work.

## Remaining groups and tasks
- Group 03 / LRC-11–15: implementation and regression tests authored; fresh CI pending. See evidence below.
- Group 04 / LRC-16–20: maker-checker, same receipt confirmation, competing different requests, cross-module claims and subsequent receipt denial.
- Group 05 / LRC-21–25: atomicity, failure injection, ACL/immutability/orphan journal, evidence/gate/permission/account races, conservation/visibility/replay.
- Group 06 / LRC-26–30: disposable integration, scoped/fallback equivalence, bounded workload, PG17/18 and upgrades, four registers and closure.

Preserve global fallback until full Cycle 18 acceptance. No Android/iOS builds for draft PR #131. No merge, live migrations, activation, deployment or release approval.

## Cycle 18 — LRC Group 01 engineering acceptance (2026-12-14)
Exact implementation HEAD `8bda8e73f168d0020c0a85734f1c2451560e4014`: PG17 49191276267/151326804514 and PG18 49191276210/151326804682 each 274/274, zero failures/skips; database 49191276085 all 16 jobs pass. Actual typed general settlement approval integration (including durable specialized original, LRC-01–05 source integrity checks, exact source denial, invalid amount/time/account/evidence, original evidence reuse, dirty escrow rollback and receipt replay) passed on both versions. LRC-01–05 accepted for the existing first-recovery USD-cents scope, 5/30 completed; LRC-06–30 pending. All nine successful workflows verified; Investor validation job 151326909138 and Deal Broker validation job 151327023397 passed. Their three unsuccessful workflows are intentional draft final-policy DEFERRED gates (151326928462, 151327862647, 151328114118), not actual implementation failures; both apps' Android/iOS jobs skipped under owner instruction, not passes. No rerun or code correction warranted. This is Group 01 engineering acceptance only, not complete receipt concurrency, final integrated acceptance or release. Six Cycle 18 parent items remain. Next Group 02 LRC-06–10: lock graph, scoped writer exclusion, cross-module identity/account locks, sorted ledger locks and bounded contention/retry. Preserve 56 writer tables, global fallback, all gate defaults, 19 confirmed policies and 25 residual IDs; no merge, deployment, live migration, activation or native build authorization. Documentation-only reconciliation, no financial or executable change.

## Cycle 18 — LRC Group 02 locking and synchronization (2026-12-14)
Baseline `9394a44e7c1ee626cf7f770d778ff733052aebe5` (Group 01 accepted on 8bda8e73). LRC-06–10 hardened: early common maintenance/listing exclusive barrier and metadata SHARE locks before listing row, READ COMMITTED, post-exclusion permission/gate recheck, receiving account NOWAIT compatible with existing sale receipt FOR UPDATE/manual top-up FOR SHARE, exact confirmation journal key fail-fast, complete sorted original journal/escrow/external accounts NOWAIT, bounded lock timeout. Existing global fallback and shared claim uniqueness preserved; no new reservation policy. Unmerged 180/183 only. Genuine posted fixture expanded for shared/exclusive writer, maintenance, listing row, metadata, bank/share, journal-key and ledger row contention, repeatable-read denial, unchanged counts and existing retry/replay; runtime helper denial. Fresh PG17/18 and full database/CI required. Group 01 5/5 accepted; Group 02 5/5 authored pending CI; LRC-11–30 pending. Positive cross-module command races and full fallback equivalence remain later work. Six Cycle 18 parent items remain. Preserve 56 writer barriers, 19 policies, 25 residual IDs, disabled gates, global fallback and native pause. No merge, deployment, live migration, activation or release approval.

## Cycle 18 — LRC Group 02 migration delimiter correction (2026-12-14)
Exact `02983dc45e8276fbe74e6505d66957c84a90e936` PG17 49192986220/151332303578, PG18 49192986204/151332303438 and database 49192986297/151332304407 failed before integration at migration 183 line 450: two new recovery lock functions had malformed single-dollar body delimiters. Correct exactly four delimiters in unmerged 183; inspect 180/183 for remaining malformed standalone delimiters and even double-dollar counts. No financial, lock, test or migration identity change. Database 8/16 jobs passed, eight failed at inspection; six other workflows passed, native final gate deferred, Investor/Deal Broker validation in progress. Fresh exact-HEAD integration required; Group 02 not accepted, Group 03 not started. Group 01 remains 5/5 verified, Group 02 5/5 implementation pending CI, remaining 20 unstarted. Retain global fallback, all gate defaults, 56 writer barriers, 19 policies, 25 residual IDs, native pause and draft PR #131. No merge, release, deployment, live migration, activation or CI bypass.

## Cycle 18 — LRC Group 02 engineering acceptance (2026-12-14)
Exact implementation HEAD `74113a8c5df5d414df9492dfdf233e67fa13dddf`: PG17 49193424883/151333715491 and PG18 49193425058/151333716589 each 274/274, zero failures/skips; database 49193424891 all 16 jobs pass. The actual typed independent general settlement approval integration including LRC-06–10 lock contention, isolation rejection, rollback and retry/replay passed on both versions. Prior migration delimiter failure resolved. Group 02 accepted for the first-recovery locking scope; LRC-01–10 now 10/30 accepted, LRC-11–30 pending. Nine successful workflows; Investor validation 151333944011 and Deal Broker validation 151333910500 succeeded; three final policy gate jobs 151333791462, 151335048315, 151335067912 explicitly DEFERRED, not passes or implementation failures. Android/iOS skipped under owner instruction. Actual cross-module command collision tests and complete scoped/fallback equivalence remain later groups; no new reservation policy or release acceptance. Six Cycle 18 parent items remain. Next Group 03 LRC-11–15. Preserve 56 writer tables, global fallback, disabled gates, 19 policies and 25 residual IDs. No merge, deployment, live migration, financial activation, native build authorization or CI bypass. Documentation-only reconciliation against verified implementation HEAD.

## Cycle 18 — LRC Group 03 submission and replay (2026-12-14)
Baseline `3ac7e1742c00dab8a931136cbb3fe729c7f8a55c` Group 02 accepted. Implement LRC-11–15: request-local unique normalized account/reference identity and explicit duplicate bank/evidence denials in unmerged 180. Preserve common confirmed claim rules; no cross-module reservation, cancellation/replacement policy or money movement introduced. Extend genuine two-session fixture for pending same-ID contention, normalized replay, changed inputs, different IDs same payment/evidence, cross-listing ID conflict, independently obtainable listing scope, expected shared clearing contention and successful rollback-only retry on a second real approved posted shortfall. Verify exact no-financial-effect submission counts and one audit per successful original request. Fresh integration required; Group 03 authored, not accepted. Independent listings share external clearing by design; no claim both new submissions can commit simultaneously. Existing gate defaults, 56 barriers, global fallback, 19 policies/25 residual IDs and native pause preserved. Group 01–02 10/30 accepted, Group 03 5 authored, LRC-16–30 pending; six Cycle 18 parents remain. No merge/deployment/live migration/activation.
