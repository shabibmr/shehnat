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
git diff --exit-code "$baseline" HEAD -- "${all[@]}"
# Historical prefix must remain byte-identical; future migrations may append, never insert.
mapfile -t current < <(git ls-files database/migrations | grep -E '\.sql$')
[[ "${all[*]}" == "${current[*]:0:${#all[@]}}" ]]
initial=() pending=()
for x in "${current[@]}"; do
  prefix="$(basename "$x" | cut -c1-3)"
  if (( 10#$prefix <= 39 )); then initial+=("$x"); else pending+=("$x"); fi
done
[[ ${#initial[@]} == 40 && ${#pending[@]} -ge 76 ]]
for x in "${initial[@]}"; do echo "BASELINE $x"; p -f "$x"; done
mapfile -t seeds < <(git ls-tree -r --name-only "$baseline" -- database/seeds | grep -E '\.sql
p -f database/disposable_business_fixture.sql
fingerprint(){
 p -At <<'SQL'
SELECT encode(sha256(convert_to(jsonb_build_object(
 'journal',(SELECT jsonb_build_object('id',t.id,'kind',t.kind,'reference',t.reference,'idempotency_key',t.idempotency_key,'request_payload',t.request_payload,'memo',t.memo,'created_by',t.created_by,'reverses_transaction_id',t.reverses_transaction_id,'status',t.status,'created_at',t.created_at,'posted_at',t.posted_at) FROM public.ledger_transactions t WHERE t.idempotency_key='restore-fixture-credit'),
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
# Model the observed capability memberships, without creating any login or password.
p <<'SQL'
CREATE ROLE shehnat_stg_upgrade_probe NOLOGIN INHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
GRANT shehnat_api_onboarding,shehnat_api_staff_review,shehnat_api_trade TO shehnat_stg_upgrade_probe;
DO $ BEGIN
 IF NOT has_function_privilege('shehnat_stg_upgrade_probe','public.fund_listing(uuid,uuid,text,bigint,text)','EXECUTE') THEN RAISE EXCEPTION 'historical permission fixture not reproduced'; END IF;
END $;
SQL
assert_gates
before="$(fingerprint)"
[[ "$before" =~ ^[a-f0-9]{64}$ ]]
for x in "${pending[@]}"; do echo "UPGRADE $x"; p -f "$x"; done
assert_gates
[[ "$(fingerprint)" == "$before" ]]
p <<'SQL'
BEGIN;
SET LOCAL ROLE shehnat_stg_upgrade_probe;
DO $ DECLARE denied boolean:=false; BEGIN
 IF has_schema_privilege(current_user,'public','CREATE')
 OR has_function_privilege(current_user,'public.ledger_post(text,text,jsonb,text,text,uuid,uuid)','EXECUTE')
 OR has_function_privilege(current_user,'public.fund_listing(uuid,uuid,text,bigint,text)','EXECUTE')
 OR EXISTS(SELECT 1 FROM pg_class c WHERE c.relnamespace='public'::regnamespace AND c.relname IN ('ledger_accounts','ledger_transactions','ledger_entries','system_settings','contributions','withdrawals','funding_requests') AND (has_table_privilege(current_user,c.oid,'INSERT,UPDATE,DELETE,TRUNCATE') OR has_any_column_privilege(current_user,c.oid,'INSERT,UPDATE')))
 THEN RAISE EXCEPTION 'unsafe upgraded runtime capabilities'; END IF;
 BEGIN
  PERFORM public.fund_listing(NULL::uuid,NULL::uuid,'investor',1::bigint,'synthetic-denial');
 EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'raw funding invocation not denied by SQL privileges'; END IF;
 denied:=false;
 BEGIN PERFORM payload_encrypted FROM public.payment_webhook_events LIMIT 0;
 EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'raw webhook payload privilege exposed'; END IF;
 denied:=false;
 BEGIN PERFORM destination_snapshot_encrypted FROM public.withdrawals LIMIT 0;
 EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'raw withdrawal destination privilege exposed'; END IF;
END $;
ROLLBACK;
SQL
echo 'PASS synthetic repository 039 upgrade, preserved journal and exact cents, closed gates; no claim of actual staging parity'
)
[[ ${#seeds[@]} == 7 ]]
for x in "${seeds[@]}"; do git show "$baseline:$x" | p; done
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
