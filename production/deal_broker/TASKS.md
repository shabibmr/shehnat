# SHEHNAT Deal Broker — wallet

Branch: `feat/deal-broker-wallet`. Assigned tasks only. [Canonical tracker](https://github.com/shabibmr/shehnat/blob/feat/deal-broker-app/production/deal_broker/TASKS.md) retains all original requirements, deadlines, dependency baselines, crosswalk and evidence. Preserve existing code; merge via integration branch, not directly into main.

- [ ] DBR-086 — Wallet balance and held balance
- [ ] DBR-087 — Wallet transaction history
- [ ] DBR-088 — Wallet top-up
- [ ] DBR-089 — Bank account management
- [ ] DBR-090 — Withdrawal request
- [ ] DBR-091 — Withdrawal approval and payout tracking
- [ ] DBR-092 — Wallet statements

## Acceptance and dependencies
Before marking a feature complete, record implementation commit, PR, applicable CI runs, API contract and negative authorization tests. Verify loading, empty, error, offline/retry and responsive states. For financial actions, test stale versions, duplicate requests, concurrent actions, rollback and ledger reconciliation; never treat a client-calculated amount as authoritative. Obtain approved financial/legal/Sharia rules, provider decisions and actual staging UAT separately. Confirm English/Arabic scope and exact Deal Broker role mapping with owner.

Financial execution gates remain disabled; no live deployment or migrations without authorization. Consult canonical tracker for dependencies before implementation.
