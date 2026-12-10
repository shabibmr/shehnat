#!/usr/bin/env bash
set -euo pipefail
# Only called against the fresh disposable validation database.
: "${DATABASE_URL:?set disposable DATABASE_URL}"
p(){ psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -At "$@"; }
p -f tests/treasury_race_fixture.sql
IFS='|' read -r listing request checker investor escrow treasury wallet baseline < <(p -c 'SELECT * FROM ci_funding_race_fixture')
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# Both sessions compete for the same exact remaining 5,000 cents.
set +e
p -c "SET lock_timeout='15s'; SELECT execute_overdue_treasury('$request','$checker')" >"$tmp/treasury" 2>&1 & a=$!
p -c "SET lock_timeout='15s'; SELECT fund_listing('$listing','$investor','investor',5000,'race-final')" >"$tmp/investor" 2>&1 & b=$!
wait "$a"; ra=$?
wait "$b"; rb=$?
set -e
cat "$tmp/treasury" "$tmp/investor"
if [[ $ra == 0 && $rb != 0 ]]; then
  grep -q 'invalid investor contribution' "$tmp/investor"
  [[ $(p -c "SELECT status FROM funding_requests WHERE id='$request'") == executed ]]
  [[ $(p -c "SELECT balance_cents FROM ledger_balances WHERE account_id='$wallet'") == 90000 ]]
  [[ $(p -c "SELECT balance_cents=$baseline FROM ledger_balances WHERE account_id='$treasury'") == t ]]
elif [[ $rb == 0 && $ra != 0 ]]; then
  grep -q 'treasury must fill exact remaining amount' "$tmp/treasury"
  [[ $(p -c "SELECT status FROM funding_requests WHERE id='$request'") == approved ]]
  [[ $(p -c "SELECT balance_cents FROM ledger_balances WHERE account_id='$wallet'") == 85000 ]]
  [[ $(p -c "SELECT balance_cents=$baseline+5000 FROM ledger_balances WHERE account_id='$treasury'") == t ]]
else
  echo 'Expected exactly one successful funding transaction'; exit 1
fi
[[ $(p -c "SELECT sum(amount_cents) FROM contributions WHERE listing_id='$listing'") == 100001 ]]
[[ $(p -c "SELECT count(*) FROM contributions WHERE listing_id='$listing'") == 3 ]]
[[ $(p -c "SELECT balance_cents FROM ledger_balances WHERE account_id='$escrow'") == 100001 ]]
[[ $(p -c "SELECT count(*) FROM ledger_transactions WHERE idempotency_key IN ('treasury:$request','fund:$investor:race-final')") == 1 ]]
p -c "UPDATE system_settings SET value='false'::jsonb WHERE key IN ('finance.internal_funding_enabled','finance.treasury_funding_enabled'); DROP TABLE ci_funding_race_fixture;"
echo 'PASS investor versus treasury funding race'
