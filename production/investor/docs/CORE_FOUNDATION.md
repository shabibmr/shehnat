# Investor core foundation read contracts

Candidate migration 143 (renamed from unapplied Investor 139, SQL unchanged). No payment initiation, settlement posting, payout or financial policy activation.

- Portfolio summary represents all owned holdings, not the current page. Amounts remain integer cent strings; count is a decimal string. Portfolio, holding and posted returns return an opaque SHA-256 projection fingerprint; the client passes it on continuation. A changed projection returns 409 `financial_snapshot_changed`; refresh rather than mixing records. Legacy reads without a token are compatible but not snapshot-consistent. Fingerprints detect changed projections, not a persistent cross-request database snapshot. Whole-account scan performance requires evaluation.
- Holding detail uses one read-only repeatable-read transaction. Explicit version must belong to the authenticated investor; legacy ambiguous holdings fail closed. Progress and posted return navigation retain version identity. Only already posted allocations are projected; actual settlement posting remains gated.
- Wallet history aggregates exact signed wallet impact per journal before filtering and paging. It is not a per-entry ledger audit. Existing posting canonicalizes repeated account lines; additional physical multi-entry acceptance remains required if that invariant changes.
- Top-up history uses exclusive owned cursor, 50 rows plus lookahead. Foreign cursor is rejected; payment initiation remains unavailable. Wallet, top-up and withdrawal history are not persistent cross-request snapshots.
- Route leases retain loaders while a detail route is live; release removes cached detail loaders. Financial refresh uses session-owned scopes. Inbox acknowledgement retains prior pages and refreshes unread count, but explicit refresh is required to reconcile remote read state of older pages. Support references are bounded IDs, never raw error payloads.

Exact generated API declarations, PG17/18, backend/Flutter tests, native acceptance, consolidated real browser acceptance and staging UAT are separate gates. No applied migration identity is modified.
