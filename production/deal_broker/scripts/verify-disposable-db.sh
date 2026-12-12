#!/usr/bin/env bash
set -euo pipefail
umask 077
root="$1"
command -v docker >/dev/null
command -v psql >/dev/null
# Explicitly create a new isolated container. No caller-provided DB URL is used.
unset DATABASE_URL RESTRICTED_ONBOARDING_DATABASE_URL PGHOST PGPORT PGUSER PGPASSWORD PGDATABASE PGOPTIONS PGSERVICE PGSERVICEFILE PGSSLMODE
cid=''
cleanup(){ if [[ -n "$cid" ]]; then docker rm -f -v "$cid" >/dev/null 2>&1 || true; fi; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
cid="$(docker run --rm -d -e POSTGRES_PASSWORD=ci-only -e POSTGRES_DB=shehnat_ci -p 127.0.0.1::5432 postgres:17)"
port="$(docker port "$cid" 5432/tcp | awk -F: 'NR==1{print $NF}')"
[[ "$port" =~ ^[0-9]+$ ]]
export DATABASE_URL="postgresql://postgres:ci-only@127.0.0.1:$port/shehnat_ci"
export RESTRICTED_ONBOARDING_DATABASE_URL="postgresql://shehnat_ci_onboarding:ci-onboarding-only@127.0.0.1:$port/shehnat_ci"
ready=0
for i in $(seq 1 60); do
 if docker exec "$cid" pg_isready -U postgres -d shehnat_ci >/dev/null 2>&1 && psql "$DATABASE_URL" -X -Atc 'select 1' >/dev/null 2>&1; then ready=1; break; fi
 sleep 1
done
[[ "$ready" == 1 ]] || { echo 'Disposable PostgreSQL did not start'; exit 1; }
cd "$root"
bash database/validate.sh
psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 <<'SQL'
CREATE ROLE shehnat_ci_onboarding LOGIN INHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS PASSWORD 'ci-onboarding-only';
GRANT shehnat_api_onboarding,shehnat_api_staff_review,shehnat_api_trade TO shehnat_ci_onboarding;
SQL
cd production/backend
npm test
