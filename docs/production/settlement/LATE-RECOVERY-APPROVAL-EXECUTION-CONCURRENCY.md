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
