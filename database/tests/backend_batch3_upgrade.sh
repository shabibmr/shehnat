#!/usr/bin/env bash
set -euo pipefail
# Never use a developer, staging or production URL.
[[ "${GITHUB_ACTIONS:-}" == true && -n "${CI_PG_PORT:-}" && -n "${CI_PG_DIR:-}" && -n "${RUNNER_TEMP:-}" ]]
[[ "$CI_PG_PORT" =~ ^[0-9]+$ && "$CI_PG_DIR" == "$RUNNER_TEMP"/pg.* && -f "$CI_PG_DIR/PG_VERSION" ]]
[[ "$DATABASE_URL" == "postgresql://postgres:ci-only@127.0.0.1:$CI_PG_PORT/backend_batch3_upgrade_ci" ]]
cd "$(dirname "$0")/../.."
base=17871646beae8041da10d0013600eb769c9e4dbb
git merge-base --is-ancestor "$base" HEAD
bash database/check-migration-identities.sh
p(){ psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 "$@"; }
[[ $(p -Atc 'show server_version_num') -ge 170000 ]]
[[ $(p -Atc "select count(*) from information_schema.tables where table_schema='public' and table_type='BASE TABLE'") == 0 ]]
# Verify every historical filename and SQL blob, rather than assuming a prefix boundary.
mapfile -t baseline < <(git ls-tree -r --name-only "$base" -- database/migrations | grep -E '\.sql$')
[[ ${#baseline[@]} == 109 ]]
git diff --exit-code "$base" HEAD -- "${baseline[@]}"
# Freeze this historical test at the accepted Batch 3 inventory. Later
# migrations get independent upgrade tests and cannot change these files.
batch3=11e23f1381c54a9a546da53b1e151a7e6818548f
git merge-base --is-ancestor "$batch3" HEAD
mapfile -t delta < <(git diff --name-only --diff-filter=A "$base" "$batch3" -- database/migrations)
[[ ${#delta[@]} == 4 ]]
[[ $(git diff --name-only "$base" "$batch3" -- database/migrations | wc -l) == 4 ]]
git diff --exit-code "$batch3" HEAD -- "${delta[@]}"
for x in "${delta[@]}"; do
  [[ "$x" =~ ^database/migrations/(139|14[0-2])_[a-z0-9_]+\.sql$ ]]
done
for x in "${baseline[@]}"; do echo "BASELINE $x"; p -f "$x"; done
for x in database/seeds/*.sql; do p -f "$x"; done
# A committed historical synthetic journal, payment request and outbox event.
# No financial gate is opened. Nothing refers to a live system.
p <<'SQL'
BEGIN;
DO $$
DECLARE a uuid; pt uuid; w uuid; ext uuid; owner_id uuid; country uuid;
BEGIN
 SELECT id INTO STRICT country FROM public.countries WHERE iso2='IN';
 INSERT INTO public.users(email,password_hash,account_type,status)
 VALUES('batch3-upgrade-owner@example.invalid','synthetic','staff','active') RETURNING id INTO owner_id;
 INSERT INTO public.user_roles(user_id,role_id) SELECT owner_id,id FROM public.roles WHERE code='owner';
 INSERT INTO public.users(email,password_hash,account_type,status)
 VALUES('batch3-upgrade@example.invalid','synthetic','customer','active') RETURNING id INTO a;
 INSERT INTO public.parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at)
 VALUES(a,left(uuidv7()::text,30),'Synthetic','Upgrade','1990-01-01',country,country,'active','approved',now()) RETURNING id INTO pt;
 INSERT INTO public.party_roles(party_id,role_code,status,approved_by,approved_at)
 VALUES(pt,'investor','active',owner_id,now());
 SELECT id INTO STRICT w FROM public.ledger_accounts WHERE party_id=pt AND kind='wallet';
 SELECT id INTO STRICT ext FROM public.ledger_accounts WHERE code='external:clearing';
 PERFORM public.ledger_post('synthetic_test_credit','batch3-upgrade:'||uuidv7(),jsonb_build_array(jsonb_build_object('account_id',ext,'amount_cents','-9007199254740993'),jsonb_build_object('account_id',w,'amount_cents','9007199254740993')));
 INSERT INTO public.payment_requests(party_id,provider_code,merchant_reference,amount_cents,status)
 VALUES(pt,'synthetic-upgrade','batch3-historical',9007199254740993,'review');
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,available_at)
 VALUES('test.historical','test',pt,'batch3-historical-event','2099-01-01'::timestamptz);
END $$;
COMMIT;
SQL
sql=$(mktemp "$RUNNER_TEMP/batch3-upgrade.XXXXXX")
trap 'rm -f "$sql"' EXIT
cat > "$sql" <<'SQL'
DO $$ BEGIN
 IF to_regprocedure('public.outbox_queue_health()') IS NOT NULL OR
    to_regprocedure('public.add_staff_application_comment(uuid,uuid,integer,text,text,text,text)') IS NOT NULL OR
    to_regprocedure('public.emit_shipment_change_notice()') IS NOT NULL
 THEN RAISE EXCEPTION 'candidate already present in baseline'; END IF;
 IF EXISTS(SELECT 1 FROM public.system_settings WHERE key ~ '^(finance|trade)\..*_enabled$' AND value IS DISTINCT FROM 'false'::jsonb)
 THEN RAISE EXCEPTION 'baseline financial gate open'; END IF;
END $$;
CREATE TEMP TABLE batch3_baseline_rows(relation_name text PRIMARY KEY, rows jsonb NOT NULL);
DO $$ DECLARE r record; snapshot jsonb;
BEGIN
 FOR r IN SELECT c.relname FROM pg_class c WHERE c.relnamespace='public'::regnamespace AND c.relkind IN ('r','p') ORDER BY c.relname LOOP
  EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text),''[]''::jsonb) FROM public.%I t',r.relname) INTO snapshot;
  INSERT INTO batch3_baseline_rows VALUES(r.relname,snapshot);
 END LOOP;
 INSERT INTO batch3_baseline_rows SELECT 'ledger_balances',coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text),'[]'::jsonb) FROM public.ledger_balances t;
 IF (SELECT count(*) FROM batch3_baseline_rows)<40 THEN RAISE EXCEPTION 'incomplete baseline snapshot'; END IF;
END $$;
SQL
for x in "${delta[@]}"; do printf '\\echo UPGRADE %s\n\\i %s\n' "$x" "$x" >> "$sql"; done
cat >> "$sql" <<'SQL'
DO $$ DECLARE r record; current_rows jsonb;
BEGIN
 FOR r IN SELECT * FROM batch3_baseline_rows LOOP
  EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text),''[]''::jsonb) FROM public.%I t',r.relation_name) INTO current_rows;
  IF current_rows IS DISTINCT FROM r.rows THEN RAISE EXCEPTION 'existing rows changed: %',r.relation_name; END IF;
 END LOOP;
 IF NOT EXISTS(SELECT 1 FROM public.ledger_balances WHERE balance_cents=9007199254740993) THEN RAISE EXCEPTION 'historical exact cents lost'; END IF;
 IF EXISTS(SELECT 1 FROM public.system_settings WHERE key ~ '^(finance|trade)\..*_enabled$' AND value IS DISTINCT FROM 'false'::jsonb)
 THEN RAISE EXCEPTION 'upgrade financial gate open'; END IF;
 IF to_regprocedure('public.outbox_queue_health()') IS NULL OR
    to_regprocedure('public.add_staff_application_comment(uuid,uuid,integer,text,text,text,text)') IS NULL OR
    to_regprocedure('public.emit_shipment_change_notice()') IS NULL OR
    (SELECT public.staff_operations_activity(u.id,'2000-01-01','2000-01-02',NULL)->>'amendmentAware' FROM public.users u WHERE email='batch3-upgrade-owner@example.invalid') IS DISTINCT FROM 'true'
 THEN RAISE EXCEPTION 'candidate objects missing'; END IF;
END $$;
SQL
p -f "$sql"
# Existing regression fixtures own their transactions and roll back synthetic activity.
cd database
for x in tests/074_outbox_worker_smoke.sql tests/090_treasury_export_lifecycle_smoke.sql tests/095_treasury_export_processor_smoke.sql tests/123_withdrawal_domain_notice_smoke.sql tests/102_own_application_comments_smoke.sql tests/139_outbox_queue_health_smoke.sql; do
 echo "UPGRADE TEST $x"; p -f "$x"
done
echo 'PASS exact current-main Batch 3 upgrade, historical rows, exact cents, closed gates and scoped regression fixtures'
