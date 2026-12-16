# A09 disposable full-schema recovery rehearsal

Run on a dedicated unprivileged Linux runner, from the exact reviewed checkout. Never supply staging or production credentials, a database URL or an existing cluster. The harness creates private socket-only clusters and applies repository migrations and seeds.

```sh
python3 -m unittest discover -s database -p test_a09_full_schema_restore.py
python3 database/a09_full_schema_restore.py --bin-dir /usr/lib/postgresql/17/bin
python3 database/a09_full_schema_restore.py --bin-dir /usr/lib/postgresql/18/bin
```

Retain exact SHA, runner identity, migration inventory digest, PostgreSQL major, exit status and sanitized JSON output. A failed or incomplete run is not acceptance. If shutdown fails, quarantine the runner; never remove active database files. B01 owns shared CI wiring. This synthetic rehearsal does not establish production backup custody, RTO/RPO or operator recovery authorization.

Recovery must fail if any finance/trade release switch is not explicitly false, or any of the nine required finance release switches from `production/local/verify-runtime.sh` is absent. Do not change switches to obtain a passing rehearsal.

The rehearsal inventories and rechecks seed inputs and the existing `disposable_business_fixture.sql` alongside migrations. It requires a nonempty synthetic wallet/journal fingerprint, exact large-cent balance visibility through the restricted login, and denial of protected writes and role escalation. These are disposable fixtures only, not customer or production backup data. Retain seed and fixture digests in addition to the migration digest.
