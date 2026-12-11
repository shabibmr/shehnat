# SHEHNAT Deal Broker — foundation

Branch: `feat/deal-broker-foundation`. Assigned tasks only. [Canonical tracker](https://github.com/shabibmr/shehnat/blob/feat/deal-broker-app/production/deal_broker/TASKS.md) retains all requirements, legacy crosswalk, deadlines and evidence. Preserve existing branch code; merge via integration branch, not directly into main. 

**Foundation baseline:** Flutter web, Android and iOS scaffolds implemented; shared UI and separate BLoC files in place. See verified checkpoint below.

- [x] DBR-001 — Create production Flutter application
- [x] DBR-002 — Clean Architecture and feature modules
- [x] DBR-003 — Flutter BLoC with separate bloc/event/state files
- [x] DBR-004 — Integrate shared SHEHNAT design system
- [x] DBR-005 — Navigation, routing and responsive shell
- [x] DBR-006 — API client, error handling and secure session management
- [x] DBR-007 — English/Arabic localization and RTL (proposed)
- [x] DBR-008 — Environment configuration, reproducible dependencies, builds and CI/CD

Before marking a feature complete, record implementation commit, PR, applicable CI runs, API contract and negative authorization tests. Verify loading, empty, error, offline/retry and responsive states. For financial actions, test stale versions, duplicate requests, concurrent actions, rollback and ledger reconciliation; never treat a client-calculated amount as authoritative. Obtain approved financial/legal/Sharia rules, provider decisions and actual staging UAT separately. Confirm English/Arabic scope and exact Deal Broker role mapping with owner.

Financial execution gates remain disabled; no live deployment or migrations without authorization. For dependencies and original acceptance criteria consult canonical tracker before implementation.
