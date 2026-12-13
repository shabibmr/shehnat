#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${STAGING_ENV_FILE:?absolute path to private staging env required}"
[[ "$STAGING_ENV_FILE" = /* && -f "$STAGING_ENV_FILE" ]] || { echo 'Missing staging env'; exit 1; }
[[ "$(stat -c %a "$STAGING_ENV_FILE")" = 600 ]] || { echo 'Staging env must have mode 600'; exit 1; }
test -s ../admin/investor-web/index.html || { echo "Missing Investor web artifact"; exit 1; }
export STAGING_ENV_FILE
dc=(docker compose --project-name shehnat-staging --env-file "$STAGING_ENV_FILE" -f compose.yml)
command -v node >/dev/null || { echo "Node.js is required on the staging deployment host for effective configuration validation"; exit 1; }
# Pipe directly: rendered Compose JSON contains credentials. Never write it to logs or disk.
"${dc[@]}" config --format json | node compose-preflight.mjs
"${dc[@]}" build
# Initialize/update signatures before accepting evidence. Fail closed on failure.
"${dc[@]}" stop scanner-update
"${dc[@]}" run --rm --no-deps --entrypoint /usr/bin/freshclam scanner-update
"${dc[@]}" up -d --wait --wait-timeout 180
"${dc[@]}" exec -T backend node -e 'fetch("http://127.0.0.1:8080/health/ready").then(r=>{if(!r.ok)process.exit(1)}).catch(()=>process.exit(1))'
"${dc[@]}" exec -T backend /usr/bin/clamscan --version
"${dc[@]}" exec -T backend node scripts/scanner-smoke.mjs
echo 'Staging containers ready; restricted runtime startup guard and real scanner probe passed.'
