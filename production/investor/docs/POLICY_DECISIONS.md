# Investor policy decisions

## INV-TRANSPARENCY-20261217 — approved by owner, 17 December 2026

**Status:** Business decision approved; implementation and engineering acceptance pending.

Supersedes the earlier target-only disclosure rule insofar as it concealed the full deal amount and shipment quantities. Retain historical policy records. This reinforces ADR 0004 for the explicitly approved fields; it does not independently expand any other disclosure permission.

- Display the authoritative total Deal Amount and shipment quantities with their units and currency, in addition to the existing investment target. Apply to opportunity cards, detail, investment review, portfolio and isolated synthetic demo, across Web, Android and iOS.
- Keep Deal Amount, investment target, funded and remaining amounts conceptually distinct. Funding progress continues to use the existing funding target; no financial calculation or ledger rule is changed.
- The canonical GLOSSARY and TR-03 define funding_target_cents as the **entire planned budget** (goods plus step costs). expected_sale_cents is the expected sale total; shipment expected_goods_cost_cents is the goods-only cost. The owner explicitly confirmed on 17 December 2026 that Deal Amount means total trade cost including goods and operational expenses. Therefore Deal Amount is an exact presentation alias of approved funding_target_cents (historical progress expectedCostCents); not a new persisted amount, actual expense, expected sale or investor-only balance. Display the existing funding target separately as requested even when equal; preserve raised/remaining and all calculations.
- Use exact decimal quantity strings per shipment item (shipment_items.quantity numeric(18,6)) and the stored unit, tied to the authorized approved listing version or the investor's holding version. Never add quantities across incompatible units or substitute zero for missing data. Canonical currency is USD.
- Preserve existing approved/live/holding eligibility and authorization, restricted-runtime capabilities, cache/session isolation, immutable receipts, confidential documents and identities, and disabled financial switches. No raw unrestricted table grants.
- B01 must coordinate any new migration reservation, shared SQL/HTTP schema, generated API artifacts, and overlapping PRs. Preserve original applied migrations. Verify approved terms revisions and historical reads; use disposable PG17/PG18 restricted-runtime tests, API drift, Flutter tests, applicable platform builds and consolidated browser/UAT separately. Do not mark B06-09, GAP-028 or SHP-04 complete until accepted.

### Traceability and evidence

Baseline reviewed: main 93cf8c11c57db42eedb43f6669c12423ff6aeb92; manual-test e7e4080f7d5e0400ab66773ded492dcf4fe8ae20. The same investor-read.ts blob is present on both. Existing migrations 005/031/035 store and carry shipment items across immutable revisions; 050/143 expose expectedCostCents using funding_target_cents. Existing quantity gap is explicitly tracked in Investor TASKS and COMPLETION_PLAN. PR #188 overlaps discovery/portfolio UI; #154 overlaps the two Investor trackers. Reconcile changes rather than overwriting active work. No code, migration, test execution, merge or release acceptance is implied by this decision record.

### Owner clarification and candidate implementation — 2026-12-17

Amount semantics approved in follow-up. Candidate presentation uses existing exact cents on opportunity cards, detail, matching pinned contribution review and revision-bound holding progress; legacy isolated demo discovery/detail uses its own target. B01 notified on #192 comment 7815148470 and competing Investor PRs #188/#193/#200 and tracker #154 notified before edits. Quantity and units remain blocked on B01 contract/migration handoff; no synthetic production quantities or schema edits. Tests authored; actual acceptance pending.
