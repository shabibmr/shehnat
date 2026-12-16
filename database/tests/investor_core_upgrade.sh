#!/usr/bin/env bash
set -euo pipefail
# Disposable loopback clusters only, never staging or production.
[[ "${GITHUB_ACTIONS:-}" == true && -n "${RUNNER_TEMP:-}" ]]
[[ "${CI_PG_PORT:-}" =~ ^[0-9]+$ && "${CI_PG_DIR:-}" == "$RUNNER_TEMP"/pg.* && -f "$CI_PG_DIR/PG_VERSION" ]]
[[ "${DATABASE_URL:-}" == "postgresql://postgres:ci-only@127.0.0.1:$CI_PG_PORT/investor_core_upgrade_ci" ]]
cd "$(dirname "$0")/../.."
base=11e23f1381c54a9a546da53b1e151a7e6818548f
candidate=database/migrations/143_investor_core_read_models.sql
git merge-base --is-ancestor "$base" HEAD
bash database/check-migration-identities.sh
p(){ psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 "$@"; }
[[ $(p -Atc 'show server_version_num') -ge 170000 ]]
[[ $(p -Atc "select count(*) from information_schema.tables where table_schema='public' and table_type='BASE TABLE'") == 0 ]]
inventory=$(git ls-tree -r --name-only "$base" -- database/migrations | grep -E '\.sql$')
[[ $(printf '%s\n' "$inventory" | grep -c '.') == 113 ]]
[[ $(git diff --name-only --diff-filter=A "$base" HEAD -- "$candidate") == "$candidate" ]]
while IFS= read -r x; do
  git diff --exit-code "$base" HEAD -- "$x"
  echo "BASELINE $x"
  p -f "$x"
done <<< "$inventory"
for x in database/seeds/*.sql; do p -f "$x"; done
p -v candidate="$candidate" <<'SQL'
DO $$ BEGIN
 IF to_regprocedure('public.investor_holding_progress(uuid,uuid,uuid)') IS NOT NULL OR
    to_regprocedure('public.investor_posted_returns_page(uuid,integer,integer)') IS NOT NULL OR
    to_regprocedure('public.investor_top_up_history_page(uuid,uuid)') IS NOT NULL
 THEN RAISE EXCEPTION 'investor candidate already present in baseline'; END IF;
 IF EXISTS (SELECT FROM public.system_settings WHERE key ~ '^(finance|trade)\..*_enabled$' AND value IS DISTINCT FROM 'false'::jsonb)
 THEN RAISE EXCEPTION 'baseline financial gate open'; END IF;
END $$;
CREATE TEMP TABLE investor_upgrade_settings AS TABLE public.system_settings;
\i :candidate
DO $$ DECLARE f regprocedure;
BEGIN
 FOREACH f IN ARRAY ARRAY[
   'public.investor_holding_progress(uuid,uuid,uuid)'::regprocedure,
   'public.investor_posted_returns_page(uuid,integer,integer)'::regprocedure,
   'public.investor_top_up_history_page(uuid,uuid)'::regprocedure
 ] LOOP
  IF NOT has_function_privilege('shehnat_api_trade', f, 'EXECUTE') OR
     EXISTS (SELECT FROM pg_proc p, LATERAL aclexplode(coalesce(p.proacl, acldefault('f',p.proowner))) a
             WHERE p.oid=f AND a.grantee=0 AND a.privilege_type='EXECUTE')
  THEN RAISE EXCEPTION 'incorrect execute grants for %',f; END IF;
 END LOOP;
 IF EXISTS ((SELECT * FROM public.system_settings EXCEPT ALL SELECT * FROM investor_upgrade_settings)
            UNION ALL (SELECT * FROM investor_upgrade_settings EXCEPT ALL SELECT * FROM public.system_settings))
 THEN RAISE EXCEPTION 'system settings changed during investor upgrade'; END IF;
END $$;
SET ROLE shehnat_api_trade;
DO $$ BEGIN
 BEGIN
  PERFORM public.investor_top_up_history_page(NULL,NULL);
  RAISE EXCEPTION 'unbound actor received wallet history';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
SQL
echo 'PASS migration 143 over unchanged Batch 3 history; execute grants, actor rejection and gates preserved'
