# Cycle 18 — Reserve domain command concurrency

Scope: draft PR #131. FBR-001 v1.1 items 6–10, particularly item 8 independently owner-approved Reserve-to-Treasury transfer bounded by balance. No new profit classification, automatic transfer, shareholder activation, Reserve funding policy or third-actor rule. Owner authorization and execution are atomic. This is a restricted operator-only development adapter; no runtime grant or live activation.

| ID | Acceptance requirement | Status |
|---|---|---|
| RDC-01 | Exact fixed Reserve/Treasury accounts, immutable proposal/digest and actual Treasury maker | Authored |
| RDC-02 | Independent current owner approval, gate/permission denial and balance-bound execution | Authored |
| RDC-03 | Maintenance, metadata, fallback, journal and sorted account contention with bounded retry | Authored |
| RDC-04 | Same-request and different-request races, stale available balance, exact replay/conflict | Authored |
| RDC-05 | Atomic failure injection, rollback, exact-cent journal and balance conservation | Authored |
| RDC-06 | Durable owner approval/execution receipt, immutability, restricted ACL and orphan/reversal protection | Authored; fresh verification required |
| RDC-07 | Genuine qualifying Treasury profit classification and Reserve income domain contention, or separately authorized narrow parent scope | Outstanding; existing shareholder activation/source prerequisite retained |
| RDC-08 | PostgreSQL 17/18, database upgrades, applicable CI and formal register/parent acceptance | Pending |

Opening balance is an explicit disposable synthetic credit, not genuine qualifying Reserve income. The transfer itself uses the actual new domain command and persisted staff roles. Do not conflate transfer acceptance with shareholder profit classification or production authorization.

## Cycle 18 — Reserve domain transfer concurrency candidate (2026-12-14)
Baseline `4680bbd86b38517091cbdef99dbc36534176bb66` retains LRC 30/30 and LRA 7/7 accepted; four Cycle 18 parents remain. FBR item 8 provides independent owner-approved, balance-bounded Reserve-to-Treasury plan. Extend existing unmerged 183 (no new migration identity) with immutable operator-only exact request/hash and atomic independent owner approval/execution receipt; existing Treasury permission and owner role, distinct maker, fixed Reserve/Treasury accounts, false transfer gate plus internal funding gate, common maintenance exclusion, ordered metadata and journal/account NOWAIT locks, current balance check, exact journal identity, immutable replay, no orphan journal or generic reversal. Platform-only command does not add listing writer mappings; 56 barriers/112 triggers and global fallback retained. Actual authorized domain regression uses real persisted finance/owner actors and a clearly identified disposable opening-balance seed (not actual qualifying shareholder recovery income): conflict/gate/ACL, metadata/fallback/Reserve/key contention, same and different request races, stale balance denial, fault injection and rollback, exact-cent conservation, durable replay and orphan denial. Fresh PG17/18/database/applicable CI required. Qualifying Treasury profit classification and positive shareholder-derived Reserve income remain separate, not manufactured by removing existing shareholder activation guards. No claim of full Reserve parent closure. See scoped Reserve checklist. All 19 policies, 25 residual IDs, 37 accepted LRC/LRA tasks, disabled gates, draft/native pause preserved. No merge, deployment, live migration, financial activation or CI bypass.
