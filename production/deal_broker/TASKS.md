# SHEHNAT Deal Broker — sales-receipts

Branch: `feat/deal-broker-sales-receipts`. Assigned tasks only. [Canonical tracker](https://github.com/shabibmr/shehnat/blob/feat/deal-broker-app/production/deal_broker/TASKS.md) retains all original requirements, deadlines, dependency baselines, crosswalk and evidence. Preserve existing code; merge via integration branch, not directly into main.

- [ ] DBR-070 — Record shipment sales and invoices
- [ ] DBR-071 — Upload sales supporting documents
- [ ] DBR-072 — Record buyer payment and receipts
- [ ] DBR-073 — Partial receipts and outstanding amounts
- [ ] DBR-074 — Receipt verification status
- [ ] DBR-075 — Payment shortfall and exceptions
- [ ] DBR-076 — Sale proceeds utilization requests
- [ ] DBR-077 — Actual revenue and collection summary

## Acceptance and dependencies
Before marking a feature complete, record implementation commit, PR, applicable CI runs, API contract and negative authorization tests. Verify loading, empty, error, offline/retry and responsive states. For financial actions, test stale versions, duplicate requests, concurrent actions, rollback and ledger reconciliation; never treat a client-calculated amount as authoritative. Obtain approved financial/legal/Sharia rules, provider decisions and actual staging UAT separately. Confirm English/Arabic scope and exact Deal Broker role mapping with owner.

Financial execution gates remain disabled; no live deployment or migrations without authorization. Consult canonical tracker for dependencies before implementation.
