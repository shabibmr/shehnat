# SHEHNAT Deal Broker — shipment-planning

Branch: `feat/deal-broker-shipment-planning`. Assigned tasks only. [Canonical tracker](https://github.com/shabibmr/shehnat/blob/feat/deal-broker-app/production/deal_broker/TASKS.md) retains all original requirements, deadlines, dependency baselines, crosswalk and evidence. Preserve existing code; merge via integration branch, not directly into main.

- [ ] DBR-025 — Multiple shipment planning
- [ ] DBR-026 — Shipment step planning and ownership
- [ ] DBR-027 — Planned costs and expense estimation
- [ ] DBR-028 — Shipment duration and stage planning
- [ ] DBR-029 — Manager capital and investor profit-share terms
- [ ] DBR-030 — Financial projections and expected return preview
- [ ] DBR-031 — Listing documents, certificates and evidence
- [ ] DBR-032 — Listing validation and exposure checks
- [ ] DBR-033 — Submit listing for review

## Acceptance and dependencies
Before marking a feature complete, record implementation commit, PR, applicable CI runs, API contract and negative authorization tests. Verify loading, empty, error, offline/retry and responsive states. For financial actions, test stale versions, duplicate requests, concurrent actions, rollback and ledger reconciliation; never treat a client-calculated amount as authoritative. Obtain approved financial/legal/Sharia rules, provider decisions and actual staging UAT separately. Confirm English/Arabic scope and exact Deal Broker role mapping with owner.

Financial execution gates remain disabled; no live deployment or migrations without authorization. Consult canonical tracker for dependencies before implementation.
