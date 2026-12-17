import {test} from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {readFile} from 'node:fs/promises';
import {randomUUID} from 'node:crypto';

const db=process.env.DATABASE_URL,restricted=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;

// SHS-09: a direct generic reversal of a journal that belongs to a shareholder
// listing. The disposable source fixture is committed only after restoring its gates;
// each attempted reversal is isolated and rolled back.
test('A05 SHS-09 generic reversal of the shareholder Treasury stand-in journal',{skip:!db||!restricted},async()=>{
 for(const url of [db,restricted]){const address=new URL(url);assert.ok(['localhost','127.0.0.1','[::1]'].includes(address.hostname));assert.ok(['/shehnat_ci','/adm006_validation'].includes(address.pathname));}
 const owner=new Pool({connectionString:db}),restrictedPool=new Pool({connectionString:restricted}),tx=await owner.connect(),race=await owner.connect(),second=await owner.connect();
 const gates=['finance.shareholder_funding_enabled','finance.internal_funding_enabled','finance.treasury_funding_enabled','trade.shipment_execution_enabled','finance.sale_receipts_enabled','finance.treasury_overrun_enabled','finance.expense_payments_enabled'];
 try{
  const originalSettings=(await owner.query('SELECT key,value FROM public.system_settings WHERE key=ANY($1::text[]) ORDER BY key',[gates])).rows;
  assert.equal(originalSettings.length,gates.length);
  const template=await readFile(new URL('./fixtures/restricted-waiver.sql',import.meta.url),'utf8');
  const anchor="'{\"shareholderShareBps\":7500,\"waiverStandInBps\":2000}','test','approved'";
  assert.equal(template.split(anchor).length,2);
  const table='ci_a05_shareholder_reversal';
  let fixture=template.replaceAll('restricted_waiver_fixture',table)
   .replace(anchor,()=>"'{"+"\"shareholderShareBps\":7500,\"waiverStandInBps\":2000,\"policy\":\"SHEHNAT-FBR-001-v1.1\"}','SHEHNAT-FBR-001-v1.1','approved'");
  await owner.query(fixture);
  const f=(await owner.query('SELECT * FROM public.'+table)).rows[0];assert.ok(f);
  await assert.rejects(restrictedPool.query('SELECT public.check_v11_shareholder_stand_in_reversal()'),/permission denied/i);
  await tx.query('BEGIN');
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=ANY($1::text[])",[gates.slice(0,5)]);
  const approved=(await tx.query("SELECT public.listing_decide_review($1,$2,2,'approve',NULL) result",[f.checker_id,f.request_id])).rows[0].result;
  assert.equal(approved.listingStatus,'live');
  const j=(await tx.query("SELECT c.ledger_transaction_id id,c.id contribution FROM public.contributions c JOIN public.funding_requests q ON q.id=c.funding_request_id WHERE q.listing_id=$1 AND q.request_type='waiver_stand_in'",[f.listing_id])).rows;
  assert.equal(j.length,1,'go-live must record exactly one shareholder stand-in contribution');
  const jid=j[0].id;
  const orig=async()=>(await tx.query("SELECT t.id,t.kind,t.status,t.reference,(SELECT jsonb_agg(jsonb_build_object('a',e.account_id,'c',e.amount_cents::text) ORDER BY e.account_id) FROM public.ledger_entries e WHERE e.transaction_id=t.id) lines,(SELECT count(*) FROM public.ledger_transactions z WHERE z.reverses_transaction_id=t.id)::int reversals FROM public.ledger_transactions t WHERE t.id=$1",[jid])).rows[0];
  const before=await orig();
  assert.equal(before.kind,'listing_treasury_funding');assert.equal(before.reversals,0);
  // Commit only the disposable shareholder source fixture, with every gate
  // restored to its original value before commit. This makes the immutable
  // source visible to genuinely independent reversal contenders.
  for(const setting of originalSettings)await tx.query('UPDATE public.system_settings SET value=$2::jsonb WHERE key=$1',[setting.key,JSON.stringify(setting.value)]);
  await tx.query('COMMIT');
  await tx.query('BEGIN');
  const negated=before.lines.map(l=>({account_id:l.a,amount_cents:String(-BigInt(l.c))}));
  await tx.query('SAVEPOINT rev');
  let outcome;
  try{
   await tx.query("SELECT public.ledger_post('generic_reversal',$1,$2::jsonb,$3,NULL,$4,$5)",['shs09-reversal:'+randomUUID(),JSON.stringify(negated),before.reference,f.checker_id,jid]);
   await tx.query('SET CONSTRAINTS ALL IMMEDIATE');
   outcome='allowed';
  }catch(e){outcome='denied:'+e.code+':'+e.message;}
  await tx.query('ROLLBACK TO rev');
  await tx.query('RELEASE SAVEPOINT rev');
  // The original journal is never mutated, with or without the guard.
  assert.deepEqual(await orig(),before);
  // Required behaviour: a generic reversal of shareholder funding is refused at commit.
  assert.match(outcome,/^denied:23514:/,'generic reversal of the shareholder stand-in journal must be denied');
  await tx.query('ROLLBACK');
  // Two independent sessions must both fail closed against the same committed
  // immutable contribution identity; the deferred check takes no business locks.
  const rejectConcurrent=async(client,suffix)=>{
   await client.query('BEGIN');
   try{
    await client.query("SELECT public.ledger_post('generic_reversal',$1,$2::jsonb,$3,NULL,$4,$5)",['shs09-concurrent:'+suffix+':'+randomUUID(),JSON.stringify(negated),before.reference,f.checker_id,jid]);
    await assert.rejects(client.query('SET CONSTRAINTS ALL IMMEDIATE'),e=>e.code==='23514');
   }finally{await client.query('ROLLBACK').catch(()=>{});}
  };
  await Promise.all([rejectConcurrent(race,'a'),rejectConcurrent(second,'b')]);
  assert.deepEqual(await orig(),before);
  // A balanced, unrelated journal remains eligible for the existing generic
  // reversal path; this trigger is not a blanket ledger reversal prohibition.
  const control=await owner.connect();
  try{
   await control.query('BEGIN');
   const ordinaryKey='shs09-unrelated:'+randomUUID();
   const ordinaryLines=before.lines.map(l=>({account_id:l.a,amount_cents:l.c}));
   await control.query("SELECT public.ledger_post('ci_unrelated',$1,$2::jsonb,$3,NULL,$4,NULL)",[ordinaryKey,JSON.stringify(ordinaryLines),'unrelated test journal',f.checker_id]);
   const ordinary=(await control.query('SELECT id FROM public.ledger_transactions WHERE idempotency_key=$1',[ordinaryKey])).rows[0];
   assert.ok(ordinary?.id);
   const inverse=ordinaryLines.map(l=>({account_id:l.account_id,amount_cents:String(-BigInt(l.amount_cents))}));
   await control.query("SELECT public.ledger_post('generic_reversal',$1,$2::jsonb,$3,NULL,$4,$5)",['shs09-unrelated-reversal:'+randomUUID(),JSON.stringify(inverse),'unrelated test reversal',f.checker_id,ordinary.id]);
   await control.query('SET CONSTRAINTS ALL IMMEDIATE');
  }finally{await control.query('ROLLBACK').catch(()=>{});control.release();}

 }finally{await tx.query('ROLLBACK').catch(()=>{});tx.release();race.release();second.release();await restrictedPool.end();await owner.end();}
});
