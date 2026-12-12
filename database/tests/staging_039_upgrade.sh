#!/usr/bin/env bash
# Synthetic repository-039 upgrade only. Never use a deployed URL or claim live bootstrap parity.
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true && "${CI_PG_PORT:-}" =~ ^[0-9]+$ && -n "${RUNNER_TEMP:-}" ]]
[[ "${CI_PG_DIR:-}" == "$RUNNER_TEMP"/pg.* && -f "$CI_PG_DIR/PG_VERSION" ]]
[[ "${DATABASE_URL:-}" == "postgresql://postgres:ci-only@127.0.0.1:$CI_PG_PORT/shehnat_ci_staging_upgrade" ]]
cd "$(dirname "$0")/../.."
baseline=f8440d2727b7d5c5c91d07f505cf2d33914dc37e
git merge-base --is-ancestor "$baseline" HEAD
bash database/check-migration-identities.sh
p(){ psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 "$@"; }
[[ $(p -Atc "select current_database()") == shehnat_ci_staging_upgrade ]]
[[ $(p -Atc 'show server_version_num') =~ ^(17|18)[0-9]{4}$ ]]
[[ $(p -Atc "select count(*) from pg_class where relnamespace='public'::regnamespace") == 0 ]]
[[ $(p -Atc "select count(*) from pg_proc where pronamespace='public'::regnamespace") == 0 ]]
mapfile -t all < <(git ls-tree -r --name-only "$baseline" -- database/migrations | grep -E '\.sql$')
[[ ${#all[@]} == 116 ]]
git diff --exit-code "$baseline" HEAD -- "${all[@]}" database/seeds
# Pin the exact candidate inventory. Additional files require a refreshed reviewed baseline.
mapfile -t current < <(git ls-files database/migrations | grep -E '\.sql$')
[[ "${all[*]}" == "${current[*]}" ]]
initial=() pending=()
for x in "${all[@]}"; do
  prefix="$(basename "$x" | cut -c1-3)"
  if (( 10#$prefix <= 39 )); then initial+=("$x"); else pending+=("$x"); fi
done
[[ ${#initial[@]} == 40 && ${#pending[@]} == 76 ]]
for x in "${initial[@]}"; do echo "BASELINE $x"; p -f "$x"; done
for x in database/seeds/*.sql; do p -f "$x"; done
p -f database/disposable_business_fixture.sql
fingerprint(){
 p -At <<'SQL'
SELECT encode(sha256(convert_to(jsonb_build_object(
 'journal',(SELECT to_jsonb(t)-'updated_at' FROM public.ledger_transactions t WHERE t.idempotency_key='restore-fixture-credit'),
 'entries',(SELECT coalesce(jsonb_agg(jsonb_build_object('id',e.id,'account',e.account_id,'amount',e.amount_cents::text) ORDER BY e.id),'[]'::jsonb) FROM public.ledger_entries e JOIN public.ledger_transactions t ON t.id=e.transaction_id WHERE t.idempotency_key='restore-fixture-credit'),
 'wallet',(SELECT jsonb_build_object('account',a.id,'balance',b.balance_cents::text) FROM public.users u JOIN public.parties pt ON pt.user_id=u.id JOIN public.ledger_accounts a ON a.party_id=pt.id AND a.kind='wallet' JOIN public.ledger_balances b ON b.account_id=a.id WHERE u.email='restore-fixture-customer@example.invalid')
 )::text,'UTF8')),'hex');
SQL
}
assert_gates(){
 p <<'SQL'
DO $$ BEGIN
 IF (SELECT count(*) FROM public.system_settings WHERE key IN ('finance.internal_funding_enabled','finance.treasury_funding_enabled') AND value='false'::jsonb)<>2
 OR EXISTS(SELECT 1 FROM public.system_settings WHERE key ~ '^(finance|trade)\..*_enabled$' AND value IS DISTINCT FROM 'false'::jsonb)
 THEN RAISE EXCEPTION 'synthetic upgrade requires closed financial gates'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.ledger_transactions WHERE idempotency_key='restore-fixture-credit' AND status='posted')
 OR NOT EXISTS(SELECT 1 FROM public.users u JOIN public.parties pt ON pt.user_id=u.id JOIN public.ledger_accounts a ON a.party_id=pt.id AND a.kind='wallet' JOIN public.ledger_balances b ON b.account_id=a.id WHERE u.email='restore-fixture-customer@example.invalid' AND b.balance_cents=9007199254740993)
 THEN RAISE EXCEPTION 'synthetic historical journal or exact balance missing'; END IF;
END $$;
SQL
}
assert_gates
before="$(fingerprint)"
[[ "$before" =~ ^[a-f0-9]{64}$ ]]
for x in "${pending[@]}"; do echo "UPGRADE $x"; p -f "$x"; done
assert_gates
[[ "$(fingerprint)" == "$before" ]]
echo 'PASS synthetic repository 039 upgrade, preserved journal and exact cents, closed gates; no claim of actual staging parity'
