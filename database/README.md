# Production database (draft)
PostgreSQL 18 only. Use a fresh disposable database and migration owner:
```sh
psql -v ON_ERROR_STOP=1 -d shehnat -f database/migrations/001_foundation.sql
psql -v ON_ERROR_STOP=1 -d shehnat -f database/migrations/002_party_management.sql
psql -v ON_ERROR_STOP=1 -d shehnat -f database/seeds/001_reference.sql
psql -v ON_ERROR_STOP=1 -d shehnat -f database/tests/001_foundation_party_smoke.sql
```
21 physical tables of 74 logical tables. SQL has not been executed in PostgreSQL during authoring. Country seed is a sample, not launch-ready. No default exposure limit, blocked-country policy, credentials or approved financial rules. Do not enable production financial activity. See ../docs/production/README.md.
