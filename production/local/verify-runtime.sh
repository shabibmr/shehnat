#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
# Must be started locally. Verify runtime via a real direct login, not SET ROLE.
[[ -f "$STATE/ready" ]] || { echo 'Start ADM006 first' >&2; exit 2; }
[[ "$(psql "$runtime_url" -X -Atc "select current_user=session_user and current_user='adm006_api'")" == t ]]
if denial="$(psql "$runtime_url" -X -v ON_ERROR_STOP=1 -v VERBOSITY=verbose -c 'BEGIN; UPDATE public.ledger_entries SET amount_cents=amount_cents WHERE false; ROLLBACK;' 2>&1)"; then echo 'Unsafe direct write allowed' >&2; exit 1; fi
grep -q '42501' <<< "$denial" || { echo 'Expected permission denial, not unrelated failure' >&2; exit 1; }
sql -Atc "SELECT key,value FROM system_settings WHERE key LIKE 'finance.%enabled' ORDER BY key"
[[ "$(sql -Atc "SELECT count(*) FROM system_settings WHERE key LIKE 'finance.%enabled' AND value IS DISTINCT FROM 'false'::jsonb")" == 0 ]]
# Require all known release switches to exist and be explicitly false.
[[ "$(sql -Atc "SELECT count(*) FROM system_settings WHERE key IN ('finance.cancellation_refunds_enabled','finance.expense_payments_enabled','finance.internal_funding_enabled','finance.sale_proceeds_enabled','finance.sale_receipts_enabled','finance.shareholder_funding_enabled','finance.treasury_funding_enabled','finance.treasury_overrun_enabled','finance.withdrawal_requests_enabled') AND value='false'::jsonb")" == 9 ]] || { echo 'Missing or non-closed required financial release switch' >&2; exit 1; }
echo 'PASS ADM006 runtime direct login, protected ledger and closed financial gates'
