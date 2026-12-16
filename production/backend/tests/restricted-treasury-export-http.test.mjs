import test from 'node:test';import assert from 'node:assert/strict';import {randomUUID} from 'node:crypto';import {Pool} from 'pg';
import {buildApp} from '../dist/app.js';import {assertRestrictedRuntime} from '../dist/db.js';import {runRestrictedExportBatch,assertExportRuntime} from '../dist/restricted-export-runtime.js';
const apiUrl=process.env.RESTRICTED_ONBOARDING_DATABASE_URL,ownerUrl=process.env.DATABASE_URL,processorUrl=process.env.RESTRICTED_REPORT_DATABASE_URL;
test('actual restricted export login and HTTP requester isolation, cancellation, revocation and download',{skip:!apiUrl||!ownerUrl||!processorUrl},async()=>{
 const owner=new Pool({connectionString:ownerUrl}),runtime=new Pool({connectionString:apiUrl}),processor=new Pool({connectionString:processorUrl});
 const cfg={databaseUrl:apiUrl,issuer:'https://export-ci.invalid/',audience:'ci',jwksUrl:'https://export-ci.invalid/jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,runtime,async token=>({issuer:cfg.issuer,subject:token,email:token+'@example.invalid',emailVerified:true}));
 const ids=[],tokens=[randomUUID(),randomUUID(),randomUUID()];const path='/api/v1/staff/reports/treasury-export-jobs';
 const request=(method,url,token,payload)=>app.inject({method,url,headers:{authorization:'Bearer '+token},...(payload?{payload}:{})});
 const body=()=>({requestKey:randomUUID(),from:'2000-01-01',until:'2000-01-02'});
 try{
  await assertRestrictedRuntime(runtime);await assertExportRuntime(processor);
  for(const token of tokens){
   const id=(await owner.query("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'!ci','staff','active',$2,$3) RETURNING id",[token+'@example.invalid',cfg.issuer,token])).rows[0].id;
   await owner.query("INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code='owner'",[id]);ids.push(id);
  }
  const reportPath='/api/v1/staff/reports/operations-activity?from=2000-01-01&until=2000-12-31';
  const baseline=await request('GET',reportPath,tokens[0]);assert.equal(baseline.statusCode,200,baseline.body);
  const projection=value=>{const {asOf,...rest}=value;assert.ok(Number.isFinite(Date.parse(asOf)));return rest};
  const expected=projection(baseline.json());const started=performance.now();
  const reports=await Promise.all(Array.from({length:20},()=>request('GET',reportPath,tokens[0])));
  for(const response of reports){assert.equal(response.statusCode,200,response.body);assert.equal(response.headers['cache-control'],'no-store');assert.deepEqual(projection(response.json()),expected)}
  console.log('BE-24 concurrent restricted HTTP report fixture 20-call total_ms='+Math.round(performance.now()-started));
  const spec=body(),first=await request('POST',path,tokens[0],spec);assert.equal(first.statusCode,202,first.body);const job=first.json().id;
  const replay=await request('POST',path,tokens[0],spec);assert.equal(replay.statusCode,202,replay.body);assert.equal(replay.json().id,job);
  assert.equal((await request('POST',path,tokens[0],{...spec,until:'2000-01-03'})).statusCode,409);
  assert.equal((await request('GET',path+'/'+job,tokens[1])).statusCode,404);
  assert.equal((await request('GET',path+'/'+job+'/download',tokens[0])).statusCode,409);
  assert.equal((await request('GET',path+'/'+job+'/download',tokens[1])).statusCode,404);
  const discovery=await request('GET',path+'?state=queued&limit=1',tokens[0]);assert.equal(discovery.statusCode,200,discovery.body);assert.equal(discovery.json().items[0].id,job);
  assert.equal((await request('GET',path,tokens[1])).json().items.length,0);
  const cancelled=await request('POST',path,tokens[0],body());assert.equal(cancelled.statusCode,202,cancelled.body);const cancelledId=cancelled.json().id;
  assert.equal((await request('POST',path+'/'+cancelledId+'/cancel',tokens[0])).json().state,'cancelled');
  const revoked=await request('POST',path,tokens[2],body());assert.equal(revoked.statusCode,202,revoked.body);const revokedId=revoked.json().id;
  await owner.query("UPDATE users SET status='suspended' WHERE id=$1",[ids[2]]);
  const results=await runRestrictedExportBatch(processor,new AbortController().signal,20);
  assert.ok(results.processed.some(r=>r.id===job&&r.state==='ready'));assert.ok(results.processed.some(r=>r.id===revokedId&&r.state==='failed'));assert.ok(!results.processed.some(r=>r.id===cancelledId));
  const report=await request('GET',path+'/'+job+'/download',tokens[0]);assert.equal(report.statusCode,200,report.body);assert.equal(report.headers['cache-control'],'no-store');assert.equal(report.headers['content-disposition'],'attachment; filename="treasury-activity.csv"');assert.equal(report.body,'id,listing_id,request_type,status,amount_cents,created_at\r\n');
  assert.equal((await request('GET',path+'/'+job+'/download',tokens[1])).statusCode,404);
  assert.equal((await request('GET',path+'/'+cancelledId+'/download',tokens[0])).statusCode,409);
  assert.equal((await owner.query('SELECT error_code FROM public.treasury_export_jobs WHERE id=$1',[revokedId])).rows[0].error_code,'access_revoked');
  await owner.query("UPDATE users SET status='suspended' WHERE id=$1",[ids[0]]);
  assert.equal((await request('GET',path+'/'+job+'/download',tokens[0])).statusCode,403);
  await assert.rejects(runtime.query('SELECT public.process_next_treasury_export()'),e=>e.code==='42501');
  await assert.rejects(processor.query('SELECT * FROM public.treasury_export_jobs'),e=>e.code==='42501');
  await assert.rejects(processor.query('SELECT public.enqueue_treasury_export(NULL,NULL,NULL,NULL,NULL)'),e=>e.code==='42501');
 }finally{await app.close();await processor.end();await runtime.end();await owner.end()}
});
