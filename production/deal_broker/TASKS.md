# SHEHNAT Deal Broker — testing-release

Branch: `feat/deal-broker-testing-release`. Assigned tasks only. [Canonical tracker](https://github.com/shabibmr/shehnat/blob/feat/deal-broker-app/production/deal_broker/TASKS.md) retains all original requirements, deadlines, dependency baselines, crosswalk and evidence. Preserve existing code; merge via integration branch, not directly into main.

- [ ] DBR-100 — Unit tests and BLoC tests
- [ ] DBR-101 — Widget and responsive layout tests
- [ ] DBR-102 — API integration and end-to-end tests
- [ ] DBR-103 — Authentication and session security
- [ ] DBR-104 — Ownership and cross-party access tests
- [ ] DBR-105 — Financial concurrency and idempotency
- [ ] DBR-106 — English/Arabic and accessibility testing
- [ ] DBR-107 — Staging deployment
- [ ] DBR-108 — iOS build, signing and distribution
- [ ] DBR-109 — Android build, signing and distribution
- [ ] DBR-110 — User acceptance testing
- [ ] DBR-111 — Production release and operational handover

## Acceptance and dependencies
Before marking a feature complete, record implementation commit, PR, applicable CI runs, API contract and negative authorization tests. Verify loading, empty, error, offline/retry and responsive states. For financial actions, test stale versions, duplicate requests, concurrent actions, rollback and ledger reconciliation; never treat a client-calculated amount as authoritative. Obtain approved financial/legal/Sharia rules, provider decisions and actual staging UAT separately. Confirm English/Arabic scope and exact Deal Broker role mapping with owner.

Financial execution gates remain disabled; no live deployment or migrations without authorization. Consult canonical tracker for dependencies before implementation.
