# SHEHNAT Deal Broker — shipment-execution

Branch: `feat/deal-broker-shipment-execution`. Assigned tasks only. [Canonical tracker](https://github.com/shabibmr/shehnat/blob/feat/deal-broker-app/production/deal_broker/TASKS.md) retains all original requirements, deadlines, dependency baselines, crosswalk and evidence. Preserve existing code; merge via integration branch, not directly into main.

- [ ] DBR-050 — Active shipments dashboard
- [ ] DBR-051 — Shipment activation after full funding
- [ ] DBR-052 — Shipment schedule and timeline
- [ ] DBR-053 — Step assignment and ownership
- [ ] DBR-054 — Start and complete shipment steps
- [ ] DBR-055 — Upload mandatory step evidence
- [ ] DBR-056 — Step verification status
- [ ] DBR-057 — Stage progression and completion history
- [ ] DBR-058 — Live shipment plan change requests
- [ ] DBR-059 — Shipment delays and incident reporting
- [ ] DBR-060 — Incident resolution and write-off tracking

## Acceptance and dependencies
Before marking a feature complete, record implementation commit, PR, applicable CI runs, API contract and negative authorization tests. Verify loading, empty, error, offline/retry and responsive states. For financial actions, test stale versions, duplicate requests, concurrent actions, rollback and ledger reconciliation; never treat a client-calculated amount as authoritative. Obtain approved financial/legal/Sharia rules, provider decisions and actual staging UAT separately. Confirm English/Arabic scope and exact Deal Broker role mapping with owner.

Financial execution gates remain disabled; no live deployment or migrations without authorization. Consult canonical tracker for dependencies before implementation.
