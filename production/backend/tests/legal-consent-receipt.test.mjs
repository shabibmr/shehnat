import {test} from 'node:test';import assert from 'node:assert/strict';import {createHash,randomUUID} from 'node:crypto';import {Pool} from 'pg';import Fastify from 'fastify';import {registerLegalConsent,validateConsentReceipt,validateEffectiveLegalDocument,validateEffectiveConsent,validateConsentHistory} from '../dist/legal-consent.js';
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
  const makeRevision=async(revision,body)=>{
   const contentHash=createHash('sha256').update(body,'utf8').digest('hex');
   const id=(await owner.query("INSERT INTO public.legal_documents(code,locale,revision,title,body,content_hash,created_by) VALUES($1,'en',$2,'Synthetic CI only',$3,$4,$5) RETURNING id",[code,revision,body,contentHash,publisher])).rows[0].id;
   await owner.query("UPDATE public.legal_documents SET status='published',published_by=$2,effective_from=now()-interval '1 day' WHERE id=$1",[id,publisher]);
   return {legalDocumentId:id,contentHash};
  };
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
  await owner.query("UPDATE public.legal_documents SET status='retired',retired_at=now() WHERE id=$1",[first.legalDocumentId]);
  const second=await makeRevision(2,'Synthetic disposable consent revision two');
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
 }finally{await app.close();await runtime.end();await owner.end()}
});
