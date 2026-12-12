# Common services implementation checkpoint
- [x] Candidate operator-only owner-checked draft creation, serialized revision assignment, digest-bound publication and atomic retirement of prior effective version; audit metadata only.
- [ ] Confirm publication authority, immediate publication policy and approved legal content; address idempotency and lock ordering with consent and staff revocation; no runtime grants or HTTP endpoint yet.
- [ ] Scoped comments, audit and notification integration; coordinate parallel branches.
- [ ] Verify migration 100 reservation, actual SQL and two-user concurrency. No tests executed or live migration applied.

## Owner-approved residual scope (PR #88)
Restricted consent and participant comment HTTP acceptance and SQL lifecycle fixtures passed on eb0e6280; migration identities are 132–138 on combined candidate. BE-CS-R1 legal administration HTTP and approved publication lifecycle, BE-CS-R2 staff comments/audit/notifications, BE-CS-R3 required consent/revocation policy remain open. No publication or consent policy approved by engineering integration.
