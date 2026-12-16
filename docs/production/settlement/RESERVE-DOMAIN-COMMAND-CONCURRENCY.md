# Cycle 18 — Reserve domain command concurrency

Scope: draft PR #131. FBR-001 v1.1 items 6–10, particularly item 8 independently owner-approved Reserve-to-Treasury transfer bounded by balance. No new profit classification, automatic transfer, shareholder activation, Reserve funding policy or third-actor rule. Owner authorization and execution are atomic. This is a restricted operator-only development adapter; no runtime grant or live activation.

| ID | Acceptance requirement | Status |
|---|---|---|
| RDC-01 | Exact fixed Reserve/Treasury accounts, immutable proposal/digest and actual Treasury maker | Accepted — tested transfer scope |
| RDC-02 | Independent current owner approval, gate/permission denial and balance-bound execution | Accepted — tested transfer scope |
| RDC-03 | Maintenance, metadata, fallback, journal and sorted account contention with bounded retry | Accepted — tested transfer scope |
| RDC-04 | Same-request and different-request races, stale available balance, exact replay/conflict | Accepted — tested transfer scope |
| RDC-05 | Atomic failure injection, rollback, exact-cent journal and balance conservation | Accepted — tested transfer scope |
| RDC-06 | Durable owner approval/execution receipt, immutability, restricted ACL and orphan/reversal protection | Accepted — tested transfer scope; direct reversal regression outstanding |
| RDC-07 | Genuine qualifying Treasury profit classification and Reserve income domain contention, or separately authorized narrow parent scope | Outstanding; existing shareholder activation/source prerequisite retained |
| RDC-08 | PostgreSQL 17/18, database upgrades, applicable CI and formal register/parent acceptance | Pending |

Opening balance is an explicit disposable synthetic credit, not genuine qualifying Reserve income. The transfer itself uses the actual new domain command and persisted staff roles. Do not conflate transfer acceptance with shareholder profit classification or production authorization.

## Cycle 18 — Reserve domain transfer concurrency candidate (2026-12-14)
Baseline `4680bbd86b38517091cbdef99dbc36534176bb66` retains LRC 30/30 and LRA 7/7 accepted; four Cycle 18 parents remain. FBR item 8 provides independent owner-approved, balance-bounded Reserve-to-Treasury plan. Extend existing unmerged 183 (no new migration identity) with immutable operator-only exact request/hash and atomic independent owner approval/execution receipt; existing Treasury permission and owner role, distinct maker, fixed Reserve/Treasury accounts, false transfer gate plus internal funding gate, common maintenance exclusion, ordered metadata and journal/account NOWAIT locks, current balance check, exact journal identity, immutable replay, no orphan journal or generic reversal. Platform-only command does not add listing writer mappings; 56 barriers/112 triggers and global fallback retained. Actual authorized domain regression uses real persisted finance/owner actors and a clearly identified disposable opening-balance seed (not actual qualifying shareholder recovery income): conflict/gate/ACL, metadata/fallback/Reserve/key contention, same and different request races, stale balance denial, fault injection and rollback, exact-cent conservation, durable replay and orphan denial. Fresh PG17/18/database/applicable CI required. Qualifying Treasury profit classification and positive shareholder-derived Reserve income remain separate, not manufactured by removing existing shareholder activation guards. No claim of full Reserve parent closure. See scoped Reserve checklist. All 19 policies, 25 residual IDs, 37 accepted LRC/LRA tasks, disabled gates, draft/native pause preserved. No merge, deployment, live migration, financial activation or CI bypass.

## Cycle 18 — RDC-01–06 scoped transfer engineering acceptance (2026-12-14)
Exact implementation HEAD `2def4978127a205e021c0d3db5bedc8ffa560967`: PG17 49206729478/151376738081 and PG18 49206729492/151376738312 each 280/280, zero failures/skips, including explicit owner-authorized Reserve transfer domain contention, conservation and immutable replay test; database 49206729463 all 16 passed. Accept RDC-01–06 for operator-only Reserve-to-Treasury transfer scope, including the tested immutable proposal, actual maker/owner roles, bounded account/metadata/journal contention, competing balance requests, rollback, exact journal, durable replay, restricted ACL and orphan denial. Reversal guard implemented but direct reversal regression not separately demonstrated; retain as additional acceptance gap. Opening balance explicitly synthetic disposable seed, not qualifying Reserve income. RDC-07 remains open: migration 181 ordinary and specialized shortfall decisions explicitly reject shareholder listings; migration 183 retains that restriction. Existing 063 pinned shareholder approval/funding and 180 classification evidence do not provide a genuine posted qualifying original without additional typed shareholder settlement implementation. Do not bypass these guards. RDC-08 and all four Cycle 18 parents remain open. Investor/Deal Broker validation running at inspection; native 151376837662 explicitly DEFERRED. Preserve 37 accepted LRC/LRA tasks, 19 policies, 25 residual IDs, 56 barriers/112 writer triggers, global fallback, disabled gates, draft/native pause. No merge, deployment, live migration, activation or CI bypass.

## Cycle 18.2 — SHS implementation and acceptance checklist (2026-12-14)

Dedicated shareholder settlement scope; ordinary and specialized nonshareholder guards retained. No new financial authority, gate activation or documentary evidence fabricated.

| ID | Requirement | Status |
|---|---|---|
| SHS-01 | Independently approved pinned shareholder classification, eligibility and exact version/terms | Pending |
| SHS-02 | Genuine Treasury funding approval, immutable journal and original contribution weights | Pending |
| SHS-03 | Exact positive profit split, principal/loss treatment, buyer odd cent, destination identity and conservation | Arithmetic regression candidate cb4141a78541bd5a232ab5f97a215b172c4185fc; typed distribution and persisted destination verification pending |
| SHS-04 | Immutable typed independent approval with source/candidate/plan digest and post-lock authorization | Pending |
| SHS-05 | Dedicated gated atomic execution, persisted allocations, journals, immutable receipt and closure checks | Pending |
| SHS-06 | Genuine posted shareholder shortfall through approved domain workflows | Pending |
| SHS-07 | Verified receipt-bound recovery principal/profit classification and original weights | Pending |
| SHS-08 | Genuine Reserve income contention, rollback and replay against authorized transfers | Pending |
| SHS-09 | Direct generic reversal denial and original record preservation | Regression candidate c051258e3b42367070ec22bc063b53a35072e5df; CI acceptance pending |
| SHS-10 | Fresh exact-HEAD PG17/18, migration and applicable CI evidence and register reconciliation | Pending |

Migration 174 retains related-party and Sharia documentary verification blockers. Do not manufacture evidence, repin rules, weaken existing guards or activate gates. LRC/LRA/RDC 43/45 formally accepted remains unchanged; RDC-07/08 and four Cycle 18 parents remain open. Preserve 19 policies, 25 residuals, 56 barriers/112 triggers, global fallback, original branches, migration identities, native pause, draft and staging UAT. No release, merge, deployment or live migration.
