# Cycle 18 — late-recovery receipt concurrency

Scope: draft PR #131 only. Baseline 0f6e5df454ae2f180beb7d2e8c4316cac886d43c. Actual first recovery only; no cumulative recovery, zero-original, unsupported exceptional case, currency conversion, distribution, receivable recognition or final listing closure. All monetary inputs are integer cents in the existing USD-only ledger contract. No new currency policy.

## Group 01 — original settlement and source integrity

| ID | Requirement | Status |
|---|---|---|
| LRC-01 | Exact posted execution, original journal/version and immutable financial decision | Implemented/hardened, fresh CI pending |
| LRC-02 | Exact approved reviewed shortfall, invoice/shipment/listing/version and original receipt digest | Implemented/hardened, fresh CI pending |
| LRC-03 | Amount/time/clean scoped evidence and approved receiving account, existing currency contract | Implemented; expanded negative tests pending CI |
| LRC-04 | Reject unrelated/stale/reversed/unsupported source and reused evidence | Implemented/hardened; expanded tests pending CI |
| LRC-05 | First recovery escrow isolation and retention floor | Existing implementation; dirty-escrow regression authored, CI pending |

Prior exact HEAD PostgreSQL 17 and 18 both 274/274; DB 16/16. Actual durable specialized original and first recovery receipt with same-key contention and replay verified. Group 01 must pass fresh integration checks before marking complete. Reader and submission/confirmation now bind to exact typed execution and shortfall evidence rather than accepting any independently approved shortfall in the same listing. Historical legacy receipt projection unchanged; unsupported historical specialized postings not silently accepted.

## Remaining groups and tasks

- Group 02 / LRC-06–10: lock graph audit, scoped writer exclusion, receiving account and cross-module identity, sorted ledger locking, bounded retry/deadlock.
- Group 03 / LRC-11–15: same-ID, conflicting replay, different-ID same bank payment, evidence reuse and independent listings.
- Group 04 / LRC-16–20: maker-checker, same receipt confirmation, competing different requests, cross-module claims and subsequent receipt denial.
- Group 05 / LRC-21–25: atomicity, failure injection, ACL/immutability/orphan journal, evidence/gate/permission/account races, conservation/visibility/replay.
- Group 06 / LRC-26–30: disposable integration, scoped/fallback equivalence, bounded workload, PG17/18 and upgrades, four registers and closure.

Preserve global fallback until full Cycle 18 acceptance. No Android/iOS builds for draft PR #131. No merge, live migrations, activation, deployment or release approval.
