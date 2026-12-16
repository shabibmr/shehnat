#!/usr/bin/env bash
set -euo pipefail
# Dedicated disposable GitHub Actions cluster only; never run against staging or production.
[[ "${GITHUB_ACTIONS:-}" == true && -n "${CI_PG_PORT:-}" && -n "${CI_PG_DIR:-}" && -n "${RUNNER_TEMP:-}" ]]
[[ "$CI_PG_PORT" =~ ^[0-9]+$ && "$CI_PG_DIR" == "$RUNNER_TEMP"/pg.* && -f "$CI_PG_DIR/PG_VERSION" ]]
[[ "$DATABASE_URL" == "postgresql://postgres:ci-only@127.0.0.1:$CI_PG_PORT/withdrawal_upgrade_ci" ]]
cd "$(dirname "$0")/.."
bash check-migration-identities.sh
p(){ psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 "$@"; }
[[ $(p -Atc "show server_version_num") -ge 180000 ]]
[[ $(p -Atc "select count(*) from information_schema.tables where table_schema='public' and table_type='BASE TABLE'") == 0 ]]
for x in migrations/*.sql; do
  # 214 replaces functions installed by 070; apply both in dependency order below.
  if [[ "$x" == migrations/070_investor_withdrawal_review.sql || "$x" == migrations/214_investor_withdrawal_command_fence.sql ]]; then continue; fi
  echo "BASELINE $x"; p -f "$x"
done
for x in seeds/*.sql; do p -f "$x"; done
snapshot(){
  for table in withdrawals ledger_accounts ledger_balances ledger_transactions ledger_entries fund_holds system_settings; do
    p -Atc "SELECT md5(coalesce(string_agg(to_jsonb(t)::text, ',' ORDER BY to_jsonb(t)::text),'')) FROM public.$table t"
  done
}
before=$(snapshot)
p -f migrations/070_investor_withdrawal_review.sql
[[ "$(snapshot)" == "$before" ]]
p -f tests/070_investor_withdrawal_review_smoke.sql
[[ "$(snapshot)" == "$before" ]]
echo "PASS late migration 070 upgrade and rollback-safe financial-state preservation"
p -f migrations/214_investor_withdrawal_command_fence.sql
[[ "$(snapshot)" == "$before" ]]
[[ $(p -Atc "SELECT count(*) FROM public.withdrawal_command_fences") == 0 ]]
p -f tests/070_investor_withdrawal_review_smoke.sql
[[ "$(snapshot)" == "$before" ]]
[[ $(p -Atc "SELECT count(*) FROM public.withdrawal_command_fences") == 0 ]]
echo "PASS additive migration 214 after late 070 and rollback-safe financial-state preservation"
