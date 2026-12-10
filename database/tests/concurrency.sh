#!/usr/bin/env bash
set -euo pipefail
# Disposable database only. Uses unique accounts/keys and verifies competing debits.
: "${DATABASE_URL:?set disposable DATABASE_URL}"
p(){ psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -At "$@"; }
suffix=$(p -c 'select uuidv7()')
src=$(p -c "insert into ledger_accounts(code,kind) values ('ci-external:$suffix','external') returning id" | head -1)
# Create two test parties and wallets to avoid touching seeded platform accounts.
wallet(){ p -c "with u as (insert into users(email,password_hash,account_type,status) values ('ci-'||uuidv7()||'@example.invalid','test','customer','active') returning id), q as (insert into parties(user_id,party_number,first_name,display_name,status,kyc_status) select id,left(uuidv7()::text,30),'CI','CI','active','pending' from u returning id) insert into ledger_accounts(code,kind,party_id) select 'ci-wallet:'||id,'wallet',id from q returning id" | head -1; }
w=$(wallet); dst=$(wallet)
post(){ local key=$1 from=$2 to=$3 amount=$4; p -c "select ledger_post('ci','$key',jsonb_build_array(jsonb_build_object('account_id','$from','amount_cents','-$amount'),jsonb_build_object('account_id','$to','amount_cents','$amount')))"; }
post "$suffix:fund" "$src" "$w" 100 >/dev/null
set +e
post "$suffix:a" "$w" "$dst" 80 >/tmp/shehnat-ci-a-$$ 2>&1 & a=$!
post "$suffix:b" "$w" "$dst" 80 >/tmp/shehnat-ci-b-$$ 2>&1 & b=$!
wait "$a"; ra=$?
wait "$b"; rb=$?
set -e
cat /tmp/shehnat-ci-a-$$ /tmp/shehnat-ci-b-$$
rm -f /tmp/shehnat-ci-a-$$ /tmp/shehnat-ci-b-$$
if ! { [[ $ra == 0 && $rb != 0 ]] || [[ $rb == 0 && $ra != 0 ]]; }; then echo "expected exactly one competing debit"; exit 1; fi
[[ $(p -c "select balance_cents from ledger_balances where account_id='$w'") == 20 ]]
[[ $(p -c "select balance_cents from ledger_balances where account_id='$dst'") == 80 ]]
echo 'PASS competing debits'
