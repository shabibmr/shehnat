import {test} from 'node:test';import assert from 'node:assert/strict';import {createHash,randomUUID} from 'node:crypto';import {Pool} from 'pg';import Fastify from 'fastify';import {registerLegalConsent,validateConsentReceipt,validateEffectiveLegalDocument,validateEffectiveConsent,validateConsentHistory,validateHistoricalLegalDocument,validateReviewedDisclosure} from '../dist/legal-consent.js';
const id='00000000-0000-7000-8000-000000000001',hash='a'.repeat(64),receipt={id,legalDocumentId:id,contentHash:hash,acceptedAt:'2026-01-01T00:00:00Z'};
test('consent receipt binds requested identity and exact body digest',()=>{assert.deepEqual(validateConsentReceipt({...receipt,internal:'private'},id,hash),receipt);for(const v of [null,{...receipt,id:'bad'},{...receipt,legalDocumentId:'00000000-0000-7000-8000-000000000002'},{...receipt,contentHash:'b'.repeat(64)},{...receipt,acceptedAt:'bad'}])assert.throws(()=>validateConsentReceipt(v,id,hash),/legal_content_unavailable/)});

const documentId='00000000-0000-7000-8000-00000000000a',stamp='2026-12-14T05:00:00.123456+00:00';
const body='Synthetic UTF-8 fixture — café العربية';
const digest=createHash('sha256').update(body,'utf8').digest('hex');
const identity={code:'test_agreement',locale:'en',revision:2,contentHash:digest};
const doc={id:documentId,...identity,title:'Synthetic test only',body,effectiveFrom:stamp};
const status={legalDocumentId:documentId,...identity,accepted:true,acceptedAt:stamp};
const row=n=>({id:'00000000-0000-7000-8000-'+String(n).padStart(12,'0'),legalDocumentId:documentId,...identity,acceptedAt:stamp});
test('effective document validates exact UTF-8 digest, identity and bounded content',()=>{
 assert.deepEqual(validateEffectiveLegalDocument({...doc,privateField:'omit'},doc.code,doc.locale),doc);
 for(const bad of [null,[],{...doc,id:'bad'},{...doc,code:'other'},{...doc,locale:'ar'},{...doc,revision:0},{...doc,revision:2.5},{...doc,revision:2147483648},{...doc,title:' '},{...doc,body:'changed'},{...doc,contentHash:'a'.repeat(64)},{...doc,effectiveFrom:'December 2026'}])assert.throws(()=>validateEffectiveLegalDocument(bad,doc.code,doc.locale),/legal_content_unavailable/);
 const big='é'.repeat(262145);
 assert.throws(()=>validateEffectiveLegalDocument({...doc,body:big,contentHash:createHash('sha256').update(big).digest('hex')},doc.code,doc.locale),/legal_content_unavailable/);
});
test('effective consent cannot serialize inconsistent acceptance or a foreign revision identity',()=>{
 assert.deepEqual(validateEffectiveConsent({...status,extra:'omit'},doc.code,doc.locale),status);
 const notAccepted={...status,accepted:false,acceptedAt:null};
 assert.deepEqual(validateEffectiveConsent(notAccepted,doc.code,doc.locale),notAccepted);
 for(const bad of [{...status,accepted:'true'},{...status,acceptedAt:null},{...status,accepted:false},{...status,acceptedAt:'2026-12-14'},{...status,code:'other'},{...status,locale:'ar'},{...status,contentHash:'bad'}])assert.throws(()=>validateEffectiveConsent(bad,doc.code,doc.locale),/legal_content_unavailable/);
});
test('consent history enforces bounded descending cursor and exact receipt metadata',()=>{
 const page={items:[row(3),row(2)],nextBefore:row(2).id};
 assert.deepEqual(validateConsentHistory({items:[{...row(3),userId:'omit'},row(2)],nextBefore:row(2).id},2,row(4).id),page);
 assert.deepEqual(validateConsentHistory({items:[],nextBefore:null},2),{items:[],nextBefore:null});
 for(const bad of [null,{items:[row(3),row(3)],nextBefore:null},{items:[row(4)],nextBefore:null},{items:[row(2),row(3)],nextBefore:null},{items:[row(3),row(2),row(1)],nextBefore:null},{items:[row(3)],nextBefore:row(3).id},{items:[row(3),row(2)],nextBefore:row(3).id},{items:[{...row(3),acceptedAt:'2026-12-14'}],nextBefore:null},{items:[{...row(3),legalDocumentId:'bad'}],nextBefore:null},{items:[row(3)]}])assert.throws(()=>validateConsentHistory(bad,2,row(4).id),/legal_content_unavailable/);
 for(const limit of [0,51,1.5])assert.throws(()=>validateConsentHistory(page,limit),/legal_content_unavailable/);
});
test('legal read handlers fail closed on missing or multiple rows and preserve no-store',async()=>{
 const app=Fastify();let resultRows=[{result:doc}];
 const actorId='00000000-0000-7000-8000-000000000009';
 const pool={query:async(sql,args)=>{
  if(sql.includes('FROM users u'))return {rowCount:1,rows:[{id:actorId,account_type:'customer',party_id:actorId,permissions:[]}]};
  if(sql.includes('read_effective_legal_document'))assert.deepEqual(args,[doc.code,doc.locale]);
  else if(sql.includes('read_own_effective_consent'))assert.deepEqual(args,[actorId,doc.code,doc.locale]);
  else if(sql.includes('list_own_legal_consents'))assert.deepEqual(args,[actorId,null,2]);
  else throw Error('unexpected SQL');
  return {rows:resultRows};
 }};
 registerLegalConsent(app,pool,async()=>({issuer:'synthetic',subject:'synthetic',emailVerified:true}));
 const routes=[['/api/v1/legal/'+doc.code+'?locale=en',doc],['/api/v1/me/consents/'+doc.code+'?locale=en',status],['/api/v1/me/consents?limit=2',{items:[row(3)],nextBefore:null}]];
 try{
  for(const [url,value] of routes){
   const inject=()=>app.inject({url,headers:{authorization:'Bearer synthetic'}});
   resultRows=[{result:value}];const good=await inject();assert.equal(good.statusCode,200,good.body);assert.equal(good.headers['cache-control'],'no-store');assert.deepEqual(good.json(),value);
   for(const bad of [[],[{result:value},{result:value}],[{result:null}]]){
    resultRows=bad;const rejected=await inject();assert.equal(rejected.statusCode,503,rejected.body);assert.equal(rejected.headers['cache-control'],'no-store');
   }
  }
 }finally{await app.close()}
});

const runtimeUrl=process.env.RESTRICTED_ONBOARDING_DATABASE_URL,ownerUrl=process.env.DATABASE_URL;
test('restricted legal HTTP lifecycle preserves immutable receipts, actor isolation and rollback',{skip:!runtimeUrl||!ownerUrl},async()=>{
 const owner=new Pool({connectionString:ownerUrl}),runtime=new Pool({connectionString:runtimeUrl});
 const app=Fastify(),issuer='https://legal-lifecycle-ci.invalid/',subject=randomUUID(),other=randomUUID();
 let corrupt=false,rollbacks=0;
 const wrapped=new Proxy(runtime,{get(target,key){
  if(key==='connect')return async()=>{const client=await target.connect();return new Proxy(client,{get(c,k){
   if(k==='query')return async(sql,...args)=>{
    const r=await c.query(sql,...args);
    if(sql==='ROLLBACK')rollbacks++;
    if(corrupt&&typeof sql==='string'&&sql.includes('accept_effective_legal_document')){
     corrupt=false;return {...r,rows:[{result:{...r.rows[0].result,legalDocumentId:randomUUID()}}]};
    }
    return r;
   };
   const v=Reflect.get(c,k,c);return typeof v==='function'?v.bind(c):v;
  }})};
  const v=Reflect.get(target,key,target);return typeof v==='function'?v.bind(target):v;
 }});
 registerLegalConsent(app,wrapped,async token=>({issuer,subject:token,emailVerified:true}));
 const code='synthetic-'+randomUUID(),key=randomUUID();
 const request=(method,url,token,payload,idempotency)=>app.inject({method,url,headers:{...(token?{authorization:'Bearer '+token}:{}),...(idempotency?{'idempotency-key':idempotency}:{})},...(payload?{payload}:{})});
 try{
  const createUser=async(token,type)=>(await owner.query("INSERT INTO public.users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'!ci',$2,'active',$3,$4) RETURNING id",[token+'@example.invalid',type,issuer,token])).rows[0].id;
  const publisher=await createUser(randomUUID(),'staff'),actorId=await createUser(subject,'customer'),otherId=await createUser(other,'customer');
  await owner.query("INSERT INTO public.user_roles(user_id,role_id) SELECT $1,id FROM public.roles WHERE code='owner'",[publisher]);
  // Exercise the accepted operator-only commands on disposable CI data, not direct document writes.
  const admin=async(actor,operation,payload,key)=> (await owner.query(
   'SELECT public.legal_admin_command($1,$2,$3::jsonb,$4,$5) result',
   [actor,operation,JSON.stringify(payload),key,randomUUID()])).rows[0].result;
  const makeRevision=async(revision,body)=>{
   const contentHash=createHash('sha256').update(body,'utf8').digest('hex');
   const payload={code,locale:'en',title:'Synthetic CI only',body},draftKey=randomUUID();
   const draft=await admin(publisher,'legal.draft',payload,draftKey);
   assert.equal(draft.operation,'legal.draft');
   assert.deepEqual(await admin(publisher,'legal.draft',payload,draftKey),draft);
   await assert.rejects(admin(publisher,'legal.draft',{...payload,body:body+' changed'},draftKey),e=>e.code==='40001');
   const id=draft.id,publication={documentId:id,contentHash},publishKey=randomUUID();
   const unpublished=(await owner.query('SELECT status,revision FROM public.legal_documents WHERE id=$1',[id])).rows[0];
   assert.deepEqual(unpublished,{status:'draft',revision});
   await assert.rejects(admin(otherId,'legal.publish',publication,randomUUID()),e=>e.code==='42501');
   await assert.rejects(admin(publisher,'legal.publish',{...publication,contentHash:'0'.repeat(64)},randomUUID()),e=>e.code==='40001');
   const published=await admin(publisher,'legal.publish',publication,publishKey);
   assert.deepEqual(published,{id,operation:'legal.publish'});
   assert.deepEqual(await admin(publisher,'legal.publish',publication,publishKey),published);
   assert.equal((await owner.query('SELECT count(*)::int n FROM public.audit_logs WHERE entity_id=$1 AND actor_id=$2 AND action IN (\'legal.draft.create\',\'legal.publish\')',[id,publisher])).rows[0].n,2);
   return {legalDocumentId:id,contentHash};
  };
  // P01–P03: runtime must not acquire operator administration privileges.
  for(const signature of [
   'public.create_legal_document_draft(uuid,text,text,text,text,text)',
   'public.publish_legal_document_draft(uuid,uuid,text,text)',
   'public.legal_admin_command(uuid,text,jsonb,text,text)'
  ]){
   const acl=await runtime.query('SELECT has_function_privilege(current_user,$1,\'EXECUTE\') allowed',[signature]);
   assert.equal(acl.rows[0].allowed,false,signature);
  }
  const first=await makeRevision(1,'Synthetic disposable consent revision one — café');
  const effective='/api/v1/legal/'+code+'?locale=en',current='/api/v1/me/consents/'+code+'?locale=en',history='/api/v1/me/consents',accept='/api/v1/me/consents';
  const published=await request('GET',effective);assert.equal(published.statusCode,200,published.body);assert.equal(published.json().id,first.legalDocumentId);assert.equal(published.json().contentHash,first.contentHash);
  const before=await request('GET',current,subject);assert.equal(before.statusCode,200,before.body);assert.equal(before.json().accepted,false);assert.equal(before.json().acceptedAt,null);
  const counts=async()=>(await owner.query("SELECT (SELECT count(*)::int FROM public.user_consents WHERE user_id=$1) consents,(SELECT count(*)::int FROM public.audit_logs WHERE actor_id=$1 AND action='legal.accept') audits,(SELECT count(*)::int FROM public.idempotency_keys WHERE actor_id=$1 AND operation='legal.accept') receipts",[actorId])).rows[0];
  assert.deepEqual(await counts(),{consents:0,audits:0,receipts:0});
  corrupt=true;
  const denied=await request('POST',accept,subject,first,key);assert.equal(denied.statusCode,503,denied.body);assert.equal(rollbacks,1);assert.deepEqual(await counts(),{consents:0,audits:0,receipts:0});
  const [a,b]=await Promise.all([request('POST',accept,subject,first,key),request('POST',accept,subject,first,key)]);
  assert.equal(a.statusCode,200,a.body);assert.equal(b.statusCode,200,b.body);assert.deepEqual(a.json(),b.json());assert.equal(a.json().legalDocumentId,first.legalDocumentId);
  assert.deepEqual(await counts(),{consents:1,audits:1,receipts:1});
  const conflict=await request('POST',accept,subject,{...first,contentHash:'0'.repeat(64)},key);assert.equal(conflict.statusCode,409,conflict.body);
  const otherCurrent=await request('GET',current,other);assert.equal(otherCurrent.statusCode,200,otherCurrent.body);assert.equal(otherCurrent.json().accepted,false);
  const otherHistory=await request('GET',history,other);assert.equal(otherHistory.statusCode,200,otherHistory.body);assert.deepEqual(otherHistory.json(),{items:[],nextBefore:null});
  const second=await makeRevision(2,'Synthetic disposable consent revision two');
  const versions=(await owner.query('SELECT id,revision,status FROM public.legal_documents WHERE code=$1 AND locale=$2 ORDER BY revision',[code,'en'])).rows;
  assert.deepEqual(versions,[{id:first.legalDocumentId,revision:1,status:'retired'},{id:second.legalDocumentId,revision:2,status:'published'}]);
  const effectiveSecond=await request('GET',effective);assert.equal(effectiveSecond.statusCode,200,effectiveSecond.body);assert.equal(effectiveSecond.json().id,second.legalDocumentId);assert.equal(effectiveSecond.json().contentHash,second.contentHash);
  const newCurrent=await request('GET',current,subject);assert.equal(newCurrent.statusCode,200,newCurrent.body);assert.equal(newCurrent.json().legalDocumentId,second.legalDocumentId);assert.equal(newCurrent.json().accepted,false);
  const retired=await request('POST',accept,subject,first,randomUUID());assert.equal(retired.statusCode,409,retired.body);
  const replay=await request('POST',accept,subject,first,key);assert.equal(replay.statusCode,200,replay.body);assert.deepEqual(replay.json(),a.json());
  const accepted=await request('POST',accept,subject,second,randomUUID());assert.equal(accepted.statusCode,200,accepted.body);assert.equal(accepted.json().legalDocumentId,second.legalDocumentId);
  assert.deepEqual(await counts(),{consents:2,audits:2,receipts:2});
  const page1=await request('GET',history+'?limit=1',subject);assert.equal(page1.statusCode,200,page1.body);assert.equal(page1.json().items.length,1);assert.ok(page1.json().nextBefore);
  const page2=await request('GET',history+'?limit=1&before='+page1.json().nextBefore,subject);assert.equal(page2.statusCode,200,page2.body);assert.equal(page2.json().nextBefore,null);
  assert.deepEqual(new Set([page1.json().items[0].legalDocumentId,page2.json().items[0].legalDocumentId]),new Set([first.legalDocumentId,second.legalDocumentId]));
  assert.equal('body' in page2.json().items[0],false);
  await owner.query("UPDATE public.users SET status='suspended' WHERE id=$1",[actorId]);
  assert.equal((await request('GET',history,subject)).statusCode,403);
  assert.equal((await request('POST',accept,subject,first,key)).statusCode,403);
  assert.equal((await request('GET',history,other)).statusCode,200);
  assert.equal((await owner.query('SELECT count(*)::int n FROM public.user_consents WHERE user_id=$1',[otherId])).rows[0].n,0);
  await assert.rejects(runtime.query("INSERT INTO public.user_consents(user_id,legal_document_id,request_id) VALUES($1,$2,'bypass')",[otherId,second.legalDocumentId]),e=>e.code==='42501');
  await assert.rejects(runtime.query("SELECT public.legal_admin_command(NULL,NULL,NULL,NULL,NULL)"),e=>e.code==='42501');
 }finally{await app.close();await runtime.end();await owner.end()}
});

test('consent receipt uses canonical persisted UUIDs and digest while permitting equivalent request UUID case',()=>{
 const valid={id:'00000000-0000-7000-8000-00000000000a',legalDocumentId:'00000000-0000-7000-8000-00000000000b',contentHash:digest,acceptedAt:stamp};
 assert.deepEqual(validateConsentReceipt(valid,valid.legalDocumentId.toUpperCase(),digest),valid);
 for(const bad of [{...valid,id:valid.id.toUpperCase()},{...valid,legalDocumentId:valid.legalDocumentId.toUpperCase()},{...valid,contentHash:'invalid'}])assert.throws(()=>validateConsentReceipt(bad,valid.legalDocumentId,bad.contentHash),/legal_content_unavailable/);
});

test('restricted legal publication and acceptance serialize against retirement and actor suspension',{skip:!runtimeUrl||!ownerUrl},async()=>{
 const owner=new Pool({connectionString:ownerUrl}),runtime=new Pool({connectionString:runtimeUrl});
 let operator,customer,pending;
 const family='synthetic-race-'+randomUUID();
 const digest=body=>createHash('sha256').update(body,'utf8').digest('hex');
 const command=async(client,actor,operation,payload,key=randomUUID())=>(await client.query(
  'SELECT public.legal_admin_command($1,$2,$3::jsonb,$4,$5) result',
  [actor,operation,JSON.stringify(payload),key,randomUUID()])).rows[0].result;
 const accept=async(client,actor,document,key)=>(await client.query(
  'SELECT public.accept_effective_legal_document($1,$2,$3,$4,$5) result',
  [actor,document.id,document.hash,key,randomUUID()])).rows[0].result;
 const settle=promise=>promise.then(value=>({value}),error=>({error}));
 const begin=async client=>{await client.query('BEGIN ISOLATION LEVEL READ COMMITTED');await client.query("SET LOCAL lock_timeout='8s'");await client.query("SET LOCAL statement_timeout='12s'")};
 const blockedBy=async(waiter,holder)=>{
  const deadline=Date.now()+4000;
  while(Date.now()<deadline){
   const {rows}=await owner.query('SELECT $2::integer=ANY(pg_blocking_pids($1::integer)) blocked',[waiter,holder]);
   if(rows[0].blocked)return;
   await new Promise(resolve=>setTimeout(resolve,25));
  }
  assert.fail('expected actual PostgreSQL lock wait between isolated fixture sessions');
 };
 try{
  operator=await owner.connect();customer=await runtime.connect();
  const operatorPid=(await operator.query('SELECT pg_backend_pid() pid')).rows[0].pid;
  const customerPid=(await customer.query('SELECT pg_backend_pid() pid')).rows[0].pid;
  const createUser=async type=>(await owner.query("INSERT INTO public.users(email,password_hash,account_type,status) VALUES($1,'!ci',$2,'active') RETURNING id",[randomUUID()+'@example.invalid',type])).rows[0].id;
  const publisher=await createUser('staff'),actorId=await createUser('customer'),nonowner=await createUser('staff');
  await owner.query("INSERT INTO public.user_roles(user_id,role_id) SELECT $1,id FROM public.roles WHERE code='owner'",[publisher]);
  const draft=async body=>{
   const payload={code:family,locale:'en',title:'Synthetic CI concurrency',body};
   const result=await command(owner,publisher,'legal.draft',payload);
   return {id:result.id,hash:digest(body)};
  };
  // Actual concurrent draft creation must serialize revision allocation, not assume promise order.
  const candidates=await Promise.all([draft('Synthetic concurrent draft A'),draft('Synthetic concurrent draft B')]);
  const revisions=(await owner.query('SELECT id,revision FROM public.legal_documents WHERE code=$1 ORDER BY revision',[family])).rows;
  assert.deepEqual(revisions.map(r=>r.revision),[1,2]);
  const [first,second]=revisions.map(r=>candidates.find(d=>d.id===r.id));
  const third=await draft('Synthetic successor');
  const publication=document=>({documentId:document.id,contentHash:document.hash});
  const publish=(client,document)=>command(client,publisher,'legal.publish',publication(document));
  await assert.rejects(command(owner,nonowner,'legal.publish',publication(first)),e=>e.code==='42501');
  await publish(owner,first);
  const counts=async()=>(await owner.query(
   "SELECT (SELECT count(*)::int FROM public.user_consents WHERE user_id=$1) consents,(SELECT count(*)::int FROM public.audit_logs WHERE actor_id=$1 AND action='legal.accept') audits,(SELECT count(*)::int FROM public.idempotency_keys WHERE actor_id=$1 AND operation='legal.accept') receipts",[actorId])).rows[0];
  const zero={consents:0,audits:0,receipts:0},one={consents:1,audits:1,receipts:1};
  assert.deepEqual(await counts(),zero);
  // Publication wins: acceptance must wait for retirement, then fail without persistent effects.
  await begin(operator);
  await publish(operator,second);
  await begin(customer);
  pending=settle(accept(customer,actorId,first,randomUUID()));
  await blockedBy(customerPid,operatorPid);
  await operator.query('COMMIT');
  const stale=await pending;pending=undefined;
  assert.equal(stale.error?.code,'40001');
  await customer.query('ROLLBACK');
  assert.deepEqual(await counts(),zero);
  // Acceptance wins: publication must wait until the historical receipt is durably committed.
  const acceptedKey=randomUUID();
  await begin(customer);
  const accepted=await accept(customer,actorId,second,acceptedKey);
  assert.equal(accepted.legalDocumentId,second.id);
  await begin(operator);
  pending=settle(publish(operator,third));
  await blockedBy(operatorPid,customerPid);
  await customer.query('COMMIT');
  const publicationResult=await pending;pending=undefined;
  if(publicationResult.error)throw publicationResult.error;
  assert.deepEqual(publicationResult.value,{id:third.id,operation:'legal.publish'});
  await operator.query('COMMIT');
  assert.deepEqual(await counts(),one);
  assert.deepEqual(await accept(customer,actorId,second,acceptedKey),accepted);
  await assert.rejects(accept(customer,actorId,second,randomUUID()),e=>e.code==='40001');
  const current=(await customer.query('SELECT public.read_own_effective_consent($1,$2,$3) result',[actorId,family,'en'])).rows[0].result;
  assert.equal(current.legalDocumentId,third.id);assert.equal(current.accepted,false);assert.equal(current.acceptedAt,null);
  assert.deepEqual(await counts(),one);
  // Suspension wins: actual active-user recheck after the lock wait rejects even a valid revision.
  await begin(operator);
  await operator.query("UPDATE public.users SET status='suspended' WHERE id=$1",[actorId]);
  await begin(customer);
  pending=settle(accept(customer,actorId,third,randomUUID()));
  await blockedBy(customerPid,operatorPid);
  await operator.query('COMMIT');
  const suspended=await pending;pending=undefined;
  assert.equal(suspended.error?.code,'42501');
  await customer.query('ROLLBACK');
  await assert.rejects(accept(customer,actorId,second,acceptedKey),e=>e.code==='42501');
  assert.deepEqual(await counts(),one);
  assert.deepEqual((await owner.query('SELECT revision,status FROM public.legal_documents WHERE code=$1 ORDER BY revision',[family])).rows,[{revision:1,status:'retired'},{revision:2,status:'retired'},{revision:3,status:'published'}]);
 }finally{
  // Roll back the lock holder first if a race assertion fails, then settle both transactions.
  await Promise.allSettled([operator?.query('ROLLBACK'),customer?.query('ROLLBACK')]);
  if(pending)await pending;
  operator?.release();customer?.release();
  await Promise.all([owner.end(),runtime.end()]);
 }
});

test('historical legal body is bound to immutable acceptance identity, revision and digest',()=>{
 const accepted=row(3);
 assert.deepEqual(validateHistoricalLegalDocument({...doc,privateField:'omit'},accepted),doc);
 const otherBody='Different internally consistent body';
 const otherDigest=createHash('sha256').update(otherBody,'utf8').digest('hex');
 for(const bad of [
  {...doc,id:row(4).id},{...doc,revision:3},{...doc,code:'other'},
  {...doc,locale:'ar'},{...doc,body:otherBody},{...doc,body:otherBody,contentHash:otherDigest}
 ])assert.throws(()=>validateHistoricalLegalDocument(bad,accepted),/legal_content_unavailable/);
 for(const bad of [null,[],{...accepted,id:'invalid'},{...accepted,legalDocumentId:'invalid'},
  {...accepted,acceptedAt:'invalid'},{...accepted,contentHash:otherDigest},{...accepted,revision:0}
 ])assert.throws(()=>validateHistoricalLegalDocument(doc,bad),/legal_content_unavailable/);
});

test('reviewed disclosure requires exact current accepted revision and digest, not historical evidence',()=>{
 const reviewed={legalDocumentId:documentId,...identity};
 assert.deepEqual(validateReviewedDisclosure(reviewed,{...status,privateField:'omit'}),{...reviewed,acceptedAt:stamp});
 for(const bad of [{...status,accepted:false,acceptedAt:null},{...status,revision:3},{...status,legalDocumentId:row(4).id},{...status,contentHash:'b'.repeat(64)},{...status,code:'other'},{...status,locale:'ar'},row(3),null])assert.throws(()=>validateReviewedDisclosure(reviewed,bad),/legal_content_unavailable/);
 for(const bad of [null,{...reviewed,legalDocumentId:'bad'},{...reviewed,revision:0},{...reviewed,contentHash:'bad'}])assert.throws(()=>validateReviewedDisclosure(bad,status),/legal_content_unavailable/);
});
