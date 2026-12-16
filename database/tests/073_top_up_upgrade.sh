#!/usr/bin/env bash
set -euo pipefail
# Only the dedicated GitHub Actions disposable cluster is permitted.
[[ "${GITHUB_ACTIONS:-}" == true && -n "${CI_PG_PORT:-}" && -n "${CI_PG_DIR:-}" && -n "${RUNNER_TEMP:-}" ]]
[[ "$CI_PG_PORT" =~ ^[0-9]+$ && "$CI_PG_DIR" == "$RUNNER_TEMP"/pg.* && -f "$CI_PG_DIR/PG_VERSION" ]]
[[ "$DATABASE_URL" == "postgresql://postgres:ci-only@127.0.0.1:$CI_PG_PORT/topup_upgrade_ci" ]]
cd "$(dirname "$0")/.."
bash check-migration-identities.sh
p(){ psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 "$@"; }
[[ $(p -Atc "show server_version_num") -ge 180000 ]]
[[ $(p -Atc "select count(*) from information_schema.tables where table_schema='public' and table_type='BASE TABLE'") == 0 ]]
# Build the already-migrated baseline, including all later-numbered main migrations.
for x in migrations/*.sql; do
  if [[ "$x" == migrations/073_investor_top_up_history.sql ]]; then continue; fi
  echo "BASELINE $x"; p -f "$x"
done
for x in seeds/*.sql; do p -f "$x"; done
p -f tests/073_top_up_upgrade.sql
echo "PASS late migration 073 upgrade, ownership, exact cents and financial-state preservation"
