import {test} from 'node:test';import {Pool} from 'pg';import {randomUUID} from 'node:crypto';import assert from 'node:assert/strict';import {reconcileFinancialLifecycleOnClient} from '../dist/financial-lifecycle-reconciliation.js';
test('internal payment findings share existing deterministic pagination without exposing provider secrets',async()=>{const row={domain:'payment_transaction',entity_id:'00000000-0000-7000-8000-000000000001',reason:'credit_present_while_adapter_gated'};let query,params;const c={async query(sql,args){query=sql;params=args;return {rows:[row]}}};const r=await reconcileFinancialLifecycleOnClient(c,10,row);assert.deepEqual(params,[11,row.domain,row.entity_id,row.reason]);assert.match(query,/payment_webhook_events/);assert.match(query,/payout_present_while_adapter_gated/);assert.doesNotMatch(query,/payload_encrypted|destination_snapshot_encrypted|provider_transaction_ref/);assert.deepEqual(r.exceptions,[row]);assert.equal(r.coverage,'partial');assert.ok(r.limitations.includes('external_provider_finality'))});


test('manual top-up diagnostics check missing payment linkage and both exact reversal legs',async()=>{
 let query;const c={async query(sql){query=sql;return {rows:[]}}};
 const result=await reconcileFinancialLifecycleOnClient(c,10);
 assert.match(query,/approved_payment_link_mismatch/);
 assert.match(query,/reversal_state_mismatch/);
 const reversal=query.slice(query.indexOf("'reversal_journal_mismatch'"),query.indexOf("'request_identity_mismatch'"));
 assert.match(reversal,/a\.party_id=m\.party_id/);
 assert.match(reversal,/e\.amount_cents=-m\.amount_cents/);
 assert.match(reversal,/a\.code='external:clearing'/);
 assert.match(reversal,/e\.amount_cents=m\.amount_cents/);
 assert.equal(result.coverage,'partial');
 assert.deepEqual(result.exceptions,[]);
});


// Execute the actual diagnostic SQL on isolated PostgreSQL copies of the migrated
// relation shapes. Never alter posted journals, disable triggers, or corrupt public rows.
test('manual top-up negative reconciliation fixtures detect missing links and invalid reversal legs',{skip:!process.env.DATABASE_URL},async()=>{
 const pool=new Pool({connectionString:process.env.DATABASE_URL});
 const c=await pool.connect();
 const tables=['funding_requests','contributions','ledger_accounts','withdrawals','fund_holds','ledger_transactions','ledger_entries','shipment_expenses','sale_proceeds_utilizations','contribution_refunds','payment_requests','manual_topups','payment_transactions','external_incoming_payment_claims','external_incoming_payment_recredits','manual_topup_reversals','payment_webhook_events','withdrawal_payouts','withdrawal_payout_history'];
 const [party,other,topup,request,payment,credit,reversal,reverseJournal,wallet,external,foreignWallet,wrongExternal,originalPayment,originalJournal]=Array.from({length:14},()=>randomUUID());
 const amount='2500000';
 try{
  await c.query('BEGIN');
  for(const name of tables)await c.query('CREATE TEMP TABLE '+name+' ON COMMIT DROP AS SELECT * FROM public.'+name+' WITH NO DATA');
  // Only the schema qualifier changes; run the entire production query, not a copied predicate.
  const diagnostic={async query(sql,args){
   const used=new Set([...sql.matchAll(/public\.([a-z_]+)/g)].map(m=>m[1]));
   assert.deepEqual([...used].sort(),[...tables].sort());
   return c.query(sql.replace(/public\.([a-z_]+)/g,'pg_temp.$1'),args);
  }};
  const insert=async(table,columns,values)=>{
   assert.ok(tables.includes(table));
   await c.query('INSERT INTO pg_temp.'+table+' ('+columns.join(',')+') VALUES ('+values.map((_,i)=>'$'+(i+1)).join(',')+')',values);
  };
  const account=async(id,owner,kind,code)=>insert('ledger_accounts',['id','party_id','kind','code','currency_code'],[id,owner,kind,code,'USD']);
  await account(wallet,party,'wallet','fixture-wallet');
  await account(foreignWallet,other,'wallet','fixture-foreign');
  await account(external,null,'external','external:clearing');
  await account(wrongExternal,null,'external','external:other');
  await insert('ledger_transactions',['id','kind','status'],[credit,'wallet_topup','posted']);
  await insert('ledger_transactions',['id','kind','status','reverses_transaction_id'],[reverseJournal,'wallet_topup_reversal','posted',credit]);
  const leg=async(journal,accountId,cents)=>insert('ledger_entries',['transaction_id','account_id','amount_cents'],[journal,accountId,cents]);
  await leg(credit,wallet,amount);await leg(credit,external,'-'+amount);
  await leg(reverseJournal,wallet,'-'+amount);await leg(reverseJournal,external,amount);
  await insert('manual_topups',['id','party_id','amount_cents','status','ledger_transaction_id','receiving_account_ref','bank_reference','reversed_at'],[topup,party,amount,'approved',credit,'fixture-account',' Fixture-Reference ','2026-12-14T00:00:00Z']);
  const insertRequest=()=>insert('payment_requests',['id','party_id','provider_code','merchant_reference','amount_cents','currency_code','status'],[request,party,'manual_bank','manual_bank:'+topup,amount,'USD','credited']);
  await insertRequest();
  await insert('payment_transactions',['id','payment_request_id','provider_code','amount_cents','fee_cents','currency_code','status','ledger_transaction_id','receiving_account_ref','verified_external_reference'],[payment,request,'manual_bank',amount,'0','USD','credited',credit,'fixture-account',' Fixture-Reference ']);
  const originalClaim=(sourceId=payment,journalId=credit)=>insert('external_incoming_payment_claims',['source_kind','source_id','journal_id','account_namespace','normalized_reference'],['wallet_topup',sourceId,journalId,'fixture-account','fixture-reference']);
  await originalClaim();
  await insert('manual_topup_reversals',['id','topup_id','status','ledger_transaction_id'],[reversal,topup,'approved',reverseJournal]);
  const check=async(expected)=>{
   const result=await reconcileFinancialLifecycleOnClient(diagnostic,200);
   assert.equal(result.coverage,'partial');
   assert.equal(result.truncated,false);
   assert.deepEqual(result.exceptions.filter(x=>x.entity_id===topup).map(x=>x.reason).sort(),[...expected].sort());
   return result;
  };
  assert.deepEqual((await check([])).exceptions,[]);
  // Original claim identity must match both normalized reference and account namespace.
  const checkPayment=async(reason)=>{
   const result=await check([]);
   assert.deepEqual(result.exceptions,[{domain:'payment_transaction',entity_id:payment,reason}]);
  };
  await c.query("UPDATE pg_temp.external_incoming_payment_claims SET account_namespace='wrong-account'");
  await checkPayment('incoming_claim_missing');
  await c.query("UPDATE pg_temp.external_incoming_payment_claims SET account_namespace='fixture-account', normalized_reference='wrong-reference'");
  await checkPayment('incoming_claim_missing');
  await c.query("UPDATE pg_temp.external_incoming_payment_claims SET normalized_reference='fixture-reference'");
  assert.deepEqual((await check([])).exceptions,[]);
  // A successor must match the same account/reference and an original claim.
  await c.query('DELETE FROM pg_temp.external_incoming_payment_claims');
  await originalClaim(originalPayment,originalJournal);
  await insert('external_incoming_payment_recredits',['source_id','journal_id','account_namespace','normalized_reference'],[payment,credit,'fixture-account','fixture-reference']);
  assert.deepEqual((await check([])).exceptions,[]);
  await c.query("UPDATE pg_temp.external_incoming_payment_recredits SET account_namespace='wrong-account'");
  await checkPayment('incoming_claim_missing');
  await c.query("UPDATE pg_temp.external_incoming_payment_recredits SET account_namespace='fixture-account', normalized_reference='wrong-reference'");
  await checkPayment('incoming_claim_missing');
  await c.query("UPDATE pg_temp.external_incoming_payment_recredits SET normalized_reference='fixture-reference'");
  await c.query('DELETE FROM pg_temp.external_incoming_payment_claims');
  await checkPayment('incoming_claim_missing');
  await originalClaim(originalPayment,originalJournal);
  assert.deepEqual((await check([])).exceptions,[]);
  // The original claim must be a wallet top-up, not a shipment receipt.
  await c.query("UPDATE pg_temp.external_incoming_payment_claims SET source_kind='shipment_receipt'");
  await checkPayment('incoming_claim_missing');
  await c.query("UPDATE pg_temp.external_incoming_payment_claims SET source_kind='wallet_topup'");
  assert.deepEqual((await check([])).exceptions,[]);
  // Credit legs must match exact cents and the USD wallet/clearing accounts.
  await c.query('UPDATE pg_temp.ledger_entries SET account_id=$1 WHERE transaction_id=$2 AND account_id=$3',[wrongExternal,credit,external]);
  await checkPayment('credit_present_while_adapter_gated');
  await c.query('UPDATE pg_temp.ledger_entries SET account_id=$1 WHERE transaction_id=$2 AND account_id=$3',[external,credit,wrongExternal]);
  await c.query("UPDATE pg_temp.ledger_accounts SET currency_code='EUR' WHERE id=$1",[external]);
  // The same clearing account is also used in the reversal.
  await check(['reversal_journal_mismatch']);
  assert.ok((await check(['reversal_journal_mismatch'])).exceptions.some(x=>x.entity_id===payment&&x.reason==='credit_present_while_adapter_gated'));
  await c.query("UPDATE pg_temp.ledger_accounts SET currency_code='USD' WHERE id=$1",[external]);
  await c.query("UPDATE pg_temp.ledger_accounts SET currency_code='EUR' WHERE id=$1",[wallet]);
  assert.ok((await check(['reversal_journal_mismatch'])).exceptions.some(x=>x.entity_id===payment&&x.reason==='credit_present_while_adapter_gated'));
  await c.query("UPDATE pg_temp.ledger_accounts SET currency_code='USD' WHERE id=$1",[wallet]);
  await c.query('UPDATE pg_temp.ledger_entries SET amount_cents=-1 WHERE transaction_id=$1 AND account_id=$2',[credit,external]);
  await checkPayment('credit_present_while_adapter_gated');
  await c.query('UPDATE pg_temp.ledger_entries SET amount_cents=$1 WHERE transaction_id=$2 AND account_id=$3',['-'+amount,credit,external]);
  assert.deepEqual((await check([])).exceptions,[]);
  // Missing linked request: reverse-side diagnostics must discover the approved deposit.
  await c.query('DELETE FROM pg_temp.payment_requests WHERE id=$1',[request]);
  await check(['approved_payment_link_mismatch']);
  await insertRequest();
  // A reversal approval without its marker (and the converse) is inconsistent.
  await c.query('UPDATE pg_temp.manual_topups SET reversed_at=NULL WHERE id=$1',[topup]);
  await check(['reversal_state_mismatch']);
  await c.query('UPDATE pg_temp.manual_topups SET reversed_at=now() WHERE id=$1',[topup]);
  await c.query("UPDATE pg_temp.manual_topup_reversals SET status='pending' WHERE id=$1",[reversal]);
  await check(['reversal_state_mismatch','reversal_journal_mismatch']);
  await c.query("UPDATE pg_temp.manual_topup_reversals SET status='approved' WHERE id=$1",[reversal]);
  // Balanced but attributed to the wrong investor.
  await c.query('UPDATE pg_temp.ledger_entries SET account_id=$1 WHERE transaction_id=$2 AND account_id=$3',[foreignWallet,reverseJournal,wallet]);
  await check(['reversal_journal_mismatch']);
  await c.query('UPDATE pg_temp.ledger_entries SET account_id=$1 WHERE transaction_id=$2 AND account_id=$3',[wallet,reverseJournal,foreignWallet]);
  // Wrong external amount and missing external leg each fail.
  await c.query('UPDATE pg_temp.ledger_entries SET amount_cents=1 WHERE transaction_id=$1 AND account_id=$2',[reverseJournal,external]);
  await check(['reversal_journal_mismatch']);
  await c.query('DELETE FROM pg_temp.ledger_entries WHERE transaction_id=$1 AND account_id=$2',[reverseJournal,external]);
  await check(['reversal_journal_mismatch']);
  await leg(reverseJournal,external,amount);
  assert.deepEqual((await check([])).exceptions,[]);
  // Exercise payout diagnostics on the same isolated relation shapes and actual query.
  const [withdrawal,hold,heldAccount,holdJournal,payoutJournal,requester,sender,confirmer,proof]=Array.from({length:9},()=>randomUUID());
  await account(heldAccount,party,'withdrawal_hold','fixture-hold');
  await insert('ledger_transactions',['id','kind','status','created_by'],[holdJournal,'withdrawal_hold','posted',requester]);
  await insert('ledger_transactions',['id','kind','status','reference','created_by'],[payoutJournal,'withdrawal_payout','posted',withdrawal,confirmer]);
  await insert('fund_holds',['id','party_id','hold_type','amount_cents','hold_account_id','wallet_account_id','hold_transaction_id','resolution_transaction_id','status'],[hold,party,'withdrawal',amount,heldAccount,wallet,holdJournal,payoutJournal,'consumed']);
  await insert('withdrawals',['id','party_id','amount_cents','fund_hold_id','status','requested_by','finance_approved_by','owner_approved_by'],[withdrawal,party,amount,hold,'paid',requester,sender,confirmer]);
  await leg(holdJournal,wallet,'-'+amount);await leg(holdJournal,heldAccount,amount);
  await leg(payoutJournal,heldAccount,'-'+amount);await leg(payoutJournal,external,amount);
  const sentOn='2026-12-01',sentAt='2026-12-01T12:00:00Z';
  const addPayout=()=>insert('withdrawal_payouts',['withdrawal_id','claimed_by','bank_reference','sent_on','proof_document_version_id','sent_by','sent_at','confirmed_by','confirmed_at'],[withdrawal,sender,'fixture-payout-ref',sentOn,proof,sender,sentAt,confirmer,sentAt]);
  const addHistory=()=>insert('withdrawal_payout_history',['withdrawal_id','bank_reference','sent_on','proof_document_version_id','sent_by','sent_at'],[withdrawal,'fixture-payout-ref',sentOn,proof,sender,sentAt]);
  const payoutCheck=async(expected)=>{
   const result=await check([]);
   assert.deepEqual(result.exceptions.map(x=>x.reason).sort(),[...expected].sort());
   assert.ok(result.exceptions.every(x=>x.entity_id===withdrawal||x.entity_id===hold));
  };
  await payoutCheck(['manual_payout_state_mismatch']);
  await addPayout();
  await payoutCheck(['manual_payout_history_mismatch']);
  await addHistory();
  await payoutCheck([]);
  await c.query("UPDATE pg_temp.withdrawal_payout_history SET bank_reference='wrong'");
  await payoutCheck(['manual_payout_history_mismatch']);
  await c.query("UPDATE pg_temp.withdrawal_payout_history SET bank_reference='fixture-payout-ref'");
  await c.query("UPDATE pg_temp.withdrawal_payout_history SET sent_at=sent_at+interval '1 second'");
  await payoutCheck(['manual_payout_history_mismatch']);
  await c.query('UPDATE pg_temp.withdrawal_payout_history SET sent_at=$1',[sentAt]);
  await payoutCheck([]);
  await c.query('UPDATE pg_temp.withdrawal_payouts SET confirmed_by=$1',[sender]);
  await payoutCheck(['manual_payout_state_mismatch','manual_payout_journal_identity_mismatch']);
  await c.query('UPDATE pg_temp.withdrawal_payouts SET confirmed_by=$1',[confirmer]);
  await c.query("UPDATE pg_temp.ledger_transactions SET reference='wrong' WHERE id=$1",[payoutJournal]);
  await payoutCheck(['manual_payout_journal_identity_mismatch']);
  await c.query('UPDATE pg_temp.ledger_transactions SET reference=$1 WHERE id=$2',[withdrawal,payoutJournal]);
  await c.query('UPDATE pg_temp.ledger_entries SET account_id=$1 WHERE transaction_id=$2 AND account_id=$3',[wrongExternal,payoutJournal,external]);
  await payoutCheck(['consumed_journal_mismatch']);
  await c.query('UPDATE pg_temp.ledger_entries SET account_id=$1 WHERE transaction_id=$2 AND account_id=$3',[external,payoutJournal,wrongExternal]);
  await payoutCheck([]);
  // A balanced hold sent to another wallet must not pass reconciliation.
  await c.query('UPDATE pg_temp.ledger_entries SET account_id=$1 WHERE transaction_id=$2 AND account_id=$3',[foreignWallet,holdJournal,wallet]);
  await payoutCheck(['hold_journal_legs_mismatch']);
  await c.query('UPDATE pg_temp.ledger_entries SET account_id=$1 WHERE transaction_id=$2 AND account_id=$3',[wallet,holdJournal,foreignWallet]);
  await c.query("UPDATE pg_temp.ledger_transactions SET status='draft' WHERE id=$1",[holdJournal]);
  await payoutCheck(['hold_journal_kind_mismatch']);
  await c.query("UPDATE pg_temp.ledger_transactions SET status='posted' WHERE id=$1",[holdJournal]);
  await c.query('UPDATE pg_temp.ledger_entries SET amount_cents=1 WHERE transaction_id=$1 AND account_id=$2',[holdJournal,heldAccount]);
  await payoutCheck(['hold_journal_legs_mismatch']);
  await c.query('UPDATE pg_temp.ledger_entries SET amount_cents=$1 WHERE transaction_id=$2 AND account_id=$3',[amount,holdJournal,heldAccount]);
  await payoutCheck([]);
  // Rejected withdrawal: resolution must return exact cents to its own wallet.
  const releaseJournal=randomUUID();
  await c.query('DELETE FROM pg_temp.withdrawal_payouts WHERE withdrawal_id=$1',[withdrawal]);
  await c.query("UPDATE pg_temp.withdrawals SET status='rejected' WHERE id=$1",[withdrawal]);
  await insert('ledger_transactions',['id','kind','status','reference','created_by','reverses_transaction_id'],[releaseJournal,'withdrawal_release','posted',withdrawal,confirmer,holdJournal]);
  await c.query("UPDATE pg_temp.fund_holds SET status='released', resolution_transaction_id=$1 WHERE id=$2",[releaseJournal,hold]);
  await leg(releaseJournal,heldAccount,'-'+amount);await leg(releaseJournal,wallet,amount);
  await payoutCheck([]);
  await c.query('UPDATE pg_temp.ledger_entries SET account_id=$1 WHERE transaction_id=$2 AND account_id=$3',[foreignWallet,releaseJournal,wallet]);
  await payoutCheck(['release_journal_legs_mismatch']);
  await c.query('UPDATE pg_temp.ledger_entries SET account_id=$1 WHERE transaction_id=$2 AND account_id=$3',[wallet,releaseJournal,foreignWallet]);
  await c.query('DELETE FROM pg_temp.ledger_entries WHERE transaction_id=$1 AND account_id=$2',[releaseJournal,wallet]);
  await payoutCheck(['release_journal_legs_mismatch']);
  await leg(releaseJournal,wallet,amount);
  await c.query("UPDATE pg_temp.ledger_transactions SET status='draft' WHERE id=$1",[releaseJournal]);
  await payoutCheck(['release_journal_reference_mismatch']);
  await c.query("UPDATE pg_temp.ledger_transactions SET status='posted' WHERE id=$1",[releaseJournal]);
  await payoutCheck([]);
 }finally{try{await c.query('ROLLBACK')}finally{c.release();await pool.end()}}
});
