import {test} from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';import {randomUUID} from 'node:crypto';
const db=process.env.DATABASE_URL,restricted=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
test('PostgreSQL late recovery exact wallet and Reserve destinations, independent approval and execution gates',{skip:!db||!restricted},async()=>{
 const address=new URL(db);assert.ok(['localhost','127.0.0.1','[::1]'].includes(address.hostname));assert.ok(['/shehnat_ci','/adm006_validation'].includes(address.pathname));
 const owner=new Pool({connectionString:db}),runtime=new Pool({connectionString:restricted});
 try{
  const wallet=(await owner.query("SELECT id,party_id FROM public.ledger_accounts WHERE kind='wallet' ORDER BY id LIMIT 1")).rows[0];
  const escrow=(await owner.query("SELECT id FROM public.ledger_accounts WHERE kind='escrow' ORDER BY id LIMIT 1")).rows[0];
  const reserve=(await owner.query("SELECT id FROM public.ledger_accounts WHERE kind='reserve'")).rows[0];
  const treasury=(await owner.query("SELECT id FROM public.ledger_accounts WHERE kind='treasury'")).rows[0];
  assert.ok(wallet&&escrow&&reserve&&treasury);
  const rows=[{id:randomUUID(),source:'investor',party_id:wallet.party_id,amount_cents:'6000'},{id:randomUUID(),source:'treasury',party_id:null,amount_cents:'4000'}];
  const calc=(await owner.query('SELECT public.calculate_v11_late_recovery($1::jsonb,101,7500,$2,NULL,0,40) result',[JSON.stringify(rows),wallet.party_id])).rows[0].result;
  const build='SELECT public.v11_late_recovery_lines($1::jsonb,$2) result';
  const lines=(await owner.query(build,[JSON.stringify(calc),escrow.id])).rows[0].result;
  assert.deepEqual(Object.fromEntries(lines.map(x=>[x.account_id,x.amount_cents])),{[wallet.id]:'91',[reserve.id]:'10',[escrow.id]:'-101'});
  const noShare=(await owner.query('SELECT public.calculate_v11_late_recovery($1::jsonb,101,NULL,NULL,NULL,NULL,NULL) result',[JSON.stringify(rows)])).rows[0].result;
  const plain=(await owner.query(build,[JSON.stringify(noShare),escrow.id])).rows[0].result;
  assert.deepEqual(Object.fromEntries(plain.map(x=>[x.account_id,x.amount_cents])),{[wallet.id]:'61',[treasury.id]:'40',[escrow.id]:'-101'});
  await assert.rejects(owner.query(build,[JSON.stringify({...calc,fee:'1'}),escrow.id]),/invalid recovery distribution input/);
  const missing=structuredClone(noShare);missing.allocations.find(a=>a.source==='investor').partyId=randomUUID();
  await assert.rejects(owner.query(build,[JSON.stringify(missing),escrow.id]),/missing recovery destination/);
  // Reserve account-level concurrency only: there is no specialized
  // posted shortfall source or owner-approved Reserve transfer command yet.
  // Probe real ledger locking in a rollback-only disposable transaction.
  // Do not represent synthetic credit as a recovery or Reserve transfer.
  const external=(await owner.query("SELECT id FROM public.ledger_accounts WHERE code='external:clearing' AND kind='external'")).rows[0];
  assert.ok(external);
  const balances=async client=>(await client.query('SELECT account_id,balance_cents::text cents FROM public.ledger_balances WHERE account_id=ANY($1) ORDER BY account_id',[[external.id,reserve.id]])).rows;
  const counts=async client=>(await client.query('SELECT (SELECT count(*) FROM public.ledger_transactions)::text journals,(SELECT count(*) FROM public.ledger_entries)::text entries,(SELECT count(*) FROM public.settlement_v11_late_recovery_executions)::text executions,(SELECT count(*) FROM public.audit_logs)::text audit')).rows[0];
  const originalBalances=await balances(owner),originalCounts=await counts(owner);
  assert.equal(originalBalances.length,2);
  const blocker=await owner.connect(),poster=await owner.connect();
  const credit='SELECT public.ledger_post($1,$2,$3::jsonb) id';
  const creditArgs=['synthetic_test_credit','reserve-lock-probe:'+randomUUID(),JSON.stringify([{account_id:external.id,amount_cents:'-1'},{account_id:reserve.id,amount_cents:'1'}])];
  try{
   await blocker.query('BEGIN');await blocker.query('SELECT id FROM public.ledger_accounts WHERE id=$1 FOR UPDATE',[reserve.id]);
   await poster.query('BEGIN');await poster.query("SET LOCAL lock_timeout='250ms'");
   await assert.rejects(poster.query(credit,creditArgs),e=>e.code==='55P03');
   await poster.query('ROLLBACK');
   assert.deepEqual(await balances(owner),originalBalances);assert.deepEqual(await counts(owner),originalCounts);
   await blocker.query('ROLLBACK');
   await poster.query('BEGIN');await poster.query("SET LOCAL statement_timeout='5s'");
   const journal=(await poster.query(credit,creditArgs)).rows[0].id;assert.ok(journal);
   const after=Object.fromEntries((await balances(poster)).map(x=>[x.account_id,x.cents]));
   const original=Object.fromEntries(originalBalances.map(x=>[x.account_id,x.cents]));
   assert.equal(after[reserve.id],String(BigInt(original[reserve.id])+1n));
   assert.equal(after[external.id],String(BigInt(original[external.id])-1n));
   assert.deepEqual((await poster.query(credit,creditArgs)).rows[0].id,journal);
   // The actual journal holds Reserve exclusion against a second writer.
   await blocker.query('BEGIN');
   await assert.rejects(blocker.query('SELECT id FROM public.ledger_accounts WHERE id=$1 FOR UPDATE NOWAIT',[reserve.id]),e=>e.code==='55P03');
   await blocker.query('ROLLBACK');
   assert.deepEqual(await balances(owner),originalBalances);assert.deepEqual(await counts(owner),originalCounts);
   await poster.query('SET CONSTRAINTS ALL IMMEDIATE');await poster.query('ROLLBACK');
   await blocker.query('BEGIN');await blocker.query('SELECT id FROM public.ledger_accounts WHERE id=$1 FOR UPDATE NOWAIT',[reserve.id]);await blocker.query('ROLLBACK');
   assert.deepEqual(await balances(owner),originalBalances);assert.deepEqual(await counts(owner),originalCounts);
  }finally{await poster.query('ROLLBACK').catch(()=>{});await blocker.query('ROLLBACK').catch(()=>{});poster.release();blocker.release()}
  const actor=(await owner.query("SELECT id FROM public.users WHERE (public.overrun_staff_capabilities(id)->>'finance')::boolean ORDER BY id LIMIT 1")).rows[0]?.id;
  assert.ok(actor);
  const args=[actor,randomUUID(),'a'.repeat(64)];
  const approve='SELECT public.approve_v11_late_recovery($1,$2,$3,$4,$5) result';
  const execute='SELECT public.execute_v11_late_recovery($1,$2,$3) result';
  const before=(await owner.query('SELECT count(*)::text n FROM public.ledger_transactions')).rows[0].n;
  for(const gate of ['finance.v11_late_recovery_approval_enabled','finance.v11_late_recovery_execution_enabled']){
   assert.equal((await owner.query('SELECT public.v11_late_recovery_gate($1) enabled',[gate])).rows[0].enabled,false);
  }
  await assert.rejects(owner.query(approve,[...args,true,'Disposable disabled approval']),/late recovery approval disabled/);
  await assert.rejects(owner.query(execute,args),/late recovery execution disabled/);
  await assert.rejects(runtime.query(approve,[...args,true,'Denied']),/permission denied/i);
  await assert.rejects(runtime.query(execute,args),/permission denied/i);
  await assert.rejects(runtime.query(build,[JSON.stringify(calc),escrow.id]),/permission denied/i);
  for(const table of ['settlement_v11_late_recovery_approvals','settlement_v11_late_recovery_executions']){
   const initial=(await owner.query('SELECT count(*)::text n FROM public.'+table)).rows[0].n;
   await assert.rejects(runtime.query('SELECT * FROM public.'+table),/permission denied/i);
   await assert.rejects(owner.query('TRUNCATE public.'+table+' CASCADE'));
   assert.equal((await owner.query('SELECT count(*)::text n FROM public.'+table)).rows[0].n,initial);
  }
  assert.equal((await owner.query('SELECT count(*)::text n FROM public.ledger_transactions')).rows[0].n,before);
 }finally{await runtime.end();await owner.end()}
});
