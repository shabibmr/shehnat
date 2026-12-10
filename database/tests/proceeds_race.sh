#!/usr/bin/env bash
set -euo pipefail
# Disposable CI database only, never staging/production.
: "${DATABASE_URL:?set disposable DATABASE_URL}"
p(){ psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -At "$@"; }
p -f tests/proceeds_race_fixture.sql
IFS='|' read -r listing shipment receipt manager finance investor a_req b_req escrow baseline evidence target_a target_b < <(p -c 'SELECT * FROM ci_proceeds_race_fixture')
tmp=$(mktemp -d)
cleanup(){ p -c "UPDATE system_settings SET value='false'::jsonb WHERE key IN ('finance.internal_funding_enabled','finance.sale_proceeds_enabled'); DROP TABLE IF EXISTS ci_proceeds_race_fixture;" >/dev/null; rm -rf "$tmp"; }
trap cleanup EXIT
p -c "UPDATE system_settings SET value='true'::jsonb WHERE key IN ('finance.internal_funding_enabled','finance.sale_proceeds_enabled')"
before=$(p -c 'SELECT count(*) FROM ledger_transactions')
set +e
p -c "SET lock_timeout='15s'; SELECT proceeds_decide('$finance','$a_req',1,'approve','Verified allocation A')" >"$tmp/a" 2>&1 & a=$!
p -c "SET lock_timeout='15s'; SELECT proceeds_decide('$finance','$b_req',1,'approve','Verified allocation B')" >"$tmp/b" 2>&1 & b=$!
wait "$a"; ra=$?
wait "$b"; rb=$?
set -e
cat "$tmp/a" "$tmp/b"
if [[ $ra == 0 && $rb != 0 ]]; then
 grep -q 'proceeds exceed available receipt or target expense' "$tmp/b"
elif [[ $rb == 0 && $ra != 0 ]]; then
 grep -q 'proceeds exceed available receipt or target expense' "$tmp/a"
else
 echo 'Expected exactly one successful competing reservation'; exit 1
fi
[[ $(p -c "SELECT coalesce(sum(amount_cents),0) FROM sale_proceeds_utilizations WHERE receipt_id='$receipt' AND status='approved'") == 25000 ]]
[[ $(p -c "SELECT count(*) FROM sale_proceeds_utilizations WHERE receipt_id='$receipt' AND status='proposed'") == 1 ]]
[[ $(p -c "SELECT balance_cents FROM ledger_balances WHERE account_id='$escrow'") == "$baseline" ]]
[[ $(p -c 'SELECT count(*) FROM ledger_transactions') == "$before" ]]
echo 'PASS concurrent proceeds reservations: no over-allocation and no ledger posting'
