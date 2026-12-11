# SHEHNAT Deal Broker — expenses

Branch: `feat/deal-broker-expenses`. Assigned tasks only. [Canonical tracker](https://github.com/shabibmr/shehnat/blob/feat/deal-broker-app/production/deal_broker/TASKS.md) retains all original requirements, deadlines, dependency baselines, crosswalk and evidence. Preserve existing code; merge via integration branch, not directly into main.

- [ ] DBR-061 — Planned expense management
- [ ] DBR-062 — Unplanned expense requests
- [ ] DBR-063 — Expense evidence and supporting documents
- [ ] DBR-064 — Expense submission and approval status
- [ ] DBR-065 — Escrow-funded expense payment status
- [ ] DBR-066 — Planned versus actual expense analysis
- [ ] DBR-067 — Budget variance and overrun requests
- [ ] DBR-068 — Treasury overrun contribution tracking
- [ ] DBR-069 — Shipment financial statement

## Acceptance and dependencies
Before marking a feature complete, record implementation commit, PR, applicable CI runs, API contract and negative authorization tests. Verify loading, empty, error, offline/retry and responsive states. For financial actions, test stale versions, duplicate requests, concurrent actions, rollback and ledger reconciliation; never treat a client-calculated amount as authoritative. Obtain approved financial/legal/Sharia rules, provider decisions and actual staging UAT separately. Confirm English/Arabic scope and exact Deal Broker role mapping with owner.

Financial execution gates remain disabled; no live deployment or migrations without authorization. Consult canonical tracker for dependencies before implementation.
