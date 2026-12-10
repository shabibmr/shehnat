#!/usr/bin/env bash
set -euo pipefail
# Called only by disposable database validation.
: "${DATABASE_URL:?set disposable DATABASE_URL}"
p(){ psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -At "$@"; }
p -f tests/shareholder_waiver_race_fixture.sql
IFS='|' read -r listing version request checker treasury baseline < <(p -c 'SELECT * FROM ci_waiver_race_fixture')
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# Use the actual restricted capability for both competing commands.
set +e
p -c "SET lock_timeout='15s'; SET ROLE shehnat_api_trade; SELECT public.listing_decide_review('$checker','$request',2,'approve',NULL)" >"$tmp/a" 2>&1 & a=$!
p -c "SET lock_timeout='15s'; SET ROLE shehnat_api_trade; SELECT public.listing_decide_review('$checker','$request',2,'approve',NULL)" >"$tmp/b" 2>&1 & b=$!
wait "$a"; ra=$?
wait "$b"; rb=$?
set -e
cat "$tmp/a" "$tmp/b"
if [[ $ra == 0 && $rb != 0 ]]; then grep -q 'stale listing review' "$tmp/b";
elif [[ $rb == 0 && $ra != 0 ]]; then grep -q 'stale listing review' "$tmp/a";
else echo 'Expected exactly one waiver approval'; exit 1; fi
[[ $(p -c "SELECT status FROM listings WHERE id='$listing'") == live ]]
[[ $(p -c "SELECT count(*) FROM listing_shareholder_approvals WHERE listing_version_id='$version'") == 1 ]]
[[ $(p -c "SELECT count(*) FROM funding_requests WHERE listing_id='$listing' AND request_type='waiver_stand_in' AND status='executed'") == 1 ]]
[[ $(p -c "SELECT count(*) FROM contributions WHERE listing_id='$listing' AND source='treasury' AND amount_cents=20000") == 1 ]]
[[ $(p -c "SELECT count(*) FROM ledger_transactions WHERE idempotency_key='waiver:$version'") == 1 ]]
[[ $(p -c "SELECT balance_cents FROM ledger_balances b JOIN ledger_accounts a ON a.id=b.account_id WHERE a.listing_id='$listing' AND a.kind='escrow'") == 20000 ]]
[[ $(p -c "SELECT balance_cents=$baseline-20000 FROM ledger_balances WHERE account_id='$treasury'") == t ]]
p -c "UPDATE system_settings SET value='false'::jsonb WHERE key IN ('finance.shareholder_funding_enabled','finance.internal_funding_enabled','finance.treasury_funding_enabled'); DROP TABLE ci_waiver_race_fixture;"
echo 'PASS concurrent restricted shareholder waiver approval'
