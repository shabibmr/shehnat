import {test} from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';import {readFile} from 'node:fs/promises';import {randomUUID} from 'node:crypto';
import {capturePreparationEvidence,captureV11AllocationCandidate,reviewV11AllocationCandidate} from '../dist/settlement-preparation-evidence.js';
import {recoverRetentionAuthorization} from '../dist/financial-command-recovery.js';
const db=process.env.DATABASE_URL,restricted=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const gate='finance.v11_retention_creation_enabled';
test('PostgreSQL: gated retention rejects historical rule and protects actual approved expense under ledger locks',{skip:!db||!restricted},async()=>{
 for(const url of [db,restricted]){const address=new URL(url);assert.ok(['localhost','127.0.0.1','[::1]'].includes(address.hostname));assert.ok(['/shehnat_ci','/adm006_validation'].includes(address.pathname));}
 const owner=new Pool({connectionString:db}),runtime=new Pool({connectionString:restricted});
 const prepare=async(listing,maker,reviewer)=>{
  const prior=(await owner.query('SELECT coalesce(max(revision),0)::int n FROM public.settlement_diagnostic_revisions WHERE listing_id=$1',[listing])).rows[0].n;
  const p=await capturePreparationEvidence(owner,maker,listing,prior);
  const x=await captureV11AllocationCandidate(owner,maker,p.diagnosticId,p.evidenceHash,p.liabilityHash);
  await reviewV11AllocationCandidate(owner,reviewer,p.diagnosticId,x.candidateHash,'calculation_checked','Disposable calculation review');
  return {p,x};
 };
 const authorize=(client,actor,p,x)=>client.query('SELECT public.authorize_listing_expense_retention($1,$2,$3,$4) result',[actor,p.diagnosticId,x.candidateHash,'Disposable independent retention authorization']);
 const tx=await owner.connect();
 try{
  const f=(await owner.query(`SELECT o.listing_id,o.requested_by maker,o.approved_by reviewer FROM public.expense_overrun_requests o JOIN public.shipment_expenses e ON e.id=o.expense_id
   WHERE o.status='executed' AND e.status='approved' AND e.description IN ('Race overrun A','Race overrun B') LIMIT 1`)).rows[0];
  assert.ok(f);
  const old=await prepare(f.listing_id,f.maker,f.reviewer);
  await assert.rejects(authorize(owner,f.reviewer,old.p,old.x),/retention creation disabled/);
  await tx.query('BEGIN');
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[gate]);
  await assert.rejects(authorize(tx,f.reviewer,old.p,old.x),/approved pinned v1.1 rule required/);
  await tx.query('ROLLBACK');
  // Reuse existing complete disposable fixture, but create a NEW explicitly pinned
  // synthetic v1.1 listing. Never mutate the historical fixture or any approved rule.
  const template=await readFile(new URL('../../../database/tests/overrun_race_fixture.sql',import.meta.url),'utf8');
  const fixture=template.replaceAll('ci_overrun_race_fixture','ci_v11_retention_fixture')
   .replaceAll('Race overrun A','Retention fixture A').replaceAll('Race overrun B','Retention fixture B')
   .replace("'Synthetic only','{}','test','approved'","'Synthetic v1.1 only','{\"policy\":\"SHEHNAT-FBR-001-v1.1\"}','SHEHNAT-FBR-001-v1.1','approved'");
  assert.notEqual(fixture,template);
  await owner.query(fixture);
  const n=(await owner.query('SELECT * FROM public.ci_v11_retention_fixture')).rows[0];
  assert.ok(n);
  await tx.query('BEGIN');
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key IN ('finance.internal_funding_enabled','finance.treasury_funding_enabled','finance.treasury_overrun_enabled')");
  await tx.query("SELECT public.overrun_decide($1,$2,2,'execute','Disposable retained liability')",[n.finance_id,n.first_request]);
  await tx.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key IN ('finance.internal_funding_enabled','finance.treasury_funding_enabled','finance.treasury_overrun_enabled')");
  await tx.query('COMMIT');
  const current=await prepare(n.listing_id,n.operations_id,n.finance_id);
  const count=async()=> (await owner.query('SELECT count(*)::text n FROM public.ledger_transactions')).rows[0].n;
  const before=await count();
  const intent={actorId:n.finance_id,diagnosticId:current.p.diagnosticId,candidateHash:current.x.candidateHash,reason:'Disposable independent retention authorization'};
  const absent={state:'unresolved',commandId:null,outcome:null,executionAuthorized:false};
  const snapshot=async(client)=>(await client.query("SELECT (SELECT count(*) FROM public.listing_expense_retention_commitments)::text commitments,(SELECT count(*) FROM public.ledger_transactions)::text journals,(SELECT count(*) FROM public.audit_logs)::text audit,(SELECT count(*) FROM public.outbox_events)::text outbox")).rows[0];
  const original=await snapshot(owner);
  assert.deepEqual(await recoverRetentionAuthorization(owner,intent),absent);
  await tx.query('BEGIN');
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[gate]);
  const provisional=(await authorize(tx,n.finance_id,current.p,current.x)).rows[0].result;
  assert.deepEqual(await recoverRetentionAuthorization(tx,intent),{state:'recorded',commandId:intent.diagnosticId,outcome:provisional,executionAuthorized:false});
  assert.deepEqual(await recoverRetentionAuthorization(owner,intent),absent);
  await tx.query('ROLLBACK');
  assert.deepEqual(await recoverRetentionAuthorization(owner,intent),absent);
  assert.deepEqual(await snapshot(owner),original);
  await tx.query('BEGIN');
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[gate]);
  const receipt=(await authorize(tx,n.finance_id,current.p,current.x)).rows[0].result;
  assert.equal(receipt.initialCents,'110000');assert.equal(receipt.postingAuthorized,false);
  assert.deepEqual((await authorize(tx,n.finance_id,current.p,current.x)).rows[0].result,receipt);
  await tx.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=$1",[gate]);
  await tx.query('COMMIT');
  assert.equal(await count(),before);
  const floor=async()=> (await owner.query('SELECT public.listing_retention_remaining($1)::text n',[n.escrow_id])).rows[0].n;
  assert.equal(await floor(),'110000');
  const expected={state:'recorded',commandId:intent.diagnosticId,outcome:receipt,executionAuthorized:false};
  const committed=await snapshot(owner);
  assert.deepEqual(await recoverRetentionAuthorization(owner,intent),expected);
  assert.deepEqual(await recoverRetentionAuthorization(owner,{...intent,reason:' '+intent.reason+' '}),expected);
  assert.deepEqual(await recoverRetentionAuthorization(owner,{...intent,actorId:n.operations_id}),absent);
  assert.deepEqual(await recoverRetentionAuthorization(owner,{...intent,diagnosticId:randomUUID()}),absent);
  await assert.rejects(recoverRetentionAuthorization(owner,{...intent,candidateHash:'0'.repeat(64)}),/outcome evidence conflict/);
  await assert.rejects(recoverRetentionAuthorization(owner,{...intent,reason:'Other authorization'}),/outcome evidence conflict/);
  await assert.rejects(recoverRetentionAuthorization(runtime,intent),/permission denied/i);
  assert.deepEqual(await snapshot(owner),committed);
  const external=(await owner.query("SELECT id FROM public.ledger_accounts WHERE code='external:clearing'")).rows[0].id;
  // Existing ledger_post cannot spend the retained cash through an unrelated journal.
  const key='retention-negative:'+randomUUID();
  await assert.rejects(owner.query("SELECT public.ledger_post('synthetic_test_debit',$1,$2::jsonb)",[key,JSON.stringify([{account_id:n.escrow_id,amount_cents:'-1'},{account_id:external,amount_cents:'1'}])]),/listing expense retention floor violated/);
  assert.equal(await floor(),'110000');assert.equal(await count(),before);
  await assert.rejects(runtime.query('SELECT * FROM public.listing_expense_retention_commitments LIMIT 1'),/permission denied/i);
  await assert.rejects(authorize(runtime,n.finance_id,current.p,current.x),/permission denied/i);
  // A real supplier expense payment reduces the original protected liability,
  // not the recognized cost, with its original immutable payment journal.
  await tx.query('BEGIN');
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key IN ('finance.internal_funding_enabled','finance.expense_payments_enabled','finance.treasury_funding_enabled','finance.treasury_overrun_enabled')");
  const e=(await tx.query('SELECT version FROM public.shipment_expenses WHERE id=$1',[n.first_expense])).rows[0];
  const paid=(await tx.query("SELECT public.expense_decide($1,$2,$3,'pay','Disposable supplier payment','retention-payment') result",[n.finance_id,n.first_expense,e.version])).rows[0].result;
  assert.equal(paid.status,'closed');
  await tx.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key IN ('finance.internal_funding_enabled','finance.expense_payments_enabled','finance.treasury_funding_enabled','finance.treasury_overrun_enabled')");
  await tx.query('COMMIT');
  assert.equal(await floor(),'0');assert.equal(await count(),(BigInt(before)+1n).toString());
  assert.equal((await owner.query('SELECT balance_cents::text n FROM public.ledger_balances WHERE account_id=$1',[n.escrow_id])).rows[0].n,'0');
  assert.equal((await owner.query('SELECT actual_amount_cents::text n FROM public.shipment_expenses WHERE id=$1',[n.first_expense])).rows[0].n,'110000');
  const afterPayment=await snapshot(owner);
  assert.deepEqual(await recoverRetentionAuthorization(owner,intent),expected);
  await tx.query('BEGIN');
  await tx.query("UPDATE public.users SET status='suspended' WHERE id=$1",[n.finance_id]);
  assert.deepEqual(await recoverRetentionAuthorization(tx,intent),absent);
  await tx.query('ROLLBACK');
  assert.deepEqual(await recoverRetentionAuthorization(owner,intent),expected);
  assert.deepEqual(await snapshot(owner),afterPayment);
  assert.equal((await owner.query('SELECT value FROM public.system_settings WHERE key=$1',[gate])).rows[0].value,false);
  await assert.rejects(owner.query('DELETE FROM public.listing_expense_retention_commitments WHERE listing_id=$1',[n.listing_id]));
 }finally{
  await tx.query('ROLLBACK').catch(()=>{});tx.release();
  await owner.query('DROP TABLE IF EXISTS public.ci_v11_retention_fixture');
  await runtime.end();await owner.end();
 }
});
