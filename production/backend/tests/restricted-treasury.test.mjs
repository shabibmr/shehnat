import test from 'node:test';
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {Pool} from 'pg';
import {buildApp} from '../dist/app.js';
import {assertRestrictedRuntime} from '../dist/db.js';
const url=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
test('restricted treasury lifecycle: independent review, gates, execution and replay',{skip:!url||!process.env.DATABASE_URL},async()=>{
 const owner=new Pool({connectionString:process.env.DATABASE_URL});
 const runtime=new Pool({connectionString:url});
 const setup=await owner.connect();
 const cfg={databaseUrl:url,issuer:'https://treasury-ci.invalid/',audience:'ci',jwksUrl:'https://treasury-ci.invalid/jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,runtime,async token=>({issuer:cfg.issuer,subject:token,email:token+'@example.invalid',emailVerified:true}));
 const call=(method,url,t,payload)=>app.inject({method,url,headers:{authorization:'Bearer '+t},...(payload?{payload}:{})});
 try{
 await assertRestrictedRuntime(runtime);
 await setup.query(await readFile(new URL('./fixtures/restricted-treasury.sql',import.meta.url),'utf8'));
 const f=(await setup.query('SELECT * FROM restricted_treasury_fixture')).rows[0];
 const maker=crypto.randomUUID(),checker=crypto.randomUUID(),customer=crypto.randomUUID();
 for(const [id,token] of [[f.maker_id,maker],[f.checker_id,checker],[f.customer_id,customer]]) await setup.query('UPDATE users SET oidc_issuer=$1,oidc_subject=$2 WHERE id=$3',[cfg.issuer,token,id]);
 const overdue=await call('GET','/api/v1/staff/treasury/overdue',maker);assert.equal(overdue.statusCode,200,overdue.body);assert.ok(overdue.json().items.some(x=>x.id===f.listing_id));
 const proposal={listingId:f.listing_id,amountCents:'5000',reason:'Synthetic restricted treasury regression'};
 assert.equal((await call('POST','/api/v1/staff/treasury/requests',customer,proposal)).statusCode,403);
 const p=await call('POST','/api/v1/staff/treasury/requests',maker,proposal);assert.equal(p.statusCode,201,p.body);
 const id=p.json().id,route='/api/v1/staff/treasury/requests/'+id;
 const detail=await call('GET',route,checker);assert.equal(detail.statusCode,200,detail.body);assert.equal(detail.json().amountCents,'5000');assert.equal(detail.json().executionEnabled,false);assert.equal(detail.json().amountStillMatches,true);
 assert.equal((await call('GET',route,customer)).statusCode,403);
 const queue=await call('GET','/api/v1/staff/treasury/requests',checker);assert.equal(queue.statusCode,200,queue.body);assert.ok(queue.json().items.some(x=>x.id===id));
 assert.equal((await call('POST',route+'/decision',maker,{version:1,action:'approve'})).statusCode,403);
 const assigned=await call('POST',route+'/decision',checker,{version:1,action:'assign',assigneeId:f.checker_id});assert.equal(assigned.statusCode,200,assigned.body);
 assert.equal((await call('POST',route+'/decision',checker,{version:1,action:'approve'})).statusCode,409);
 const approved=await call('POST',route+'/decision',checker,{version:assigned.json().version,action:'approve'});assert.equal(approved.statusCode,200,approved.body);assert.equal(approved.json().status,'approved');
 const approvedDetail=await call('GET',route,checker);assert.equal(approvedDetail.statusCode,200,approvedDetail.body);assert.equal(approvedDetail.json().approvalStatus,'approved');assert.ok(approvedDetail.json().history.some(x=>x.action==='approve'));
 assert.equal((await call('POST',route+'/cancel',customer,{version:approved.json().version,reason:'Denied'})).statusCode,403);
 assert.equal((await call('POST',route+'/execute',checker)).statusCode,409);
 assert.equal((await call('POST',route+'/execute',customer)).statusCode,403);
 await setup.query("UPDATE system_settings SET value='true'::jsonb WHERE key IN ('finance.internal_funding_enabled','finance.treasury_funding_enabled')");
 assert.equal((await call('POST',route+'/execute',maker)).statusCode,409);
 await setup.query("SELECT ledger_post('synthetic_test_credit','test:'||uuidv7(),jsonb_build_array(jsonb_build_object('account_id',$1::uuid,'amount_cents','-5000'),jsonb_build_object('account_id',$2::uuid,'amount_cents','5000')))",[f.external_id,f.treasury_id]);
 const [executed,concurrent]=await Promise.all([call('POST',route+'/execute',checker),call('POST',route+'/execute',checker)]);
 for(const response of [executed,concurrent])assert.equal(response.statusCode,200,response.body);
 assert.equal(concurrent.json().contributionId,executed.json().contributionId);
 assert.equal(concurrent.json().journalId,executed.json().journalId);
 assert.deepEqual([executed.json().replayed,concurrent.json().replayed].sort(),[false,true]);
 assert.equal((await setup.query('SELECT count(*)::int n FROM ledger_transactions WHERE idempotency_key=$1',['treasury:'+id])).rows[0].n,1);
 const replay=await call('POST',route+'/execute',checker);assert.equal(replay.statusCode,200,replay.body);assert.equal(replay.json().contributionId,executed.json().contributionId);assert.equal(replay.json().replayed,true);
 assert.equal((await setup.query('SELECT count(*)::int n FROM contributions WHERE funding_request_id=$1',[id])).rows[0].n,1);
 assert.equal((await setup.query('SELECT balance_cents FROM ledger_balances WHERE account_id=$1',[f.escrow_id])).rows[0].balance_cents,'100001');
 }finally{
 try{await setup.query('ROLLBACK');await setup.query("UPDATE system_settings SET value='false'::jsonb WHERE key IN ('finance.internal_funding_enabled','finance.treasury_funding_enabled')")}finally{setup.release();await app.close();await runtime.end();await owner.end()}
 }
});
