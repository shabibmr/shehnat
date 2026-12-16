# BE-25 implementation checkpoint
- [x] Compose the existing provider verification port and 097 immutable import inside a transaction; validate diagnostic receipt before commit, return only allowlisted fields after commit.
- [ ] Real provider adapter, bounded authenticated transport, signature/finality and webhook event journal integration; no public route or runtime grants yet.
- [ ] Payment request state transitions, fee/partial/reversal policy, credit/payout and provider credentials require separate approval.
- [ ] Verify PostgreSQL rollback, replay and conflict behavior; no tests executed or gates changed.
