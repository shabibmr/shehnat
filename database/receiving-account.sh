#!/usr/bin/env bash
# Register or deactivate a company receiving account (ADR 0025).
set -euo pipefail
: "${DATABASE_URL:?Use a separately authorized migration/operator connection; never the API login}"
: "${OWNER_ID:?Existing active owner UUID}"
: "${ACCOUNT_REF:?Stable reference for the company bank account, e.g. ENBD-USD-1234}"
: "${REASON:?Auditable operator reason}"
case "${1:-}" in
 register) active=true ;;
 deactivate) active=false ;;
 *) echo 'Usage: bash database/receiving-account.sh register|deactivate' >&2; exit 2;;
esac
psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -v actor="$OWNER_ID" -v ref="$ACCOUNT_REF" -v active="$active" -v reason="$REASON" <<'SQL'
SELECT public.operator_receiving_account(:'actor'::uuid,:'ref',:'active'::boolean,:'reason') AS receiving_account;
SQL
