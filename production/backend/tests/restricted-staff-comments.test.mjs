import test from 'node:test';import assert from 'node:assert/strict';import {randomUUID} from 'node:crypto';import {Pool} from 'pg';import {buildApp} from '../dist/app.js';import {assertRestrictedRuntime} from '../dist/db.js';
const runtimeUrl=process.env.RESTRICTED_ONBOARDING_DATABASE_URL,ownerUrl=process.env.DATABASE_URL;
test('assigned staff comments are scoped, idempotent, audited and participant-notified only',{skip:!runtimeUrl||!ownerUrl},async()=>{
 const owner=new Pool({connectionString:ownerUrl}),runtime=new Pool({connectionString:runtimeUrl});
 const cfg={databaseUrl:runtimeUrl,issuer:'https://staff-comments-ci.invalid/',audience:'ci',jwksUrl:'https://staff-comments-ci.invalid/jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,runtime,async token=>({issuer:cfg.issuer,subject:token,email:token+'@example.invalid',emailVerified:true}));
 const customer=randomUUID(),assigned=randomUUID(),unassigned=randomUUID();
 const request=(method,url,token,payload,key)=>app.inject({method,url,headers:{authorization:'Bearer '+token,...(key?{'idempotency-key':key}:{})},...(payload?{payload}:{})});
 try{
  await assertRestrictedRuntime(runtime);
  const reg=await request('POST','/api/v1/auth/register',customer,{firstName:'CI',displayName:'CI Staff Comment'});assert.equal(reg.statusCode,201,reg.body);
  const {userId}=reg.json();
  const staffIds=[];
  for(const token of [assigned,unassigned]){
   const uid=(await owner.query("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'!ci','staff','active',$2,$3) RETURNING id",[token+'@example.invalid',cfg.issuer,token])).rows[0].id;
   await owner.query("INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code='reviewer'",[uid]);staffIds.push(uid);
  }
  const draft=await request('POST','/api/v1/me/applications',customer,{applicationType:'identity_kyc'});assert.equal(draft.statusCode,201,draft.body);const aid=draft.json().id;
  await owner.query("UPDATE applications SET status='submitted',current_revision=1 WHERE id=$1",[aid]);
  const av=(await owner.query("INSERT INTO application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,submitted_by,content_hash) VALUES($1,1,decode(repeat('ab',28),'hex'),'ci',$2,repeat('a',64)) RETURNING id",[aid,userId])).rows[0].id;
  await owner.query("UPDATE approval_workflows SET status='published',published_at=now() WHERE code='identity_kyc' AND status='draft'");
  const workflow=(await owner.query("SELECT w.id,s.id step FROM approval_workflows w JOIN approval_workflow_steps s ON s.workflow_id=w.id WHERE w.code='identity_kyc' AND w.status='published' AND s.sequence_no=1 ORDER BY w.revision DESC LIMIT 1")).rows[0];
  const sub=(await owner.query("INSERT INTO approval_subjects(subject_type,application_version_id) VALUES('identity_kyc',$1) RETURNING id",[av])).rows[0].id;
  const rid=(await owner.query("INSERT INTO approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id,assigned_to) VALUES($1,'identity_kyc',$2,$3,$4,$5) RETURNING id",[sub,workflow.id,userId,workflow.step,staffIds[0]])).rows[0].id;
  const url='/api/v1/staff/approvals/'+rid+'/comments',own='/api/v1/applications/'+aid+'/comments';
  assert.equal((await request('GET',url,customer)).statusCode,403);assert.equal((await request('GET',url,unassigned)).statusCode,403);
  const internal=await request('POST',url,assigned,{version:1,visibility:'internal',body:'private staff note'},randomUUID());assert.equal(internal.statusCode,200,internal.body);
  const key=randomUUID(),payload={version:1,visibility:'participant',body:'public correction request'};
  const [a,b]=await Promise.all([request('POST',url,assigned,payload,key),request('POST',url,assigned,payload,key)]);
  assert.equal(a.statusCode,200,a.body);assert.equal(b.statusCode,200,b.body);assert.deepEqual(a.json(),b.json());
  assert.equal((await request('POST',url,assigned,{...payload,body:'changed'},key)).statusCode,409);
  assert.equal((await request('POST',url,assigned,{...payload,version:2},randomUUID())).statusCode,409);
  const page=await request('GET',url,assigned);assert.equal(page.statusCode,200,page.body);assert.equal(page.headers['cache-control'],'no-store');assert.equal(page.json().items.length,2);
  const publicPage=await request('GET',own,customer);assert.equal(publicPage.statusCode,200,publicPage.body);assert.deepEqual(publicPage.json().items.map(x=>x.body),[payload.body]);
  const count=(await owner.query("SELECT count(*)::int n FROM notifications WHERE recipient_user_id=$1 AND template_code='application.comment' AND payload='{}'::jsonb",[userId])).rows[0].n;assert.equal(count,1);
  const audit=(await owner.query("SELECT count(*)::int n FROM audit_logs WHERE action='staff.application.comment' AND details->>'applicationId'=$1",[aid])).rows[0].n;assert.equal(audit,2);
  await owner.query("UPDATE approval_requests SET assigned_to=$2,version=version+1 WHERE id=$1",[rid,staffIds[1]]);
  assert.equal((await request('GET',url,assigned)).statusCode,403);assert.equal((await request('POST',url,assigned,payload,key)).statusCode,403);
  assert.equal((await request('GET',url,unassigned)).statusCode,200);
  await assert.rejects(runtime.query("INSERT INTO public.comments(application_id,author_id,visibility,body) VALUES($1,$2,'participant','bypass')",[aid,staffIds[0]]),e=>e.code==='42501');
 }finally{await app.close();await runtime.end();await owner.end()}
});
