# Cycle 18 — positive late-recovery approval and execution concurrency

Draft PR #131; existing first recovery only. FBR-001 v1.1 items 9–10: original capital weight, no new fee/manager share/offset; qualifying Treasury profit classification requires evidence and attestation. No cumulative or listing closure policy.

| ID | Acceptance | Status |
|---|---|---|
| LRA-01 | Genuine original, verified receipt, source and candidate digest | Authored |
| LRA-02 | Independent approval, gates and ACL | Authored |
| LRA-03 | Approval contention, rollback, replay/conflict | Authored |
| LRA-04 | Execution contention, shared destination lock, exact journal, balances | Authored |
| LRA-05 | Durable execution, replay, immutability and gate restoration | Authored |
| LRA-06 | Source/gate revalidation and common lock ordering audit, additional gaps | Pending review |
| LRA-07 | PG17/18, upgrades, applicable CI, four registers and parent acceptance | Pending |


## Cycle 18 — positive late-recovery approval/execution candidate (2026-12-14)
Baseline `0375c837c4f7c18b66b13058368fcb93d29466a2` retains LRC 30/30 accepted, five parent requirements open. Review unmerged 178–180/183 and FBR items 9–10. Author actual durable first-recovery capture, approval and execution integration using accepted genuine specialized original. Candidate/source/digest, zero fee/manager share/offset, independent checker, disabled gate/ACL, conflicting digest/reason, independent session approval and execution contention, destination account lock, rollback, exact journal and balance deltas, durable replay and immutable records. Adjust standalone negative test to preserve preexisting immutable rows rather than assume global emptiness. Scoped checklist in docs/production/settlement/LATE-RECOVERY-APPROVAL-EXECUTION-CONCURRENCY.md. Fresh integration required; positive parent NOT closed. Current candidate is nonshareholder first recovery only; classification and Reserve domain coverage remain separate. No new policy or gate defaults changed. Preserve 30 LRC tasks, 19 policies, 25 residual IDs, 56 barriers/112 triggers, global fallback, draft and native pause. No merge, deployment, live migration, activation or bypass.

## Cycle 18 — LRA-06 common lock hardening candidate (2026-12-14)
Baseline `bf7f512d67af0e6dd2c8a32ce85c69133fa8a845`: PG17 151355200450 274/274; PG18 151355092522 273/274, 55P03 user_roles at existing zero settlement line 438 before positive LRA; database 49200000126 16/16, application validation passed, final policy gates deferred. Both CI workflows provision separate local databases and npm test uses concurrency=1. Exact competing metadata writer remains unidentified; do not weaken NOWAIT or claim root cause fixed. Extend unmerged 179/180 to reuse existing 183 common maintenance/listing/metadata barrier before listing row and recovery journal key, NOWAIT sorted account locks, post-exclusion actor/gate checks and immutable execution replay journal identity check. Add independent-session actual capture writer, approval metadata and execution journal key contention regressions. No migration identity or gate default change. Fresh PG17/18 and database evidence required; LRA-06 candidate authored, LRA-07 pending; LRA 0/7 formally accepted, LRC 30/30 and five Cycle 18 parents preserved. All 19 policies, 25 residual IDs, 56 barriers/112 triggers and global fallback retained. Draft/native pause, no merge, deployment, live migration, activation or CI bypass.
