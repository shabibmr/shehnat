import {test} from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {randomUUID} from 'node:crypto';
import {assertRestrictedRuntime,tx} from '../dist/db.js';
import {validateBankingReceipt} from '../dist/bank-accounts.js';

const db=process.env.DATABASE_URL, restricted=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
test('214 restricted withdrawal fence: immutable exact identity, both command races, rollback and no financial effects',{skip:!db||!restricted},async()=>{
 const url=new URL(db), rt=new URL(restricted);
 assert.equal(process.env.GITHUB_ACTIONS,'true');
 assert.equal(url.hostname,'127.0.0.1');assert.equal(rt.hostname,url.hostname);
 assert.equal(url.port,process.env.CI_PG_PORT);assert.equal(rt.port,url.port);
 assert.equal(rt.pathname,url.pathname);assert.ok(['/shehnat_ci','/adm006_validation'].includes(url.pathname));
 const owner=new Pool({connectionString:db}), runtime=new Pool({connectionString:restricted});
 let a,b,opened=false;
 const fenced={state:'fenced',executionAuthorized:false,receipt:null};
 const unresolved={state:'unresolved',executionAuthorized:false,receipt:null};
 const fence='SELECT public.investor_withdrawal_fence($1,$2,$3,$4,$5) result';
 const reviewed='SELECT public.investor_withdrawal_reviewed($1,$2,$3,$4,$5) result';
 const legacy='SELECT public.withdrawal_request($1,$2,$3,$4) result';
 const outcome='SELECT public.investor_withdrawal_outcome($1,$2,$3,$4,$5) result';
 const exec=async(c,sql,args)=>(await c.query(sql,args)).rows[0].result;
 const rejects=(promise,code)=>assert.rejects(promise,e=>e.code===code);
 try{
  await assertRestrictedRuntime(runtime);
  assert.equal((await owner.query("SELECT value FROM system_settings WHERE key='finance.withdrawal_requests_enabled'")).rows[0].value,false);
  const country=(await owner.query("SELECT id FROM countries WHERE iso2='IN'")).rows[0].id;
  const user=async kind=>(await owner.query("INSERT INTO users(email,password_hash,account_type,status) VALUES($1,'test',$2,'active') RETURNING id",[randomUUID()+'@example.invalid',kind])).rows[0].id;
  const staff=await user('staff'), actor=await user('customer'), other=await user('customer');
  const party=async u=>(await owner.query("INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at) VALUES($1,$2,'Synthetic','Fence','1990-01-01',$3,$3,'active','approved',now()) RETURNING id",[u,randomUUID().slice(0,30),country])).rows[0].id;
  const p=await party(actor), q=await party(other);
  await owner.query("INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES($1,'investor','active',$2,now())",[p,staff]);
  const bank=async partyId=>(await owner.query("INSERT INTO party_bank_accounts(party_id,bank_name,bank_country_id,account_holder_name,account_number_encrypted,account_fingerprint,encryption_key_id,verification_status,verified_by,verified_at) VALUES($1,'Synthetic Bank',$2,'Synthetic',decode('abcd','hex'),$3,'test','verified',$4,now()) RETURNING id",[partyId,country,randomUUID(),staff])).rows[0].id;
  const own=await bank(p), foreign=await bank(q), stale=await bank(p);
  await owner.query('UPDATE party_bank_accounts SET is_active=false WHERE id=$1',[stale]);
  const wallet=(await owner.query("SELECT ensure_party_wallet($1) id",[p])).rows[0].id;
  const external=(await owner.query("SELECT id FROM ledger_accounts WHERE code='external:clearing'")).rows[0].id;
  await owner.query("SELECT ledger_post('synthetic_test_credit','test:'||uuidv7(),jsonb_build_array(jsonb_build_object('account_id',$1::uuid,'amount_cents','-1000'),jsonb_build_object('account_id',$2::uuid,'amount_cents','1000')))",[external,wallet]);
  const args=(key,changes={})=>[changes.actor??actor,changes.bank??own,changes.version??1,changes.amount??'100',key];
  const legacyArgs=x=>[x[0],x[1],x[3],x[4]];
  const state=async()=>(await owner.query(`SELECT
    (SELECT balance_cents::text FROM ledger_balances WHERE account_id=$1) balance,
    (SELECT count(*)::int FROM withdrawals WHERE party_id=$2) withdrawals,
    (SELECT count(*)::int FROM fund_holds WHERE party_id=$2) holds,
    (SELECT count(*)::int FROM ledger_transactions) journals,
    (SELECT count(*)::int FROM ledger_entries) entries,
    (SELECT count(*)::int FROM notifications) notifications,
    (SELECT count(*)::int FROM outbox_events) outbox,
    (SELECT count(*)::int FROM audit_logs) audit`,[wallet,p])).rows[0];
  const count=async key=>(await owner.query("SELECT (SELECT count(*)::int FROM withdrawal_command_fences WHERE actor_id=$1 AND request_key=$2) fences,(SELECT count(*)::int FROM withdrawals WHERE requested_by=$1 AND request_key=$2) withdrawals",[actor,key])).rows[0];
  const initial=await state();
  // Actual restricted login and effective ACL, not only grant declarations.
  const acl=(await runtime.query(`SELECT c.relrowsecurity,
    has_table_privilege(current_user,c.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER') raw,
    has_any_column_privilege(current_user,c.oid,'SELECT,INSERT,UPDATE,REFERENCES') columns,
    has_function_privilege(current_user,f.oid,'EXECUTE') execute,
    f.prosecdef, f.proconfig,
    f.proowner=c.relowner same_owner
   FROM pg_class c CROSS JOIN pg_proc f
   WHERE c.oid='public.withdrawal_command_fences'::regclass
   AND f.oid='public.investor_withdrawal_fence(uuid,uuid,integer,bigint,text)'::regprocedure`)).rows[0];
  assert.equal(acl.relrowsecurity,true);assert.equal(acl.raw,false);assert.equal(acl.columns,false);
  assert.equal(acl.execute,true);assert.equal(acl.prosecdef,true);assert.equal(acl.same_owner,true);
  assert.deepEqual(acl.proconfig,['search_path=pg_catalog, public, pg_temp']);
  const grants=(await owner.query(`SELECT coalesce(r.rolname,'PUBLIC') role FROM pg_proc f
   CROSS JOIN LATERAL aclexplode(coalesce(f.proacl,acldefault('f',f.proowner))) x
   LEFT JOIN pg_roles r ON r.oid=x.grantee
   WHERE f.oid='public.investor_withdrawal_fence(uuid,uuid,integer,bigint,text)'::regprocedure
    AND x.grantee<>f.proowner AND x.privilege_type='EXECUTE'`)).rows;
  assert.deepEqual(grants,[{role:'shehnat_api_trade'}]);
  await rejects(runtime.query('SELECT * FROM withdrawal_command_fences'),'42501');
  await rejects(runtime.query('INSERT INTO withdrawal_command_fences(actor_id,request_key,party_id,bank_account_id,bank_version,amount_cents) VALUES($1,$2,$3,$4,1,100)',[actor,'raw',p,own]),'42501');
  await rejects(runtime.query('UPDATE withdrawal_command_fences SET amount_cents=1'),'42501');
  await rejects(runtime.query('DELETE FROM withdrawal_command_fences'),'42501');
  await rejects(runtime.query('TRUNCATE withdrawal_command_fences'),'42501');
  const key=randomUUID(), exact=args(key);
  assert.deepEqual(await exec(runtime,outcome,exact),unresolved);
  assert.deepEqual(await exec(runtime,fence,exact),fenced); // internal candidate, gates stay off
  assert.deepEqual(await exec(runtime,fence,exact),fenced);
  assert.deepEqual(await exec(runtime,outcome,exact),unresolved); // 190 unchanged
  for(const change of [{bank:foreign},{version:2},{amount:'101'}])await rejects(exec(runtime,fence,args(key,change)),'40001');
  await rejects(exec(runtime,fence,args(key,{actor:other})),'42501');
  await rejects(exec(runtime,fence,args(randomUUID(),{actor:staff})),'42501');
  await rejects(exec(runtime,fence,args(randomUUID(),{bank:foreign})),'42501');
  await rejects(exec(runtime,fence,args(randomUUID(),{version:0})),'22023');
  await rejects(exec(runtime,fence,args(randomUUID(),{amount:'0'})),'22023');
  await rejects(exec(runtime,fence,args('invalid key')),'22023');
  const staleArgs=args(randomUUID(),{bank:stale,version:99});
  assert.deepEqual(await exec(runtime,fence,staleArgs),fenced);
  await rejects(exec(runtime,reviewed,exact),'40001');
  await rejects(exec(runtime,legacy,legacyArgs(exact)),'40001');
  await rejects(owner.query('UPDATE withdrawal_command_fences SET amount_cents=101 WHERE actor_id=$1 AND request_key=$2',[actor,key]),'P0001');
  await rejects(owner.query('DELETE FROM withdrawal_command_fences WHERE actor_id=$1 AND request_key=$2',[actor,key]),'P0001');
  await rejects(owner.query('TRUNCATE withdrawal_command_fences'),'P0001');
  await owner.query("UPDATE users SET status='suspended' WHERE id=$1",[actor]);
  await rejects(exec(runtime,fence,exact),'42501');
  await owner.query("UPDATE users SET status='active' WHERE id=$1",[actor]);
  await owner.query("UPDATE parties SET status='suspended' WHERE id=$1",[p]);
  await rejects(exec(runtime,fence,args(randomUUID())),'42501');
  await owner.query("UPDATE parties SET status='active' WHERE id=$1",[p]);
  assert.deepEqual(await state(),initial);
  assert.deepEqual(await count(key),{fences:1,withdrawals:0});
  a=await runtime.connect();b=await runtime.connect();
  const rollback=async c=>c.query('ROLLBACK').catch(()=>{});
  // Forbid a stale REPEATABLE READ snapshot from bypassing the shared party lock.
  for(const [sql,params] of [[fence,args(randomUUID())],[reviewed,exact],[legacy,legacyArgs(exact)]]){
   await a.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
   try{await rejects(exec(a,sql,params),'25001')}finally{await rollback(a)}
  }
  const rolled=args(randomUUID());
  await a.query('BEGIN');assert.deepEqual(await exec(a,fence,rolled),fenced);await a.query('ROLLBACK');
  assert.deepEqual(await count(rolled[4]),{fences:0,withdrawals:0});
  assert.deepEqual(await state(),initial);
  await owner.query("UPDATE system_settings SET value='true'::jsonb WHERE key='finance.withdrawal_requests_enabled'");opened=true;
  const waitForBlock=async(blocker,waiter)=>{
   const first=(await blocker.query('SELECT pg_backend_pid() pid')).rows[0].pid;
   const until=Date.now()+5000;
   while(Date.now()<until){
    const blocked=(await owner.query('SELECT $1::int=ANY(pg_blocking_pids($2)) blocked',[first,waiter])).rows[0].blocked;
    if(blocked)return;
    await new Promise(resolve=>setTimeout(resolve,10));
   }
   assert.fail('second transaction did not wait on first party lock');
  };
  // A01 review 7712131851: test real user-row contention in both orders.
  // The owner connection models IAM's user-row update; the fence uses the
  // actual restricted trade login. No IAM policy or SQL signature changes.
  const suspensionRace=async(fenceFirst,commitFirst)=>{
   const x=args(randomUUID()),before=await state();
   const iam=await owner.connect();
   let pending;
   try{
    await iam.query('BEGIN');await iam.query("SET LOCAL statement_timeout='10s'");
    await a.query('BEGIN');await a.query("SET LOCAL statement_timeout='10s'");
    if(!fenceFirst){
     await iam.query("UPDATE users SET status='suspended' WHERE id=$1",[actor]);
     await rejects(exec(a,fence,x),'55P03');
     await rollback(a);
     assert.deepEqual(await count(x[4]),{fences:0,withdrawals:0});
     await iam.query(commitFirst?'COMMIT':'ROLLBACK');
     if(commitFirst){
      await rejects(exec(runtime,fence,x),'42501');
      assert.deepEqual(await count(x[4]),{fences:0,withdrawals:0});
      await owner.query("UPDATE users SET status='active' WHERE id=$1",[actor]);
     }
     assert.deepEqual(await exec(runtime,fence,x),fenced);
    }else{
     assert.deepEqual(await exec(a,fence,x),fenced);
     const pid=(await iam.query('SELECT pg_backend_pid() pid')).rows[0].pid;
     pending=iam.query("UPDATE users SET status='suspended' WHERE id=$1",[actor]).then(value=>({value}),error=>({error}));
     await waitForBlock(a,pid);
     assert.deepEqual(await count(x[4]),{fences:0,withdrawals:0});
     await a.query(commitFirst?'COMMIT':'ROLLBACK');
     const result=await pending;
     assert.ifError(result.error);
     await iam.query('COMMIT');
     assert.deepEqual(await count(x[4]),{fences:commitFirst?1:0,withdrawals:0});
     await rejects(exec(runtime,fence,x),'42501');
     await owner.query("UPDATE users SET status='active' WHERE id=$1",[actor]);
     assert.deepEqual(await exec(runtime,fence,x),fenced);
    }
    assert.deepEqual(await count(x[4]),{fences:1,withdrawals:0});
    assert.deepEqual(await exec(runtime,fence,x),fenced);
    assert.deepEqual(await state(),before);
   }finally{
    await rollback(a);
    if(pending)await pending;
    await rollback(iam);iam.release();
    await owner.query("UPDATE users SET status='active' WHERE id=$1",[actor]);
   }
  };
  // Keep financial switches off for the suspension/fence cases.
  await owner.query("UPDATE system_settings SET value='false'::jsonb WHERE key='finance.withdrawal_requests_enabled'");opened=false;
  for(const fenceFirst of [false,true])for(const commitFirst of [false,true])await suspensionRace(fenceFirst,commitFirst);
  await owner.query("UPDATE system_settings SET value='true'::jsonb WHERE key='finance.withdrawal_requests_enabled'");opened=true;
  const race=async(command,fenceFirst,rollbackFirst=false)=>{
   const x=args(randomUUID()),before=await state();
   const params=command===legacy?legacyArgs(x):x;
   const pid=(await b.query('SELECT pg_backend_pid() pid')).rows[0].pid;
   await a.query('BEGIN');await a.query("SET LOCAL statement_timeout='10s'");
   await b.query('BEGIN');await b.query("SET LOCAL statement_timeout='10s'");
   let pending;
   try{
    const first=await exec(a,fenceFirst?fence:command,fenceFirst?x:params);
    pending=exec(b,fenceFirst?command:fence,fenceFirst?params:x).then(value=>({value}),error=>({error}));
    await waitForBlock(a,pid);
    await a.query(rollbackFirst?'ROLLBACK':'COMMIT');
    const second=await pending;
    if(fenceFirst&&!rollbackFirst){
     assert.deepEqual(first,fenced);assert.equal(second.error?.code,'40001');await b.query('ROLLBACK');
     assert.deepEqual(await count(x[4]),{fences:1,withdrawals:0});
     assert.deepEqual(await state(),before);
    }else if(!fenceFirst&&rollbackFirst){
     assert.deepEqual(second.value,fenced);await b.query('COMMIT');
     assert.deepEqual(await count(x[4]),{fences:1,withdrawals:0});assert.deepEqual(await state(),before);
    }else{
     assert.ok(!second.error,second.error?.message);
     const receipt=fenceFirst?second.value:first;
     if(!fenceFirst)assert.deepEqual(second.value,{state:'recorded',executionAuthorized:false,receipt:{id:receipt.id,status:receipt.status,version:receipt.version}});
     await b.query('COMMIT');
     assert.deepEqual(await count(x[4]),{fences:0,withdrawals:1});
     const after=await state();assert.equal(after.balance,String(BigInt(before.balance)-100n));
     assert.equal(after.withdrawals,before.withdrawals+1);assert.equal(after.holds,before.holds+1);
     assert.equal(after.journals,before.journals+1);assert.equal(after.entries,before.entries+2);
     const replayBefore=await state();
     assert.deepEqual(await exec(runtime,fence,x),{state:'recorded',executionAuthorized:false,receipt:{id:receipt.id,status:receipt.status,version:receipt.version}});
     assert.deepEqual(await state(),replayBefore);
     return {x,receipt};
    }
   }finally{await rollback(a);if(pending)await pending;await rollback(b)}
  };
  for(const command of [reviewed,legacy]){
   await race(command,true);await race(command,false);await race(command,true,true);await race(command,false,true);
  }
  const beforeMalformed=await state();
  await assert.rejects(tx(runtime,async c=>{
   const receipt=await exec(c,reviewed,rolled);
   assert.equal(receipt.replayed,false);
   return validateBankingReceipt({...receipt,id:randomUUID()},['pending'],receipt.id);
  }));
  assert.deepEqual(await state(),beforeMalformed);
  assert.deepEqual(await count(rolled[4]),{fences:0,withdrawals:0});
  const recorded=await exec(runtime,reviewed,rolled);
  assert.equal(recorded.replayed,false);
  await owner.query("UPDATE system_settings SET value='false'::jsonb WHERE key='finance.withdrawal_requests_enabled'");opened=false;
  const after=await state();
  assert.deepEqual(await exec(runtime,fence,rolled),{state:'recorded',executionAuthorized:false,receipt:{id:recorded.id,status:recorded.status,version:recorded.version}});
  assert.deepEqual(await exec(runtime,fence,exact),fenced);
  await rejects(exec(runtime,fence,args(rolled[4],{amount:'101'})),'40001');
  await rejects(exec(runtime,reviewed,exact),'40001');await rejects(exec(runtime,legacy,legacyArgs(exact)),'40001');
  assert.deepEqual(await state(),after);assert.equal(after.balance,'500');assert.equal(after.withdrawals,5);assert.equal(after.holds,5);
 }finally{
  if(a){await a.query('ROLLBACK').catch(()=>{});a.release()}
  if(b){await b.query('ROLLBACK').catch(()=>{});b.release()}
  try{if(opened)await owner.query("UPDATE system_settings SET value='false'::jsonb WHERE key='finance.withdrawal_requests_enabled'")}
  finally{await runtime.end();await owner.end()}
 }
});
