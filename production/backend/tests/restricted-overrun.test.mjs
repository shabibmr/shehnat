import test from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {buildApp} from '../dist/app.js';
import {assertRestrictedRuntime} from '../dist/db.js';
const url=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
test('BE-19 restricted HTTP: overrun scope, exact quote, replay, closed gate and protected ledger',{skip:!url||!process.env.DATABASE_URL},async()=>{
 const owner=new Pool({connectionString:process.env.DATABASE_URL});
 const runtime=new Pool({connectionString:url});
 const cfg={databaseUrl:url,issuer:'https://overrun-ci.invalid/',audience:'ci',jwksUrl:'https://overrun-ci.invalid/jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,runtime,async token=>({issuer:cfg.issuer,subject:token,email:token+'@example.invalid',emailVerified:true}));
 const call=(method,path,token,payload,key)=>app.inject({method,url:path,headers:{authorization:'Bearer '+token,...(key?{'idempotency-key':key}:{})},...(payload?{payload}:{})});
 try{
  await assertRestrictedRuntime(runtime);
  const f=(await owner.query("SELECT o.id request_id,o.expense_id,o.listing_id,o.requested_by ops_id,o.approved_by finance_id,o.evidence_version_id proof_id,e.created_by manager_id,e.shipment_id,e.category_id,e.evidence_version_id expense_doc,(SELECT p.user_id FROM contributions c JOIN parties p ON p.id=c.party_id WHERE c.listing_id=o.listing_id AND c.source='investor' ORDER BY c.id LIMIT 1) investor_id,(SELECT a.id FROM ledger_accounts a WHERE a.listing_id=o.listing_id AND a.kind='escrow') escrow_id FROM expense_overrun_requests o JOIN shipment_expenses e ON e.id=o.expense_id WHERE e.description IN ('Race overrun A','Race overrun B') AND o.status='approved' LIMIT 1")).rows[0];
  assert.ok(f,'disposable overrun race fixture required');
  const ops=crypto.randomUUID(),finance=crypto.randomUUID(),investor=crypto.randomUUID(),manager=crypto.randomUUID();
  for(const [id,token] of [[f.ops_id,ops],[f.finance_id,finance],[f.investor_id,investor],[f.manager_id,manager]])await owner.query('UPDATE users SET oidc_issuer=$1,oidc_subject=$2 WHERE id=$3',[cfg.issuer,token,id]);
  const cap='/api/v1/staff/overrun/capabilities';
  const oc=await call('GET',cap,ops);assert.equal(oc.statusCode,200,oc.body);assert.deepEqual(oc.json(),{operations:true,finance:false});
  const fc=await call('GET',cap,finance);assert.equal(fc.statusCode,200,fc.body);assert.equal(fc.json().finance,true);
  assert.equal((await call('GET',cap,investor)).statusCode,403);
  const discovery=await call('GET','/api/v1/staff/overrun/discovery',ops);assert.equal(discovery.statusCode,200,discovery.body);assert.ok(discovery.json().items.some(x=>x.listing_id===f.listing_id&&x.shipment_id===f.shipment_id));
  assert.equal((await call('GET','/api/v1/staff/overrun/discovery',investor)).statusCode,403);
  const summary='/api/v1/listings/'+f.listing_id+'/overrun-requests';
  const read=await call('GET',summary,finance);assert.equal(read.statusCode,200,read.body);
  assert.equal(read.json().originalTargetCents,'100001');
  assert.equal(read.json().initialCapitalCents,'100001');
  assert.equal(read.json().overrunCapitalCents,'10999');
  assert.equal(read.json().totalNetCapitalCents,'111000');
  assert.equal(read.json().reconciliationStatus,'matched');
  assert.equal(read.json().executionEnabled,false);assert.equal(read.json().items.find(x=>x.id===f.request_id).can_decide,true);assert.equal(read.json().items.find(x=>x.id===f.request_id).shipment_id,f.shipment_id);
  const opsRead=await call('GET',summary,ops);assert.equal(opsRead.statusCode,200,opsRead.body);assert.equal(opsRead.json().items.find(x=>x.id===f.request_id).can_decide,false);
  assert.equal((await call('GET',summary,investor)).statusCode,403);
  const quote='/api/v1/expenses/'+f.expense_id+'/overrun-quote';
  const q=await call('GET',quote,finance);assert.equal(q.statusCode,200,q.body);assert.equal(q.json().shortfallCents,'110000');assert.equal(q.json().shipmentId,f.shipment_id);
  assert.equal((await call('GET',quote,investor)).statusCode,403);
  const decision='/api/v1/staff/overrun-requests/'+f.request_id+'/decision';
  assert.equal((await call('POST',decision,ops,{version:2,action:'execute',reason:'Self execute'})).statusCode,403);
  assert.equal((await call('POST',decision,finance,{version:2,action:'execute',reason:'Gate closed'})).statusCode,503);
  const before=(await owner.query('SELECT balance_cents::text balance FROM ledger_balances WHERE account_id=$1',[f.escrow_id])).rows[0].balance;
  const create=await call('POST','/api/v1/shipments/'+f.shipment_id+'/expenses',manager,{categoryId:f.category_id,kind:'unplanned',description:'HTTP overrun',amountCents:'1000',documentVersionId:f.expense_doc},'overrun-http-expense');
  assert.equal(create.statusCode,201,create.body);
  const path='/api/v1/staff/expenses/'+create.json().id+'/overrun-requests';
  const payload={expenseVersion:1,reason:'Synthetic HTTP authorization',documentVersionId:f.proof_id};
  assert.equal((await call('POST',path,manager,payload,'denied')).statusCode,403);
  const [a,b]=await Promise.all([call('POST',path,ops,payload,'overrun-http-replay'),call('POST',path,ops,payload,'overrun-http-replay')]);
  assert.deepEqual([a.statusCode,b.statusCode].sort(),[200,201],[a.body,b.body].join('\n'));
  assert.equal(a.json().id,b.json().id);
  assert.equal((await call('POST',path,ops,{...payload,reason:'Changed'},'overrun-http-replay')).statusCode,409);
  const cancel='/api/v1/staff/overrun-requests/'+a.json().id+'/decision';
  assert.equal((await call('POST',cancel,finance,{version:1,action:'cancel',reason:'Cancel test'})).statusCode,200);
  assert.equal((await owner.query('SELECT balance_cents::text balance FROM ledger_balances WHERE account_id=$1',[f.escrow_id])).rows[0].balance,before);
  for(const table of ['expense_overrun_requests','funding_requests','contributions','shipment_expenses','expense_payments']){
    const p=(await runtime.query("SELECT has_table_privilege(current_user,$1,'INSERT,UPDATE,DELETE,TRUNCATE') allowed",['public.'+table])).rows[0];
    assert.equal(p.allowed,false,table);
  }
 }finally{await app.close();await runtime.end();await owner.end();}
});
