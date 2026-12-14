import {test} from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';import {randomUUID} from 'node:crypto';
const db=process.env.DATABASE_URL,restricted=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
test('PostgreSQL post-settlement recovery receipt gate and preserved legacy receipt source',{skip:!db||!restricted},async()=>{
 const owner=new Pool({connectionString:db}),runtime=new Pool({connectionString:restricted});
 try{
  const actor=(await owner.query("SELECT id FROM public.users WHERE (public.overrun_staff_capabilities(id)->>'finance')::boolean ORDER BY id LIMIT 1")).rows[0]?.id;
  const maker=(await owner.query("SELECT id FROM public.users WHERE (public.overrun_staff_capabilities(id)->>'operations')::boolean ORDER BY id LIMIT 1")).rows[0]?.id;
  assert.ok(actor&&maker);
  const req=randomUUID(),args=[maker,req,randomUUID(),randomUUID(),'101',new Date().toISOString(),'synthetic','synthetic',randomUUID(),'Disabled receipt'];
  const submit='SELECT public.submit_v11_recovery_receipt($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) result';
  const confirm='SELECT public.confirm_v11_recovery_receipt($1,$2,$3) result';
  const before=(await owner.query('SELECT count(*)::text n FROM public.ledger_transactions')).rows[0].n;
  // Earlier serial integration creates a real disposable shortfall receipt.
  // Negative gate/ACL cases must not mutate either existing or empty state.
  const tables=['settlement_v11_recovery_receipt_requests','settlement_v11_recovery_receipts','settlement_v11_recovery_receipt_identities'];
  const baseline=Object.fromEntries(await Promise.all(tables.map(async table=>[table,(await owner.query('SELECT count(*)::text n FROM public.'+table)).rows[0].n])));
  for(const row of (await owner.query('SELECT id FROM public.settlement_v11_recovery_receipts')).rows)
   assert.ok((await owner.query('SELECT public.v11_recovery_receipt_source($1) result',[row.id])).rows[0].result.journalId);

  assert.equal((await owner.query('SELECT public.v11_post_settlement_receipt_enabled() enabled')).rows[0].enabled,false);
  await assert.rejects(owner.query(submit,args),/post-settlement receipt disabled/);
  await assert.rejects(owner.query(confirm,[actor,req,'Disabled']),/post-settlement receipt disabled/);
  await assert.rejects(runtime.query(submit,args),/permission denied/i);
  await assert.rejects(runtime.query(confirm,[actor,req,'Denied']),/permission denied/i);
  const receipt=(await owner.query("SELECT r.id FROM public.shipment_sale_receipts r JOIN public.external_incoming_payment_claims c ON c.source_id=r.id AND c.source_kind='shipment_receipt' JOIN public.shipment_receipt_requests q ON q.posted_receipt_id=r.id ORDER BY r.id LIMIT 1")).rows[0];
  assert.ok(receipt);
  const legacy=(await owner.query('SELECT public.v11_legacy_recovery_receipt_source($1) result',[receipt.id])).rows[0].result;
  const current=(await owner.query('SELECT public.v11_recovery_receipt_source($1) result',[receipt.id])).rows[0].result;
  assert.deepEqual(current,legacy);
  await assert.rejects(owner.query('SELECT public.v11_recovery_receipt_source($1)',[req]),/verified recovery receipt required/);
  for(const table of ['settlement_v11_recovery_receipt_requests','settlement_v11_recovery_receipts','settlement_v11_recovery_receipt_identities']){
   await assert.rejects(runtime.query('SELECT * FROM public.'+table),/permission denied/i);
   await assert.rejects(owner.query('TRUNCATE public.'+table+' CASCADE'));
   assert.equal((await owner.query('SELECT count(*)::text n FROM public.'+table)).rows[0].n,baseline[table]);
  }
  assert.equal((await owner.query('SELECT count(*)::text n FROM public.ledger_transactions')).rows[0].n,before);
 }finally{await runtime.end();await owner.end()}
});
