# SHEHNAT Deal Broker — listing-review

Branch: `feat/deal-broker-listing-review`. Assigned tasks only. [Canonical tracker](https://github.com/shabibmr/shehnat/blob/feat/deal-broker-app/production/deal_broker/TASKS.md) retains all original requirements, deadlines, dependency baselines, crosswalk and evidence. Preserve existing code; merge via integration branch, not directly into main.

- [ ] DBR-034 — Listing review status and progress
- [ ] DBR-035 — Review comments and reasons
- [ ] DBR-036 — Returned listing correction and resubmission
- [ ] DBR-037 — Revised financial terms review
- [ ] DBR-038 — Accept or decline revised terms
- [ ] DBR-039 — Listing revision and approval history
- [ ] DBR-040 — Withdrawal and offer expiry handling
- [ ] DBR-041 — Approved terms and locked listing view

## Acceptance and dependencies
Before marking a feature complete, record implementation commit, PR, applicable CI runs, API contract and negative authorization tests. Verify loading, empty, error, offline/retry and responsive states. For financial actions, test stale versions, duplicate requests, concurrent actions, rollback and ledger reconciliation; never treat a client-calculated amount as authoritative. Obtain approved financial/legal/Sharia rules, provider decisions and actual staging UAT separately. Confirm English/Arabic scope and exact Deal Broker role mapping with owner.

Financial execution gates remain disabled; no live deployment or migrations without authorization. Consult canonical tracker for dependencies before implementation.
