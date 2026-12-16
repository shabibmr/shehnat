#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"
[[ ! -e "$STATE" && ! -L "$STATE" ]] || { echo 'Existing state: stop then explicit reset required' >&2; exit 2; }
[[ "$(node -p 'process.versions.node.split(".")[0]')" -ge 24 ]] || { echo 'Node 24 or later required' >&2; exit 2; }
assert_disposable_project
umask 077
mkdir "$STATE"
mkdir "$STATE/evidence"
# Explicit local-only environment, not inherited staging credentials.
dc up -d --wait db
[[ "$(sql -Atc 'select current_database()')" == adm006_browser ]]
[[ "$(sql -Atc "select current_setting('server_version_num')::int/10000")" == 18 ]]
[[ "$(sql -Atc "select count(*) from information_schema.tables where table_schema='public' and table_type='BASE TABLE'")" == 0 ]] || { echo 'Database not fresh; explicit reset required' >&2; exit 2; }
cd "$ROOT"
bash database/check-migration-identities.sh
for f in database/migrations/*.sql database/seeds/*.sql; do echo "LOCAL APPLY $f"; sql < "$f"; done
sql <<'SQL'
CREATE ROLE adm006_api LOGIN INHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS PASSWORD 'adm006-disposable-api';
GRANT shehnat_api_onboarding,shehnat_api_staff_review,shehnat_api_trade TO adm006_api;
SQL
sql < "$LOCAL_DIR/fixtures.sql"
openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj '/CN=localhost' -addext 'subjectAltName=DNS:localhost,IP:127.0.0.1' -keyout "$STATE/tls.key" -out "$STATE/tls.crt" >/dev/null 2>&1
node "$LOCAL_DIR/identity.mjs" init
# Synthetic scanner stub is isolated here; never shipped or used in production.
cat > "$STATE/scanner" <<'SCAN'
#!/bin/sh
# This is a fixture-only stub, not malware scanning evidence.
cat >/dev/null
exit 0
SCAN
chmod 700 "$STATE/scanner"
pids=()
# ${pids[@]+...} keeps an empty array safe under set -u on macOS bash 3.2.
cleanup(){ for pid in ${pids[@]+"${pids[@]}"}; do kill "$pid" 2>/dev/null || true; done; for pid in ${pids[@]+"${pids[@]}"}; do wait "$pid" 2>/dev/null || true; done; }
trap cleanup EXIT
trap 'exit 130' INT TERM
node "$LOCAL_DIR/identity.mjs" serve > "$STATE/identity.log" 2>&1 & pids+=("$!")
(cd production/backend; npm ci --no-audit --no-fund; npm run build)
(cd production/admin; npm ci --no-audit --no-fund)
# Actual server must reject migration-owner credentials before listening.
if (cd production/backend; timeout 15 env -i PATH="$PATH" HOME="$HOME" DATABASE_URL="$owner_url" OIDC_ISSUER=https://securetoken.google.com/adm-006-local OIDC_AUDIENCE=adm-006-local OIDC_JWKS_URL=https://127.0.0.1:54443/jwks PORT=58081 LISTEN_HOST=127.0.0.1 node dist/server.js) > "$STATE/owner-rejected.log" 2>&1; then echo 'Unsafe owner runtime accepted' >&2; exit 1; fi
grep -q 'Unsafe database runtime identity' "$STATE/owner-rejected.log" || { echo 'Expected owner privilege rejection' >&2; exit 1; }
key="$(openssl rand -hex 32)"
(cd production/backend; exec env -i PATH="$PATH" HOME="$HOME" DATABASE_URL="$runtime_url" OIDC_ISSUER=https://securetoken.google.com/adm-006-local OIDC_AUDIENCE=adm-006-local OIDC_JWKS_URL=https://127.0.0.1:54443/jwks NODE_EXTRA_CA_CERTS="$STATE/tls.crt" PORT=58080 LISTEN_HOST=127.0.0.1 REQUIRE_STAFF_MFA=true ENABLE_SWAGGER=false KYC_STORAGE_DIR="$STATE/evidence" KYC_ENCRYPTION_KEY_HEX="$key" KYC_ENCRYPTION_KEY_ID=adm006-local KYC_CLAMSCAN_PATH="$STATE/scanner" node dist/server.js) > "$STATE/backend.log" 2>&1 & pids+=("$!")
wait_url(){ for i in $(seq 1 60); do if curl --fail --silent "$1" >/dev/null; then return 0; fi; sleep 1; done; echo "Health check failed: $1" >&2; return 1; }
wait_url http://127.0.0.1:58080/health/ready
env -i PATH="$PATH" HOME="$HOME" node "$LOCAL_DIR/seed.mjs"
sql < "$LOCAL_DIR/listings.sql"
sql -Atc "select json_object_agg(scenario,request_id) from adm006_listing_fixture" > "$STATE/listings.json"
(cd production/admin; exec env -i PATH="$PATH" HOME="$HOME" VITE_AUTH_MODE=dev VITE_API_TARGET=http://127.0.0.1:58080 node node_modules/vite/bin/vite.js --host 127.0.0.1 --port 55173 --strictPort) > "$STATE/admin.log" 2>&1 & pids+=("$!")
wait_url http://127.0.0.1:55173/health/ready
touch "$STATE/ready"
echo 'ADM006 ready: http://127.0.0.1:55173'
# Supervise until any child exits. macOS ships bash 3.2, which has no `wait -n`,
# so poll the children instead; a TERM/INT still exits 130 within a second.
while :; do
  for pid in "${pids[@]}"; do
    if ! kill -0 "$pid" 2>/dev/null; then
      status=0; wait "$pid" || status=$?
      echo "Local stack process $pid exited with status $status" >&2
      exit "$status"
    fi
  done
  sleep 1
done
