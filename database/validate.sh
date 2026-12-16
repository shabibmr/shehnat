#!/usr/bin/env bash
set -euo pipefail
: "${DATABASE_URL:?set a fresh disposable PostgreSQL 17 or 18 DATABASE_URL}"
cd "$(dirname "$0")"
bash check-migration-identities.sh
p(){ psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 "$@"; }
[[ $(p -Atc 'show server_version_num') -ge 170000 ]]
[[ $(p -Atc "select count(*) from information_schema.tables where table_schema='public' and table_type='BASE TABLE'") == 0 ]]
for x in migrations/*.sql; do echo "APPLY $x"; p -f "$x"; done
for x in seeds/*.sql; do echo "SEED $x"; p -f "$x"; done
for x in tests/*_smoke.sql; do echo "TEST $x"; p -f "$x"; done
bash tests/concurrency.sh
bash tests/treasury_race.sh
bash tests/sale_receipt_race.sh
bash tests/proceeds_race.sh
bash tests/overrun_race.sh
bash tests/shareholder_waiver_race.sh
bash tests/amendment_race.sh
echo 'PASS database validation'
