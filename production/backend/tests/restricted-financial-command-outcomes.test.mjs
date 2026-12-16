import {test} from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';
import {buildApp} from '../dist/app.js';import {assertRestrictedRuntime} from '../dist/db.js';
const url=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const endpoint='/api/v1/staff/financial-command-outcomes';
test('financial outcome route declares exact read-only response and rejects caller actor override',async()=>{
 const fail=async()=>{throw Error('unexpected runtime access')};const cfg={databaseUrl:'',issuer:'https://outcomes.invalid/',audience:'ci',jwksUrl:'https://outcomes.invalid/jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,{query:fail,connect:fail},fail);
 try{
 await app.ready();const spec=app.swagger().paths[endpoint].post;
 assert.deepEqual(spec.responses['200'].content['application/json'].schema.properties.executionAuthorized.enum,[false]);
 const body=spec.requestBody.content['application/json'].schema;
 assert.deepEqual(body.properties.family.enum,['sales','overrun','settlement']);
 assert.equal(body.additionalProperties,false);assert.equal(Object.hasOwn(body.properties,'actorId'),false);
 }finally{await app.close()}
});
test('PostgreSQL restricted HTTP: exact sales outcome, actor isolation and no financial replay',{skip:!url||!process.env.DATABASE_URL},async()=>{
 const owner=new Pool({connectionString:process.env.DATABASE_URL});const runtime=new Pool({connectionString:url});
 const cfg={databaseUrl:url,issuer:'https://outcomes-ci.invalid/',audience:'ci',jwksUrl:'https://outcomes-ci.invalid/jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,runtime,async token=>({issuer:cfg.issuer,subject:token,email:token+'@example.invalid',emailVerified:true}));
 const call=(token,payload)=>app.inject({method:'POST',url:endpoint,headers:token?{authorization:'Bearer '+token}:{},payload});
 try{
 await assertRestrictedRuntime(runtime);
 const {rows:[f]}=await owner.query(`SELECT j.actor_id,j.command_key,j.kind,j.target_id,j.payload,j.id,j.outcome FROM public.sales_command_journal j
 JOIN public.shipment_receipt_requests q ON q.id=j.target_id JOIN public.shipment_sales s ON s.id=q.sale_id
 WHERE s.invoice_reference='invoice-race' AND j.kind='receipt_decision' AND j.outcome->>'status'='confirmed' ORDER BY j.id LIMIT 1`);
 assert.ok(f,'actual sale receipt race outcome required');
 const other=(await owner.query("SELECT id FROM public.users WHERE id<>$1 AND (public.overrun_staff_capabilities(id)->>'finance')::boolean ORDER BY id LIMIT 1",[f.actor_id])).rows[0].id;
 const customer=(await owner.query("SELECT id FROM public.users WHERE status='active' AND account_type='customer' ORDER BY id LIMIT 1")).rows[0].id;
 const token=crypto.randomUUID(),otherToken=crypto.randomUUID(),customerToken=crypto.randomUUID();
 for(const [id,t] of [[f.actor_id,token],[other,otherToken],[customer,customerToken]])await owner.query('UPDATE users SET oidc_issuer=$1,oidc_subject=$2 WHERE id=$3',[cfg.issuer,t,id]);
 const body={family:'sales',key:f.command_key,kind:f.kind,targetId:f.target_id,payload:f.payload};
 const count=async()=> (await owner.query("SELECT (SELECT count(*) FROM public.ledger_transactions)::text journals,(SELECT count(*) FROM public.sales_command_journal)::text commands")).rows[0];
 const before=await count();
 const result=await call(token,body);assert.equal(result.statusCode,200,result.body);assert.equal(result.headers['cache-control'],'no-store');
 assert.deepEqual(result.json(),{state:'recorded',commandId:f.id,outcome:f.outcome,executionAuthorized:false});
 const isolated=await call(otherToken,body);assert.equal(isolated.statusCode,200,isolated.body);assert.deepEqual(isolated.json(),{state:'unresolved',commandId:null,outcome:null,executionAuthorized:false});
 assert.equal((await call(customerToken,body)).statusCode,403);
 assert.equal((await call(null,body)).statusCode,401);
 assert.equal((await call(token,{...body,actorId:other})).statusCode,400);
 assert.equal((await call(token,{...body,payload:{...f.payload,version:2}})).statusCode,409);
 assert.equal((await call(token,{...body,kind:'receipt'})).statusCode,409);
 const missing=await call(token,{...body,key:'missing:'+crypto.randomUUID()});assert.equal(missing.statusCode,200,missing.body);assert.equal(missing.json().state,'unresolved');
 await assert.rejects(runtime.query('SELECT * FROM public.sales_command_journal LIMIT 1'),/permission denied/i);
 await assert.rejects(runtime.query('SELECT * FROM public.overrun_command_journal LIMIT 1'),/permission denied/i);
 assert.deepEqual(await count(),before);
 }finally{await app.close();await runtime.end();await owner.end()}
});
test('PostgreSQL restricted outcome contract distinguishes prepared and abandoned overrun intent',{skip:!url||!process.env.DATABASE_URL},async()=>{
 const owner=new Pool({connectionString:process.env.DATABASE_URL});const runtime=new Pool({connectionString:url});
 let prepared,actorId;
 try{
 const {rows:[f]}=await owner.query(`SELECT o.id,o.version,o.approved_by FROM public.expense_overrun_requests o JOIN public.shipment_expenses e ON e.id=o.expense_id
 WHERE e.description IN ('Race overrun A','Race overrun B') AND o.status='approved' LIMIT 1`);
 assert.ok(f,'actual overrun race fixture required');actorId=f.approved_by;
 const key='recovery-test:'+crypto.randomUUID(),payload={version:f.version,action:'execute',reason:'Disposable recovery intent only'};
 const args=[actorId,key,'decision',f.id,JSON.stringify(payload)];
 prepared=(await runtime.query('SELECT public.overrun_command_prepare($1,$2,$3,$4,$5::jsonb) result',args)).rows[0].result;
 const recover=async()=> (await runtime.query('SELECT public.staff_financial_command_outcome($1,$2,$3,$4,$5,$6::jsonb) result',[actorId,'overrun',key,'decision',f.id,JSON.stringify(payload)])).rows[0].result;
 assert.deepEqual(await recover(),{state:'prepared',commandId:prepared.id,outcome:null,executionAuthorized:false});
 await runtime.query('SELECT public.overrun_command_abandon($1,$2,1,$3)',[actorId,prepared.id,'Disposable recovery test']);
 const abandoned=await recover();assert.equal(abandoned.state,'abandoned');assert.equal(abandoned.outcome.status,'abandoned');assert.equal(abandoned.executionAuthorized,false);
 }finally{
 if(prepared&&actorId)await runtime.query('SELECT public.overrun_command_abandon($1,$2,1,$3)',[actorId,prepared.id,'Disposable recovery test']).catch(()=>{});
 await runtime.end();await owner.end()
 }
});
