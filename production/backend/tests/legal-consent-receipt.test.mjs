import {test} from 'node:test';import assert from 'node:assert/strict';import {createHash} from 'node:crypto';import Fastify from 'fastify';import {registerLegalConsent,validateConsentReceipt,validateEffectiveLegalDocument,validateEffectiveConsent,validateConsentHistory} from '../dist/legal-consent.js';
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
