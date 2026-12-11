# SHEHNAT Deal Broker — auth

Branch: `feat/deal-broker-auth`. Assigned tasks only. [Canonical tracker](https://github.com/shabibmr/shehnat/blob/feat/deal-broker-app/production/deal_broker/TASKS.md) retains all requirements, legacy crosswalk, deadlines and evidence. Preserve existing branch code; merge via integration branch, not directly into main. 

**Backend / dependency baseline:** Existing IAM, KYC and manager APIs; migration 044 and assigned reviewer/default exposure policy. Verify role mapping, default exposure configuration, scanner, rejection vs return, ownership, session fencing and staging UAT.

- [ ] DBR-009 — Firebase authentication and Google sign-in
- [ ] DBR-010 — Account creation and Deal Broker role selection
- [ ] DBR-011 — Identity verification and KYC
- [ ] DBR-012 — Individual trader registration
- [ ] DBR-013 — Trading company registration
- [ ] DBR-014 — Business and trading evidence uploads
- [ ] DBR-015 — Registration submission and approval tracking
- [ ] DBR-016 — Returned application correction and resubmission
- [ ] DBR-017 — Profile, exposure limit and eligibility management
- [ ] DBR-018 — Account suspension and restriction handling

Before marking a feature complete, record implementation commit, PR, applicable CI runs, API contract and negative authorization tests. Verify loading, empty, error, offline/retry and responsive states. For financial actions, test stale versions, duplicate requests, concurrent actions, rollback and ledger reconciliation; never treat a client-calculated amount as authoritative. Obtain approved financial/legal/Sharia rules, provider decisions and actual staging UAT separately. Confirm English/Arabic scope and exact Deal Broker role mapping with owner.

Financial execution gates remain disabled; no live deployment or migrations without authorization. For dependencies and original acceptance criteria consult canonical tracker before implementation.
