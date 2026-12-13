import {test} from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';import {randomUUID} from 'node:crypto';
const db=process.env.DATABASE_URL,restricted=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
test('PostgreSQL v1.1 recoverable recognition gate, operator-only typed command and restricted denial',{skip:!db||!restricted},async()=>{
 const owner=new Pool({connectionString:db}),runtime=new Pool({connectionString:restricted});
 const approve='SELECT public.approve_settlement_v11_recoverable($1,$2,$3,$4,$5) result';
 const read='SELECT public.read_settlement_v11_recoverable($1,$2) result';
 try{
  const actor=(await owner.query("SELECT id FROM public.users WHERE (public.overrun_staff_capabilities(id)->>'finance')::boolean ORDER BY id LIMIT 1")).rows[0]?.id;
  assert.ok(actor);
  const args=[actor,randomUUID(),'a'.repeat(64),randomUUID(),'Disposable disabled recognition'];
  const before=(await owner.query('SELECT count(*)::text n FROM public.ledger_transactions')).rows[0].n;
  assert.equal((await owner.query('SELECT public.settlement_v11_recoverable_enabled() enabled')).rows[0].enabled,false);
  await assert.rejects(owner.query(approve,args),/correction recoverable recognition disabled/);
  await assert.rejects(owner.query(approve,[actor,args[1],'invalid',args[3],args[4]]),/invalid recoverable approval/);
  assert.deepEqual((await owner.query(read,args.slice(0,2))).rows[0].result,{adjustmentId:args[1],state:'not_recognized'});
  await assert.rejects(owner.query(approve,[randomUUID(),...args.slice(1)]));
  await assert.rejects(runtime.query(approve,args),/permission denied/i);
  await assert.rejects(runtime.query(read,args.slice(0,2)),/permission denied/i);
  await assert.rejects(runtime.query('SELECT * FROM public.settlement_v11_recoverables LIMIT 1'),/permission denied/i);
  await assert.rejects(runtime.query('DELETE FROM public.settlement_v11_recoverables'),/permission denied/i);
  await assert.rejects(owner.query('TRUNCATE public.settlement_v11_recoverables'));
  assert.equal((await owner.query('SELECT count(*)::text n FROM public.settlement_v11_recoverables')).rows[0].n,'0');
  assert.equal((await owner.query('SELECT count(*)::text n FROM public.ledger_transactions')).rows[0].n,before);
 }finally{await runtime.end();await owner.end()}
});
