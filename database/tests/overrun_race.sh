#!/usr/bin/env bash
set -euo pipefail
# Disposable CI database only.
: "${DATABASE_URL:?set disposable DATABASE_URL}"
p(){ psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -At "$@"; }
p -f tests/overrun_race_fixture.sql
IFS='|' read -r listing shipment manager ops finance investor a_req b_req escrow baseline treasury treasury_baseline evidence target_a target_b < <(p -c 'SELECT * FROM ci_overrun_race_fixture')
tmp=$(mktemp -d)
cleanup(){ p -c "UPDATE system_settings SET value='false'::jsonb WHERE key IN ('finance.internal_funding_enabled','finance.treasury_funding_enabled','finance.treasury_overrun_enabled'); DROP TABLE IF EXISTS ci_overrun_race_fixture;" >/dev/null; rm -rf "$tmp"; }
trap cleanup EXIT
p -c "UPDATE system_settings SET value='true'::jsonb WHERE key IN ('finance.internal_funding_enabled','finance.treasury_funding_enabled','finance.treasury_overrun_enabled')"
before=$(p -c 'SELECT count(*) FROM ledger_transactions')
set +e
p -c "SET lock_timeout='15s'; SELECT overrun_decide('$finance','$a_req',2,'execute','Execute A')" >"$tmp/a" 2>&1 & a=$!
p -c "SET lock_timeout='15s'; SELECT overrun_decide('$finance','$b_req',2,'execute','Execute B')" >"$tmp/b" 2>&1 & b=$!
wait "$a"; ra=$?
wait "$b"; rb=$?
set -e
cat "$tmp/a" "$tmp/b"
if [[ $ra == 0 && $rb != 0 ]]; then
 grep -q 'overrun snapshot changed' "$tmp/b"
elif [[ $rb == 0 && $ra != 0 ]]; then
 grep -q 'overrun snapshot changed' "$tmp/a"
else
 echo 'Expected exactly one valid competing overrun execution'; exit 1
fi
[[ $(p -c "SELECT count(*) FROM expense_overrun_requests WHERE listing_id='$listing' AND status='executed'") == 1 ]]
[[ $(p -c "SELECT count(*) FROM expense_overrun_requests WHERE listing_id='$listing' AND status='approved'") == 1 ]]
[[ $(p -c "SELECT count(*) FROM funding_requests WHERE listing_id='$listing' AND request_type='overrun_fill' AND status='executed'") == 1 ]]
[[ $(p -c "SELECT sum(c.amount_cents) FROM contributions c JOIN funding_requests f ON f.id=c.funding_request_id WHERE c.listing_id='$listing' AND f.request_type='overrun_fill'") == 10999 ]]
[[ $(p -c "SELECT balance_cents FROM ledger_balances WHERE account_id='$escrow'") == $((baseline+10999)) ]]
[[ $(p -c "SELECT balance_cents FROM ledger_balances WHERE account_id='$treasury'") == $((treasury_baseline-10999)) ]]
[[ $(p -c 'SELECT count(*) FROM ledger_transactions') == $((before+1)) ]]
echo 'PASS concurrent overrun execution: one exact contribution, stale approval rejected'
