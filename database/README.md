# Production database (draft)
PostgreSQL 17 is the deployment baseline; PostgreSQL 18 native UUIDv7 remains compatible. Use a fresh disposable database and migration owner. Run migration 000 before 001 on PostgreSQL 17. It supplies an RFC 9562 UUIDv7 generator with millisecond timestamps and random trailing bits, without extensions. It does not rewrite existing IDs. Run `bash database/validate.sh` for the full suite. Do not downgrade a PostgreSQL 18 database in place; use a separately reviewed export/import plan.

Before deploying to Supabase, disable Data API exposure for the application schema and review default privileges, schema ownership and restricted runtime grants. Do not run the destructive/disposable validation suite against a shared staging or production database.
```sh
psql -v ON_ERROR_STOP=1 -d shehnat -f database/migrations/000_uuidv7_compat.sql
psql -v ON_ERROR_STOP=1 -d shehnat -f database/migrations/001_foundation.sql
psql -v ON_ERROR_STOP=1 -d shehnat -f database/migrations/002_party_management.sql
psql -v ON_ERROR_STOP=1 -d shehnat -f database/seeds/001_reference.sql
psql -v ON_ERROR_STOP=1 -d shehnat -f database/tests/001_foundation_party_smoke.sql
```
74 physical tables of 74 logical tables. SQL has not been executed in PostgreSQL during authoring. The reference seed holds all 249 assigned ISO 3166-1 codes; phone codes are set only for a few. No default exposure limit, blocked-country policy, credentials or approved financial rules. Do not enable production financial activity. See ../docs/production/README.md.

## Common services (003)
```sh
psql -v ON_ERROR_STOP=1 -d shehnat -f database/migrations/003_common_services.sql
psql -v ON_ERROR_STOP=1 -d shehnat -f database/seeds/002_common_services.sql
psql -v ON_ERROR_STOP=1 -d shehnat -f database/tests/002_common_services_smoke.sql
```
Run after 001/002 and reference seed. Draft approval workflows only; see ../docs/production/common-services/README.md.

## Financial engine (004)
```sh
psql -v ON_ERROR_STOP=1 -d shehnat -f database/migrations/004_financial_engine.sql
psql -v ON_ERROR_STOP=1 -d shehnat -f database/seeds/003_financial_engine.sql
psql -v ON_ERROR_STOP=1 -d shehnat -f database/tests/003_financial_engine_smoke.sql
```
No live payment or withdrawal activation. See ../docs/production/financial-engine/README.md.

## Trade management (005)
```sh
psql -v ON_ERROR_STOP=1 -d shehnat -f database/migrations/005_trade_management.sql
psql -v ON_ERROR_STOP=1 -d shehnat -f database/seeds/004_trade_management.sql
psql -v ON_ERROR_STOP=1 -d shehnat -f database/tests/004_trade_management_smoke.sql
```
Draft only; approval and execution gated.

## Trade finance (006)
```sh
psql -v ON_ERROR_STOP=1 -d shehnat -f database/migrations/006_trade_finance.sql
psql -v ON_ERROR_STOP=1 -d shehnat -f database/tests/005_trade_finance_smoke.sql
```
No seed required. Financial execution gated.

## Settlement (007)
```sh
psql -v ON_ERROR_STOP=1 -d shehnat -f database/migrations/007_settlement.sql
psql -v ON_ERROR_STOP=1 -d shehnat -f database/tests/006_settlement_smoke.sql
```
No seed required. Draft only. See ../docs/production/DATABASE_BASELINE_STATUS.md for release gates.

## Migration identity and ordering

The two already-merged 052 files (`052_listing_evidence_access.sql` and `052_treasury_management.sql`) have distinct full filenames. Preserve both unchanged. `validate.sh` applies all files in lexical filename order on a disposable database; both 052 files precede 053. For any staged deployment, verify the applied migration inventory by full filename and checksum, not numeric prefix, against the database schema and deployment records. If tracking uses numeric versions only, halt and reconcile the inventory explicitly before applying anything; never mark a migration applied based on its prefix alone. Do not rename or replay an applied migration. Allocate subsequent unused numeric prefixes centrally. No live migration was performed as part of this review.
