# SHEHNAT Deal Broker — funding

Branch: `feat/deal-broker-funding`. Assigned tasks only. [Canonical tracker](https://github.com/shabibmr/shehnat/blob/feat/deal-broker-app/production/deal_broker/TASKS.md) retains all original requirements, deadlines, dependency baselines, crosswalk and evidence. Preserve existing code; merge via integration branch, not directly into main.

- [ ] DBR-042 — Display required capital deposit
- [ ] DBR-043 — Pay deposit using internal wallet
- [ ] DBR-044 — Shareholder deposit waiver status
- [ ] DBR-045 — Listing activation and publication
- [ ] DBR-046 — Funding progress dashboard
- [ ] DBR-047 — Funding completion and overdue status
- [ ] DBR-048 — Treasury funding visibility
- [ ] DBR-049 — Listing cancellation and refund status

## Acceptance and dependencies
Before marking a feature complete, record implementation commit, PR, applicable CI runs, API contract and negative authorization tests. Verify loading, empty, error, offline/retry and responsive states. For financial actions, test stale versions, duplicate requests, concurrent actions, rollback and ledger reconciliation; never treat a client-calculated amount as authoritative. Obtain approved financial/legal/Sharia rules, provider decisions and actual staging UAT separately. Confirm English/Arabic scope and exact Deal Broker role mapping with owner.

Financial execution gates remain disabled; no live deployment or migrations without authorization. Consult canonical tracker for dependencies before implementation.
