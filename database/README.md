# Production database (draft)
PostgreSQL 18 only. Use a fresh disposable database and migration owner:
```sh
psql -v ON_ERROR_STOP=1 -d shehnat -f database/migrations/001_foundation.sql
psql -v ON_ERROR_STOP=1 -d shehnat -f database/migrations/002_party_management.sql
psql -v ON_ERROR_STOP=1 -d shehnat -f database/seeds/001_reference.sql
psql -v ON_ERROR_STOP=1 -d shehnat -f database/tests/001_foundation_party_smoke.sql
```
74 physical tables of 74 logical tables. SQL has not been executed in PostgreSQL during authoring. Country seed is a sample, not launch-ready. No default exposure limit, blocked-country policy, credentials or approved financial rules. Do not enable production financial activity. See ../docs/production/README.md.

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
