import test from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {assertRestrictedRuntime} from '../dist/db.js';
const safe={direct_identity:true,safe_attributes:true,not_database_owner:true,not_schema_owner:true,not_object_owner:true,no_raw_posting:true,no_direct_financial_writes:true};
test('runtime guard rejects every unsafe privilege category',async()=>{
 await assertRestrictedRuntime({query:async()=>({rows:[safe]})});
 for(const k of Object.keys(safe))await assert.rejects(assertRestrictedRuntime({query:async()=>({rows:[{...safe,[k]:false}]})}),new RegExp(k));
 await assert.rejects(assertRestrictedRuntime({query:async()=>({rows:[]})}),/Unsafe database runtime identity/);
});
test('runtime guard rejects disposable migration-owner connection',{skip:!process.env.DATABASE_URL},async()=>{
 const pool=new Pool({connectionString:process.env.DATABASE_URL});
 try{await assert.rejects(assertRestrictedRuntime(pool),/Unsafe database runtime identity/)}finally{await pool.end()}
});

test('runtime guard preserves the union of configuration, shipment evidence and withdrawal fence protected relations',async()=>{
 let sql='';
 await assertRestrictedRuntime({query:async statement=>{sql=statement;return {rows:[safe]}}});
 for(const relation of ['withdrawal_payout_history','withdrawal_command_fences','settlement_v11_execution_receipts','settlement_v11_reserve_transfer_requests','settlement_v11_reserve_transfer_executions','configuration_rule_proposals','configuration_rule_reviews','configuration_template_draft_receipts','configuration_template_publications','shipment_step_evidence_uploads','shipment_expense_evidence_uploads'])assert.ok(sql.includes("'"+relation+"'"),'missing runtime protected relation '+relation);
 assert.match(sql,/has_table_privilege\(r\.oid,p\.oid,'INSERT,UPDATE,DELETE,TRUNCATE'\)/);
 assert.match(sql,/has_any_column_privilege\(r\.oid,p\.oid,'INSERT,UPDATE'\)/);
});

test('runtime guard rejects actual table and column write grants on withdrawal command fences in disposable CI',{skip:!process.env.DATABASE_URL||!process.env.RESTRICTED_ONBOARDING_DATABASE_URL},async()=>{
 const ownerUrl=process.env.DATABASE_URL,runtimeUrl=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
 const db=new URL(ownerUrl),rt=new URL(runtimeUrl);
 assert.equal(process.env.GITHUB_ACTIONS,'true');
 assert.equal(db.hostname,'127.0.0.1');assert.equal(rt.hostname,db.hostname);
 assert.equal(db.port,process.env.CI_PG_PORT);assert.equal(rt.port,db.port);
 assert.equal(rt.pathname,db.pathname);
 assert.ok(['/shehnat_ci','/adm006_validation'].includes(db.pathname));
 const owner=new Pool({connectionString:ownerUrl}),runtime=new Pool({connectionString:runtimeUrl});
 let created=false,role;
 try{
  await assertRestrictedRuntime(runtime);
  // On the standalone B01 branch migration 214 is not yet present. A
  // catalog-only fixture exercises the real privilege query; never claim
  // this substitutes for A03's actual integrated migration/command tests.
  const existing=(await owner.query("SELECT to_regclass('public.withdrawal_command_fences') AS relation")).rows[0].relation;
  if(!existing){
   await owner.query('CREATE TABLE public.withdrawal_command_fences (actor_id uuid NOT NULL)');
   created=true;
  }
  // Use an already established internal capability, not a new broad role.
  const membership=(await runtime.query("SELECT pg_has_role(current_user,'shehnat_api_trade','MEMBER') AS member")).rows[0];
  assert.equal(membership.member,true);
  role='shehnat_api_trade';
  assert.equal((await owner.query("SELECT has_table_privilege($1,'public.withdrawal_command_fences','INSERT,UPDATE,DELETE,TRUNCATE') AS writes,has_any_column_privilege($1,'public.withdrawal_command_fences','INSERT,UPDATE') AS columns",[role])).rows[0].writes,false);
  assert.equal((await owner.query("SELECT has_any_column_privilege($1,'public.withdrawal_command_fences','INSERT,UPDATE') AS columns",[role])).rows[0].columns,false);
  await assertRestrictedRuntime(runtime);
  for(const [grant,revoke] of [
   ['GRANT INSERT ON public.withdrawal_command_fences TO shehnat_api_trade','REVOKE INSERT ON public.withdrawal_command_fences FROM shehnat_api_trade'],
   ['GRANT UPDATE(actor_id) ON public.withdrawal_command_fences TO shehnat_api_trade','REVOKE UPDATE(actor_id) ON public.withdrawal_command_fences FROM shehnat_api_trade']
  ]){
   await owner.query(grant);
   try{await assert.rejects(assertRestrictedRuntime(runtime),/no_direct_financial_writes/)}
   finally{await owner.query(revoke)}
   await assertRestrictedRuntime(runtime);
  }
 }finally{
  try{if(created)await owner.query('DROP TABLE public.withdrawal_command_fences')}
  finally{await runtime.end();await owner.end()}
 }
});

test('runtime guard rejects actual grants on immutable settlement and Reserve transfer records',{skip:!process.env.DATABASE_URL||!process.env.RESTRICTED_ONBOARDING_DATABASE_URL},async()=>{
 const ownerUrl=process.env.DATABASE_URL,runtimeUrl=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
 const db=new URL(ownerUrl),rt=new URL(runtimeUrl);
 assert.equal(process.env.GITHUB_ACTIONS,'true');
 assert.equal(db.hostname,'127.0.0.1');assert.equal(rt.hostname,db.hostname);
 assert.equal(db.port,process.env.CI_PG_PORT);assert.equal(rt.port,db.port);
 assert.equal(rt.pathname,db.pathname);
 assert.ok(['/shehnat_ci','/adm006_validation'].includes(db.pathname));
 const owner=new Pool({connectionString:ownerUrl}),runtime=new Pool({connectionString:runtimeUrl});
 const role='shehnat_api_trade';
 try{
  assert.equal((await runtime.query("SELECT pg_has_role(current_user,'shehnat_api_trade','MEMBER') AS member")).rows[0].member,true);
  await assertRestrictedRuntime(runtime);
  for(const [relation,column] of [
   ['settlement_v11_execution_receipts','diagnostic_id'],
   ['settlement_v11_reserve_transfer_requests','id'],
   ['settlement_v11_reserve_transfer_executions','request_id']
  ]){
   const {rows:[acl]}=await owner.query("SELECT has_table_privilege($1,$2,'INSERT,UPDATE,DELETE,TRUNCATE') AS writes,has_any_column_privilege($1,$2,'INSERT,UPDATE') AS columns",[role,'public.'+relation]);
   assert.deepEqual(acl,{writes:false,columns:false});
   for(const privilege of ['INSERT','UPDATE('+column+')']){
    await owner.query('GRANT '+privilege+' ON public.'+relation+' TO '+role);
    try{await assert.rejects(assertRestrictedRuntime(runtime),/no_direct_financial_writes/)}
    finally{await owner.query('REVOKE '+privilege+' ON public.'+relation+' FROM '+role)}
    await assertRestrictedRuntime(runtime);
   }
  }
 }finally{await runtime.end();await owner.end()}
});
