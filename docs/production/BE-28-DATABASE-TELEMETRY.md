# BE-28 implementation checkpoint
- [x] Internal pool size/idle/waiting snapshot and per-pool transaction attempts, failures, acquisition errors, commit outcomes, rollback failures, in-flight and duration counters.
- [ ] Worker and outbox metrics (coordinate BE-23); secure exporter, alert policy, retention and process supervision.
- [ ] Verify commit/rollback and pool failure paths, cardinality, privacy and integration with other branches. No tests executed.
Counters are process-local; no SQL, credentials, actor identifiers, external exporter or public route. Existing transaction boundaries retained.
