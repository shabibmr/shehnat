import test from 'node:test';import assert from 'node:assert/strict';import {randomUUID} from 'node:crypto';import {Pool} from 'pg';import {buildApp} from '../dist/app.js';import {assertRestrictedRuntime} from '../dist/db.js';
const runtimeUrl=process.env.RESTRICTED_ONBOARDING_DATABASE_URL,ownerUrl=process.env.DATABASE_URL;
test('assigned staff comments are scoped, idempotent, audited and participant-notified only',{skip:!runtimeUrl||!ownerUrl},async()=>{
 const owner=new Pool({connectionString:ownerUrl}),runtime=new Pool({connectionString:runtimeUrl});
 const cfg={databaseUrl:runtimeUrl,issuer:'https://staff-comments-ci.invalid/',audience:'ci',jwksUrl:'https://staff-comments-ci.invalid/jwks',port:8080,swagger:false};
 // Preserve the actual restricted SQL execution, but corrupt one returned receipt before COMMIT.
 let corruptCommand=null,corruptions=0,rollbacks=0;
 const wrapped=new Proxy(runtime,{get(target,key){
  if(key==='connect')return async()=>{const client=await target.connect();return new Proxy(client,{get(c,k){
   if(k==='query')return async(sql,...args)=>{
    const result=await c.query(sql,...args);
    if(sql==='ROLLBACK'&&corruptions)rollbacks++;
    if(typeof sql==='string'&&corruptCommand&&sql.includes(corruptCommand.split(':')[0])){
     const command=corruptCommand;corruptCommand=null;corruptions++;
     const row=result.rows[0];
     return {...result,rows:[{...row,result:{...row.result,...(command==='add_staff_application_comment'?{visibility:'wrong'}:{applicationId:randomUUID()})}}]};
    }
    return result;
   };
   const v=Reflect.get(c,k,c);return typeof v==='function'?v.bind(c):v;
  }})};
  const v=Reflect.get(target,key,target);return typeof v==='function'?v.bind(target):v;
 }});
 const app=await buildApp(cfg,wrapped,async token=>({issuer:cfg.issuer,subject:token,email:token+'@example.invalid',emailVerified:true}));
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
  const rid=(await owner.query("INSERT INTO approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id) VALUES($1,'identity_kyc',$2,$3,$4) RETURNING id",[sub,workflow.id,userId,workflow.step])).rows[0].id;
  const assignment=await request('POST','/api/v1/staff/approvals/'+rid+'/actions',assigned,{action:'assign',version:1,assigneeId:staffIds[0],reason:'Synthetic initial assignment'});
  assert.equal(assignment.statusCode,200,assignment.body);
  const current=(await owner.query('SELECT version,assigned_to FROM approval_requests WHERE id=$1',[rid])).rows[0];
  assert.equal(current.assigned_to,staffIds[0]);assert.equal(current.version,2);
  const version=current.version;
  const url='/api/v1/staff/approvals/'+rid+'/comments',own='/api/v1/applications/'+aid+'/comments';
  assert.equal((await request('GET',url,customer)).statusCode,403);assert.equal((await request('GET',url,unassigned)).statusCode,403);

  const persisted=async()=>(await owner.query(`SELECT
   (SELECT count(*)::int FROM comments WHERE application_id=$1) comments,
   (SELECT count(*)::int FROM audit_logs WHERE action IN ('staff.application.comment','application.comment') AND details->>'applicationId'=($1::uuid)::text) audits,
   (SELECT count(*)::int FROM notifications WHERE recipient_user_id=$2 AND template_code='application.comment') notifications,
   (SELECT count(*)::int FROM outbox_events WHERE aggregate_id=$1 OR aggregate_id IN (SELECT id FROM comments WHERE application_id=$1)) outbox,
   (SELECT count(*)::int FROM idempotency_keys WHERE actor_id IN ($2,$3) AND operation IN ('staff.application.comment','application.comment')) receipts`,[aid,userId,staffIds[0]])).rows[0];
  const before=await persisted();
  for(const body of [' ','\t\n','\u00a0','prefix\u0000suffix','prefix\ud800suffix','prefix\udc00suffix']){
   assert.equal((await request('POST',url,assigned,{version,visibility:'participant',body},randomUUID())).statusCode,400);
   assert.equal((await request('POST',own,customer,{visibility:'participant',body},randomUUID())).statusCode,400);
  }
  assert.deepEqual(await persisted(),before);
  const rollbackKey=randomUUID(),internalPayload={version,visibility:'participant',body:'synthetic rollback note'};
  corruptCommand='add_staff_application_comment';
  const badStaff=await request('POST',url,assigned,internalPayload,rollbackKey);assert.equal(badStaff.statusCode,503,badStaff.body);
  assert.equal(corruptions,1);assert.ok(rollbacks>=1);assert.deepEqual(await persisted(),before);
  // A well-formed receipt naming another application is rejected against the
  // authoritative locked review context (migration 218) and rolled back.
  const rollbacksBefore=rollbacks;
  corruptCommand='add_staff_application_comment:application';
  const misbound=await request('POST',url,assigned,internalPayload,randomUUID());assert.equal(misbound.statusCode,503,misbound.body);
  assert.equal(corruptions,2);assert.ok(rollbacks>rollbacksBefore);assert.deepEqual(await persisted(),before);
  // The binding function is reachable only through the restricted staff review capability.
  const binding=(await runtime.query("SELECT p.prosecdef,p.proconfig,has_function_privilege(current_user,p.oid,'EXECUTE') allowed FROM pg_proc p WHERE p.oid='public.staff_comment_application_id(uuid,uuid)'::regprocedure")).rows[0];
  assert.equal(binding.prosecdef,true);assert.equal(binding.allowed,true);
  assert.deepEqual(binding.proconfig.find(x=>x.startsWith('search_path=')).slice(12).split(',').map(x=>x.trim()),['pg_catalog','public','pg_temp']);
  const bindingGrants=(await owner.query("SELECT coalesce(r.rolname,'PUBLIC') role FROM pg_proc p CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a LEFT JOIN pg_roles r ON r.oid=a.grantee WHERE p.oid='public.staff_comment_application_id(uuid,uuid)'::regprocedure AND a.grantee<>p.proowner AND a.privilege_type='EXECUTE'")).rows;
  assert.deepEqual(bindingGrants,[{role:'shehnat_api_staff_review'}]);
  await assert.rejects(runtime.query('SELECT public.staff_comment_application_id($1,$2)',[staffIds[1],rid]),e=>e.code==='42501');
  // Retry the exact same key and payload after a failed transaction; prove there is no stranded receipt.
  const internalKey=randomUUID(),privatePayload={version,visibility:'internal',body:'private staff note'};
  const internal=await request('POST',url,assigned,privatePayload,internalKey);assert.equal(internal.statusCode,200,internal.body);assert.equal(internal.json().applicationId,aid);

  const key=rollbackKey,payload=internalPayload;
  const [a,b]=await Promise.all([request('POST',url,assigned,payload,key),request('POST',url,assigned,payload,key)]);
  assert.equal(a.statusCode,200,a.body);assert.equal(b.statusCode,200,b.body);assert.deepEqual(a.json(),b.json());assert.equal(a.json().applicationId,aid);
  assert.equal((await request('POST',url,assigned,{...payload,body:'changed'},key)).statusCode,409);
  assert.equal((await request('POST',url,assigned,{...payload,version:version+1},randomUUID())).statusCode,409);
  const page=await request('GET',url,assigned);assert.equal(page.statusCode,200,page.body);assert.equal(page.headers['cache-control'],'no-store');assert.equal(page.json().items.length,2);
  const firstPage=await request('GET',url+'?limit=1',assigned);assert.equal(firstPage.statusCode,200,firstPage.body);assert.ok(firstPage.json().nextBefore);
  const secondPage=await request('GET',url+'?limit=1&before='+firstPage.json().nextBefore,assigned);assert.equal(secondPage.statusCode,200,secondPage.body);assert.equal(secondPage.json().nextBefore,null);
  assert.deepEqual(new Set([firstPage.json().items[0].id,secondPage.json().items[0].id]),new Set(page.json().items.map(x=>x.id)));
  const publicPage=await request('GET',own,customer);assert.equal(publicPage.statusCode,200,publicPage.body);assert.deepEqual(publicPage.json().items.map(x=>x.body),[payload.body]);
  const otherCustomer=randomUUID();
  const foreign=await request('POST','/api/v1/auth/register',otherCustomer,{firstName:'CI',displayName:'Other Comment Customer'});assert.equal(foreign.statusCode,201,foreign.body);
  assert.equal((await request('GET',own,otherCustomer)).statusCode,404);
  assert.equal((await request('GET',url,otherCustomer)).statusCode,403);
  const count=(await owner.query("SELECT count(*)::int n FROM notifications WHERE recipient_user_id=$1 AND template_code='application.comment' AND payload='{}'::jsonb",[userId])).rows[0].n;assert.equal(count,1);
  const audit=(await owner.query("SELECT count(*)::int n FROM audit_logs WHERE action='staff.application.comment' AND details->>'applicationId'=$1",[aid])).rows[0].n;assert.equal(audit,2);
  // Prove that an in-flight write cannot use a stale assignment after the reassignment commits.
  const lock=await owner.connect();let pending;
  try{
   await lock.query('BEGIN');
   await lock.query("SELECT public.approval_assign_request($1,$2,$3,$4,$5,$6)",[staffIds[0],rid,version,'assign',staffIds[1],'Synthetic reassignment']);
   const reassigned=(await lock.query('SELECT version,assigned_to FROM approval_requests WHERE id=$1',[rid])).rows[0];
   assert.equal(reassigned.assigned_to,staffIds[1]);assert.equal(reassigned.version,version+1);
   // The route's first locked read (migration 218 binding) is now where the write waits.
   pending=request('POST',url,assigned,{...payload,body:'stale concurrent note'},randomUUID());
   const deadline=Date.now()+5000;
   let blocked=false;
   while(Date.now()<deadline){
    const result=await owner.query("SELECT EXISTS(SELECT 1 FROM pg_stat_activity WHERE usename='shehnat_ci_onboarding' AND wait_event_type='Lock' AND (query LIKE '%add_staff_application_comment%' OR query LIKE '%staff_comment_application_id%')) AS blocked");
    if(result.rows[0].blocked){blocked=true;break}
    await new Promise(resolve=>setTimeout(resolve,25));
   }
   assert.equal(blocked,true,'comment must wait on held review row');
   await lock.query('COMMIT');
   const stale=await pending;assert.equal(stale.statusCode,403,stale.body);
  }finally{await lock.query('ROLLBACK');lock.release();if(pending)await pending;}
  assert.equal((await owner.query("SELECT count(*)::int n FROM comments WHERE application_id=$1",[aid])).rows[0].n,2);
  assert.equal((await owner.query("SELECT count(*)::int n FROM notifications WHERE recipient_user_id=$1 AND template_code='application.comment'",[userId])).rows[0].n,1);
  assert.equal((await owner.query("SELECT count(*)::int n FROM audit_logs WHERE action='staff.application.comment' AND details->>'applicationId'=$1",[aid])).rows[0].n,2);
  assert.equal((await request('GET',url,assigned)).statusCode,403);assert.equal((await request('POST',url,assigned,payload,key)).statusCode,403);
  assert.equal((await request('GET',url,unassigned)).statusCode,200);
  await owner.query("UPDATE users SET status='suspended' WHERE id=$1",[staffIds[1]]);
  const deniedRead=await request('GET',url,unassigned);assert.equal(deniedRead.statusCode,403);
  const deniedWrite=await request('POST',url,unassigned,{...payload,version:version+1},randomUUID());assert.equal(deniedWrite.statusCode,403);
  assert.equal((await owner.query("SELECT count(*)::int n FROM comments WHERE application_id=$1",[aid])).rows[0].n,2);
  assert.equal((await owner.query("SELECT count(*)::int n FROM notifications WHERE recipient_user_id=$1 AND template_code='application.comment'",[userId])).rows[0].n,1);
  // Corrupt a customer receipt after the actual SQL writes, require rollback, then replay successfully.
  const customerBefore=await persisted(),customerKey=randomUUID(),customerPayload={visibility:'participant',body:'synthetic customer rollback'};
  corruptCommand='add_own_application_comment';
  const badCustomer=await request('POST',own,customer,customerPayload,customerKey);assert.equal(badCustomer.statusCode,503,badCustomer.body);
  assert.equal(corruptions,3);assert.deepEqual(await persisted(),customerBefore);
  const validCustomer=await request('POST',own,customer,customerPayload,customerKey);assert.equal(validCustomer.statusCode,200,validCustomer.body);assert.equal(validCustomer.json().applicationId,aid);
  const replayCustomer=await request('POST',own,customer,customerPayload,customerKey);assert.equal(replayCustomer.statusCode,200,replayCustomer.body);assert.deepEqual(replayCustomer.json(),validCustomer.json());
  const customerAfter=await persisted();assert.equal(customerAfter.comments,customerBefore.comments+1);assert.equal(customerAfter.audits,customerBefore.audits+1);assert.equal(customerAfter.receipts,customerBefore.receipts+1);
  await assert.rejects(runtime.query("INSERT INTO public.comments(application_id,author_id,visibility,body) VALUES($1,$2,'participant','bypass')",[aid,staffIds[0]]),e=>e.code==='42501');
 }finally{await app.close();await runtime.end();await owner.end()}
});
