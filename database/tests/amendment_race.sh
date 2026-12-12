#!/usr/bin/env bash
set -euo pipefail
# Disposable CI database only.
: "${DATABASE_URL:?set disposable DATABASE_URL}"
p(){ psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -At "$@"; }
p -f tests/amendment_race_fixture.sql
IFS='|' read -r listing shipment manager reviewer investor a_req b_req a_step b_step proof baseline < <(p -c 'SELECT * FROM ci_amendment_race_fixture')
tmp=$(mktemp -d)
cleanup(){ p -c "UPDATE system_settings SET value='false'::jsonb WHERE key IN ('trade.shipment_execution_enabled','trade.shipment_amendments_enabled'); DROP TABLE IF EXISTS ci_amendment_race_fixture;" >/dev/null; rm -rf "$tmp"; }
trap cleanup EXIT
p -c "UPDATE system_settings SET value='true'::jsonb WHERE key IN ('trade.shipment_execution_enabled','trade.shipment_amendments_enabled')"
before=$(p -c 'SELECT count(*) FROM ledger_transactions')
set +e
p -c "SET lock_timeout='15s'; SELECT amendment_decide('$reviewer','$a_req',1,'approve','Review A')" >"$tmp/a" 2>&1 & a=$!
p -c "SET lock_timeout='15s'; SELECT amendment_decide('$reviewer','$b_req',1,'approve','Review B')" >"$tmp/b" 2>&1 & b=$!
wait "$a"; ra=$?
wait "$b"; rb=$?
set -e
cat "$tmp/a" "$tmp/b"
if [[ $ra == 0 && $rb != 0 ]]; then
 grep -q 'amendment snapshot changed' "$tmp/b"
elif [[ $rb == 0 && $ra != 0 ]]; then
 grep -q 'amendment snapshot changed' "$tmp/a"
else
 echo 'Expected exactly one competing amendment'; exit 1
fi
[[ $(p -c "SELECT shipment_plan_revision('$shipment')") == 1 ]]
[[ $(p -c "SELECT count(*) FROM shipment_amendment_requests WHERE change_id IN ('$a_req','$b_req') AND status='applied'") == 1 ]]
[[ $(p -c "SELECT count(*) FROM shipment_steps WHERE id IN ('$a_step','$b_step') AND planned_duration_days=1") == 2 ]]
[[ $(p -c "SELECT version FROM shipment_execution_runs WHERE shipment_id='$shipment'") == 2 ]]
[[ $(p -c "SELECT b.balance_cents FROM ledger_balances b JOIN ledger_accounts a ON a.id=b.account_id WHERE a.listing_id='$listing' AND a.kind='escrow'") == "$baseline" ]]
[[ $(p -c 'SELECT count(*) FROM ledger_transactions') == "$before" ]]
[[ $(p -c "SELECT count(*) FROM outbox_events e JOIN shipment_change_events h ON h.id=e.aggregate_id WHERE e.aggregate_type='shipment_change_event' AND e.event_type='shipment.amendment_applied' AND h.amendment_id IN ('$a_req','$b_req')") == 1 ]]
echo 'PASS concurrent amendment approval: one overlay revision, original plan and ledger unchanged'
