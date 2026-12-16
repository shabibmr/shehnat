import {test} from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {randomUUID} from 'node:crypto';
import {recoverReserveTransferExecution} from '../dist/financial-command-recovery.js';
const db=process.env.DATABASE_URL,restricted=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
test('PostgreSQL owner-authorized Reserve transfer domain contention, conservation and immutable replay',{skip:!db||!restricted},async()=>{
 const address=new URL(db);assert.ok(['localhost','127.0.0.1','[::1]'].includes(address.hostname));assert.ok(['/shehnat_ci','/adm006_validation'].includes(address.pathname));
 const owner=new Pool({connectionString:db}),runtime=new Pool({connectionString:restricted});
 const tx=await owner.connect(),race=await owner.connect();
 const gateKeys=['finance.v11_reserve_transfer_enabled','finance.internal_funding_enabled'];
 const settings=async()=>(await owner.query('SELECT key,value FROM public.system_settings WHERE key=ANY($1) ORDER BY key',[gateKeys])).rows;
 let originalSettings;
 const busy=e=>e.code==='55P03';
 const rollback=async client=>client.query('ROLLBACK');
 const rejectIn=async(client,sql,args,predicate)=>{
  await client.query('SAVEPOINT reserve_rejection');
  try{await assert.rejects(client.query(sql,args),predicate)}
  finally{await client.query('ROLLBACK TO SAVEPOINT reserve_rejection');await client.query('RELEASE SAVEPOINT reserve_rejection')}
 };
 const proposal='SELECT public.propose_v11_reserve_transfer($1,$2,$3,$4) result';
 const execute='SELECT public.approve_execute_v11_reserve_transfer($1,$2,$3,$4) result';
 const counts=async(client=owner)=>(await client.query("SELECT (SELECT count(*) FROM public.settlement_v11_reserve_transfer_requests)::text requests,(SELECT count(*) FROM public.settlement_v11_reserve_transfer_executions)::text executions,(SELECT count(*) FROM public.ledger_transactions)::text journals,(SELECT count(*) FROM public.audit_logs)::text audit")).rows[0];
 try{
  originalSettings=await settings();assert.equal(originalSettings.length,2);assert.ok(originalSettings.every(x=>x.value===false));
  const staff=async role=>{
   const id=(await owner.query("INSERT INTO public.users(email,password_hash,account_type,status) VALUES($1,'test','staff','active') RETURNING id",['reserve-'+randomUUID()+'@example.invalid'])).rows[0].id;
   assert.equal((await owner.query('INSERT INTO public.user_roles(user_id,role_id) SELECT $1,id FROM public.roles WHERE code=$2 AND is_active',[id,role])).rowCount,1);
   return id;
  };
  const maker=await staff('finance'),checker=await staff('owner'),alternate=await staff('owner');
  const accounts=Object.fromEntries((await owner.query("SELECT kind,id FROM public.ledger_accounts WHERE code IN ('platform:reserve','platform:treasury','external:clearing')")).rows.map(x=>[x.kind,x.id]));
  assert.ok(accounts.reserve&&accounts.treasury&&accounts.external);
  const balance=async(client=owner)=>Object.fromEntries((await client.query('SELECT account_id,balance_cents::text cents FROM public.ledger_balances WHERE account_id=ANY($1::uuid[]) ORDER BY account_id',[[accounts.reserve,accounts.treasury,accounts.external]])).rows.map(x=>[x.account_id,x.cents]));
  // Explicit disposable opening-balance fixture, not a qualifying shareholder
  // recovery or Reserve income command. The transfer below is the genuine
  // authorized domain operation, with real persisted maker and owner roles.
  const opening=await balance();
  await owner.query('SELECT public.ledger_post($1,$2,$3::jsonb)',['synthetic_test_credit','reserve-transfer-fixture:'+randomUUID(),JSON.stringify([{account_id:accounts.external,amount_cents:'-1000'},{account_id:accounts.reserve,amount_cents:'1000'}])]);
  const funded=await balance();assert.equal(BigInt(funded[accounts.reserve])-BigInt(opening[accounts.reserve]),1000n);
  const baseline=await counts(),requestId=randomUUID(),otherId=randomUUID(),ownId=randomUUID();
  const args=[maker,requestId,'601','Disposable Reserve transfer proposal'];
  await assert.rejects(runtime.query(proposal,args),/permission denied/i);
  await assert.rejects(owner.query(proposal,[maker,randomUUID(),String(BigInt(funded[accounts.reserve])+1n),'Excess proposal']),e=>e.code==='23514');
  const p=(await owner.query(proposal,args)).rows[0].result;
  assert.deepEqual((await owner.query(proposal,args)).rows[0].result,p);
  assert.equal(p.sourceAccountId,accounts.reserve);assert.equal(p.destinationAccountId,accounts.treasury);assert.equal(p.amountCents,'601');assert.equal(p.postingAuthorized,false);assert.match(p.planHash,/^[0-9a-f]{64}$/);
  await assert.rejects(owner.query(proposal,[maker,requestId,'602',args[3]]),e=>e.code==='40001');
  const q=(await owner.query(proposal,[maker,otherId,funded[accounts.reserve],'Competing full-balance proposal'])).rows[0].result;
  const own=(await owner.query(proposal,[checker,ownId,'1','Owner is also maker'])).rows[0].result;
  const prepared=await counts();assert.equal(BigInt(prepared.requests)-BigInt(baseline.requests),3n);assert.equal(BigInt(prepared.audit)-BigInt(baseline.audit),3n);assert.equal(prepared.journals,baseline.journals);
  const execArgs=[checker,requestId,p.planHash,'Disposable independent owner approval'];
  const otherArgs=[alternate,otherId,q.planHash,'Competing owner approval'];
  const intent={actorId:checker,requestId,planHash:p.planHash,approvalReason:execArgs[3]};
  const absent={state:'unresolved',commandId:null,outcome:null,executionAuthorized:false};
  assert.deepEqual(await recoverReserveTransferExecution(owner,intent),absent);
  await assert.rejects(recoverReserveTransferExecution(runtime,intent),/permission denied/i);
  await assert.rejects(owner.query(execute,execArgs),e=>e.code==='55000');
  await assert.rejects(runtime.query(execute,execArgs),/permission denied/i);
  await owner.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=ANY($1)",[gateKeys]);
  await assert.rejects(owner.query(execute,[maker,...execArgs.slice(1)]),e=>e.code==='42501');
  await assert.rejects(owner.query(execute,[checker,ownId,own.planHash,'Self approval denied']),e=>e.code==='42501');
  await assert.rejects(owner.query(execute,[checker,requestId,'0'.repeat(64),execArgs[3]]),e=>e.code==='40001');
  for(const lock of [
   ["LOCK TABLE public.user_roles IN ROW EXCLUSIVE MODE",[]],
   ["LOCK TABLE public.ledger_entries IN SHARE ROW EXCLUSIVE MODE",[]],
   ["SELECT id FROM public.ledger_accounts WHERE id=$1 FOR UPDATE",[accounts.reserve]],
   ["SELECT pg_advisory_xact_lock(hashtextextended('reserve-transfer-v11:'||$1::text,0))",[requestId]]
  ]){
   await race.query('BEGIN');
   try{await race.query(lock[0],lock[1]);await assert.rejects(owner.query(execute,execArgs),busy)}
   finally{await rollback(race)}
   assert.deepEqual(await counts(),prepared);assert.deepEqual(await balance(),funded);
  }
  // After-journal execution-record fault: all financial and audit effects
  // are part of the same statement/transaction and must disappear.
  await tx.query('BEGIN');
  try{
   await tx.query("CREATE FUNCTION public.ci_v11_reserve_fault() RETURNS trigger LANGUAGE plpgsql AS $ci_reserve_fault$ BEGIN RAISE EXCEPTION 'disposable Reserve fault' USING ERRCODE='P0001'; END; $ci_reserve_fault$");
   await tx.query('CREATE TRIGGER zz_ci_v11_reserve_fault AFTER INSERT ON public.settlement_v11_reserve_transfer_executions FOR EACH ROW EXECUTE FUNCTION public.ci_v11_reserve_fault()');
   await rejectIn(tx,execute,execArgs,e=>e.code==='P0001'&&/disposable Reserve fault/.test(e.message));
   assert.deepEqual(await counts(tx),prepared);assert.deepEqual(await balance(tx),funded);
  }finally{await rollback(tx)}
  assert.deepEqual(await counts(),prepared);
  const verifyJournal=async(client,result)=>{
   const lines=(await client.query('SELECT account_id,amount_cents::text amount FROM public.ledger_entries WHERE transaction_id=$1 ORDER BY account_id',[result.journalId])).rows;
   assert.deepEqual(Object.fromEntries(lines.map(x=>[x.account_id,x.amount])),{[accounts.reserve]:'-601',[accounts.treasury]:'601'});
   const actual=await balance(client);
   assert.equal(BigInt(actual[accounts.reserve]),BigInt(funded[accounts.reserve])-601n);
   assert.equal(BigInt(actual[accounts.treasury]),BigInt(funded[accounts.treasury])+601n);
   assert.equal(actual[accounts.external],funded[accounts.external]);
  };
  await tx.query('BEGIN');await race.query('BEGIN');
  try{
   const x=(await tx.query(execute,execArgs)).rows[0].result;
   assert.equal(x.approvedBy,checker);assert.equal(x.executionRecorded,true);
   assert.deepEqual((await tx.query(execute,execArgs)).rows[0].result,x);
   await verifyJournal(tx,x);assert.deepEqual(await counts(),prepared);assert.deepEqual(await balance(),funded);
   assert.deepEqual(await recoverReserveTransferExecution(owner,intent),absent);
   await rejectIn(race,execute,execArgs,busy);
   await rejectIn(race,execute,otherArgs,busy);
   await tx.query('SET CONSTRAINTS ALL IMMEDIATE');
  }finally{await rollback(race);await rollback(tx)}
  assert.deepEqual(await counts(),prepared);assert.deepEqual(await balance(),funded);
  assert.deepEqual(await recoverReserveTransferExecution(owner,intent),absent);
  const x=(await owner.query(execute,execArgs)).rows[0].result;
  await verifyJournal(owner,x);
  assert.deepEqual((await owner.query(execute,execArgs)).rows[0].result,x);
  assert.deepEqual((await owner.query(proposal,args)).rows[0].result,p);
  const completed=await counts();for(const key of ['executions','journals','audit'])assert.equal(BigInt(completed[key])-BigInt(prepared[key]),1n);
  const recovered={state:'recorded',commandId:requestId,outcome:x,executionAuthorized:false};
  assert.deepEqual(await recoverReserveTransferExecution(owner,intent),recovered);
  assert.deepEqual(await recoverReserveTransferExecution(owner,{...intent,approvalReason:' '+intent.approvalReason+' '}),recovered);
  assert.deepEqual(await recoverReserveTransferExecution(owner,{...intent,actorId:alternate}),absent);
  assert.deepEqual(await recoverReserveTransferExecution(owner,{...intent,actorId:maker}),absent);
  assert.deepEqual(await recoverReserveTransferExecution(owner,{...intent,requestId:randomUUID()}),absent);
  await assert.rejects(recoverReserveTransferExecution(owner,{...intent,planHash:'0'.repeat(64)}),/outcome evidence conflict/);
  await assert.rejects(recoverReserveTransferExecution(owner,{...intent,approvalReason:'Conflicting approval'}),/outcome evidence conflict/);
  await assert.rejects(recoverReserveTransferExecution(owner,{...intent,planHash:'invalid'}),/invalid Reserve transfer outcome identity/);
  await assert.rejects(recoverReserveTransferExecution(runtime,intent),/permission denied/i);
  assert.deepEqual(await counts(),completed);
  assert.equal(completed.requests,prepared.requests);
  await assert.rejects(owner.query(execute,[alternate,...execArgs.slice(1)]),e=>e.code==='40001');
  await assert.rejects(owner.query(execute,[...execArgs.slice(0,3),'Conflicting approval']),e=>e.code==='40001');
  await assert.rejects(owner.query(execute,otherArgs),e=>e.code==='23514'&&/insufficient Reserve balance/.test(e.message));
  for(const [table,key] of [['settlement_v11_reserve_transfer_requests','id'],['settlement_v11_reserve_transfer_executions','request_id']]){
   await assert.rejects(runtime.query('SELECT * FROM public.'+table),/permission denied/i);
   await assert.rejects(owner.query('DELETE FROM public.'+table+' WHERE '+key+'=$1',[requestId]),/immutable|mutation/i);
  }
  // A raw ledger journal without the owner-authorized receipt cannot commit.
  await tx.query('BEGIN');
  try{
   const orphan=randomUUID();
   await tx.query('SELECT public.ledger_post($1,$2,$3::jsonb,$4,NULL,$5)',['reserve_transfer_v11','reserve-transfer-v11:'+orphan,JSON.stringify([{account_id:accounts.reserve,amount_cents:'-1'},{account_id:accounts.treasury,amount_cents:'1'}]),orphan,checker]);
   await assert.rejects(tx.query('SET CONSTRAINTS ALL IMMEDIATE'),e=>e.code==='23514'&&/requires execution receipt/.test(e.message));
  }finally{await rollback(tx)}
  assert.deepEqual(await counts(),completed);await verifyJournal(owner,x);
  // SHS-09: attempt the exact inverse via the generic ledger command.
  // The original transfer is funded and posted; this must fail specifically
  // at the deferred domain reversal guard, not at balance validation.
  const reversalKey='reserve-transfer-reversal-ci:'+randomUUID();
  const originalReceipt=(await owner.query('SELECT to_jsonb(e) receipt FROM public.settlement_v11_reserve_transfer_executions e WHERE request_id=$1',[requestId])).rows[0].receipt;
  await tx.query('BEGIN');
  try{
   await tx.query('SELECT public.ledger_post($1,$2,$3::jsonb,$4,NULL,$5,$6)',['generic_reversal',reversalKey,JSON.stringify([{account_id:accounts.reserve,amount_cents:'601'},{account_id:accounts.treasury,amount_cents:'-601'}]),requestId,checker,x.journalId]);
   await assert.rejects(tx.query('SET CONSTRAINTS ALL IMMEDIATE'),e=>e.code==='23514'&&/Reserve transfer reversal requires approved policy/.test(e.message));
  }finally{await rollback(tx)}
  assert.deepEqual(await counts(),completed);
  assert.deepEqual((await owner.query('SELECT to_jsonb(e) receipt FROM public.settlement_v11_reserve_transfer_executions e WHERE request_id=$1',[requestId])).rows[0].receipt,originalReceipt);
  assert.equal((await owner.query('SELECT id FROM public.ledger_transactions WHERE reverses_transaction_id=$1',[x.journalId])).rowCount,0);
  await verifyJournal(owner,x);
  await owner.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=ANY($1)",[gateKeys]);
  assert.deepEqual(await settings(),originalSettings);
  await assert.rejects(owner.query(execute,execArgs),e=>e.code==='55000');
  assert.deepEqual(await recoverReserveTransferExecution(owner,intent),recovered);
  // Historical evidence survives a closed execution gate, but current
  // authority is still required. The revocation here is disposable only.
  await tx.query('BEGIN');
  await tx.query("UPDATE public.users SET status='suspended' WHERE id=$1",[checker]);
  assert.deepEqual(await recoverReserveTransferExecution(tx,intent),absent);
  await tx.query('ROLLBACK');
  assert.deepEqual(await recoverReserveTransferExecution(owner,intent),recovered);
  assert.deepEqual(await counts(),completed);await verifyJournal(owner,x);
 }finally{
  await tx.query('ROLLBACK').catch(()=>{});await race.query('ROLLBACK').catch(()=>{});
  tx.release();race.release();
  if(originalSettings)for(const s of originalSettings)await owner.query('UPDATE public.system_settings SET value=$2::jsonb WHERE key=$1',[s.key,JSON.stringify(s.value)]);
  await runtime.end();await owner.end();
 }
});
