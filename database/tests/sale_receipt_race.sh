#!/usr/bin/env bash
set -euo pipefail
# Only called against a disposable CI database, never staging or production.
: "${DATABASE_URL:?set disposable DATABASE_URL}"
p(){ psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -At "$@"; }
p -f tests/sale_receipt_race_fixture.sql
IFS='|' read -r listing shipment sale manager finance investor a_req b_req escrow baseline evidence account < <(p -c 'SELECT * FROM ci_sale_race_fixture')
tmp=$(mktemp -d)
cleanup(){ p -c "UPDATE system_settings SET value='false'::jsonb WHERE key IN ('finance.internal_funding_enabled','finance.sale_receipts_enabled'); DROP TABLE IF EXISTS ci_sale_race_fixture;" >/dev/null; rm -rf "$tmp"; }
trap cleanup EXIT
p -c "UPDATE system_settings SET value='true'::jsonb WHERE key IN ('finance.internal_funding_enabled','finance.sale_receipts_enabled')"
set +e
p -c "SET lock_timeout='15s'; SELECT sale_receipt_decide('$finance','$a_req',1,'confirm','Verified synthetic race credit')" >"$tmp/a" 2>&1 & a=$!
p -c "SET lock_timeout='15s'; SELECT sale_receipt_decide('$finance','$b_req',1,'confirm','Verified synthetic race credit')" >"$tmp/b" 2>&1 & b=$!
wait "$a"; ra=$?
wait "$b"; rb=$?
set -e
cat "$tmp/a" "$tmp/b"
[[ $ra == 0 && $rb == 0 ]]
if grep -q '"status": "confirmed"' "$tmp/a"; then
  grep -q '"status": "reconciliation_required"' "$tmp/b"
elif grep -q '"status": "confirmed"' "$tmp/b"; then
  grep -q '"status": "reconciliation_required"' "$tmp/a"
else
  echo 'Expected exactly one confirmed receipt and one persistent exception'; exit 1
fi
[[ $(p -c "SELECT coalesce(sum(amount_cents),0) FROM shipment_sale_receipts WHERE sale_id='$sale'") == 40000 ]]
[[ $(p -c "SELECT count(*) FROM shipment_sale_receipts WHERE sale_id='$sale'") == 1 ]]
[[ $(p -c "SELECT balance_cents FROM ledger_balances WHERE account_id='$escrow'") == $((baseline+40000)) ]]
[[ $(p -c "SELECT count(*) FROM ledger_transactions WHERE idempotency_key IN ('sale-receipt:$a_req','sale-receipt:$b_req')") == 1 ]]
[[ $(p -c "SELECT count(*) FROM external_incoming_payment_claims WHERE account_namespace='$account'") == 1 ]]
[[ $(p -c "SELECT count(*) FROM shipment_receipt_requests WHERE sale_id='$sale' AND status='pending'") == 1 ]]
[[ $(p -c "SELECT count(*) FROM sale_payment_exceptions WHERE sale_id='$sale' AND excess_cents=15000") == 1 ]]
[[ $(p -c "SELECT count(*) FROM sale_payment_exception_verifications v JOIN sale_payment_exceptions e ON e.request_id=v.request_id WHERE e.sale_id='$sale'") == 1 ]]
echo 'PASS concurrent receipt verification: one ledger posting and no overcollection'
