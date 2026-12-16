# Deal Broker — canonical task tracker

This duplicate 51-task tracker is superseded and retained only as a pointer stub per owner decision `#45` (`DBR-ROLE-STUB-CLEANUP`, 2026-12-16). Do not maintain a separate checklist here.

**Canonical tracker:** [../deal_broker/TASKS.md](../deal_broker/TASKS.md) (staged for `main` integration via [PR #118](https://github.com/shabibmr/shehnat/pull/118); also see [Owner Decisions Register (2026-12-16)](../../docs/production/OWNER_DECISIONS_20261216.md)).

Per owner confirmation on 2026-12-16 (`#44`, `#45`):
- **Role mapping:** Business **Deal Broker** maps to `manager` / `company` in backend APIs and database schemas.
- **V1 scope split:** Deal Broker app covers Onboarding, Listing Submission, Counter-Offers, and Deposit/Wallet at v1 launch; Admin Ops logs shipment progress, expenses, and sales in v1 (Broker read-only), with self-service ops (`DBR-050–085`) deferred to Phase 2.
- The canonical `../deal_broker/TASKS.md` file (once PR `#118` merges to `main`) is the single source of truth for DBR tasks.
