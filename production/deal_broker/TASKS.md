# SHEHNAT Deal Broker — dashboard-listings

Branch: `feat/deal-broker-dashboard-listings`. Assigned tasks only. [Canonical tracker](https://github.com/shabibmr/shehnat/blob/feat/deal-broker-app/production/deal_broker/TASKS.md) retains all original requirements, deadlines, dependency baselines, crosswalk and evidence. Preserve existing code; merge via integration branch, not directly into main.

- [ ] DBR-019 — Deal Broker overview dashboard
- [ ] DBR-020 — My listings, filters and status summaries
- [ ] DBR-021 — Create listing draft
- [ ] DBR-022 — Edit and delete draft listings
- [ ] DBR-023 — Product, sourcing and destination details
- [ ] DBR-024 — Buyer and supplier information

## Acceptance and dependencies
Before marking a feature complete, record implementation commit, PR, applicable CI runs, API contract and negative authorization tests. Verify loading, empty, error, offline/retry and responsive states. For financial actions, test stale versions, duplicate requests, concurrent actions, rollback and ledger reconciliation; never treat a client-calculated amount as authoritative. Obtain approved financial/legal/Sharia rules, provider decisions and actual staging UAT separately. Confirm English/Arabic scope and exact Deal Broker role mapping with owner.

Financial execution gates remain disabled; no live deployment or migrations without authorization. Consult canonical tracker for dependencies before implementation.
