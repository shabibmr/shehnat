import test from 'node:test';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import Fastify from 'fastify';
import {registerLegalAdministration} from '../dist/legal-admin.js';

const id=n=>'00000000-0000-7000-8000-'+String(n).padStart(12,'0');
const author=id(1),reviewer=id(2),publisher=id(3),documentId=id(4),otherId=id(5);
const body='Review-only synthetic draft — café',title='Synthetic draft',contentHash=createHash('sha256').update(body,'utf8').digest('hex');
const base='/api/v1/staff/legal/documents',stamp='2026-12-16T00:00:00Z';
const draft={id:documentId,code:'synthetic',locale:'en',revision:1,title,contentHash,status:'draft',authorId:author,reviewerId:null,publisherId:null,effectiveFrom:null};
const states={create:'draft',edit:'draft',submit:'in_review',approve:'approved',reject:'rejected',publish:'published',retire:'retired'};
test('candidate legal administration HTTP routes bind write receipts inside transactions, preserve separation and reject corrupt evidence',async()=>{
 const app=Fastify();let who=author,type='staff',patch={},denied=false;const events=[],calls=[];
 const client={query:async sql=>{events.push(sql);return {rows:[]}},release:()=>{}};
 const pool={query:async()=>({rowCount:1,rows:[{id:who,account_type:type,party_id:null,permissions:[]}]}),connect:async()=>client};
 const port={
  command:async(c,a,command,key,requestId)=>{
   assert.equal(c,client);assert.equal(a,who);assert.equal(key,'synthetic-key');assert.ok(requestId);
   calls.push(command);if(denied)throw Object.assign(Error('denied'),{code:'42501'});
   const status=states[command.operation];
   const reviewed=['approved','rejected','published','retired'].includes(status);
   const published=['published','retired'].includes(status);
   return {...draft,status,actorId:a,operation:command.operation,contentHash:command.contentHash??command.expectedHash,title:command.title??title,reviewerId:reviewed?reviewer:null,publisherId:published?publisher:null,effectiveFrom:published?stamp:null,privateField:'omit',...patch};
  },
  list:async()=>({items:[{...draft,body,privateField:'omit'}],nextBefore:null}),
  detail:async()=>({...draft,body,privateField:'omit',...patch}),
  history:async()=>({documentId,items:[{id:otherId,documentId,actorId:author,revision:1,contentHash,operation:'create',occurredAt:stamp,privateField:'omit'}],nextBefore:null})
 };
 registerLegalAdministration(app,pool,async()=>({issuer:'synthetic',subject:'actor',emailVerified:true}),port);
 const inject=(method,url,payload)=>app.inject({method,url,headers:{authorization:'Bearer synthetic','idempotency-key':'synthetic-key'},...(payload?{payload}:{})});
 try{
  const create={code:'synthetic',locale:'en',title,body},binding={revision:1,contentHash};
  const created=await inject('POST',base,create);assert.equal(created.statusCode,200,created.body);assert.equal(created.json().contentHash,contentHash);assert.equal('privateField' in created.json(),false);assert.equal(created.headers['cache-control'],'no-store');
  assert.equal((await inject('PATCH',base+'/'+documentId,{...binding,title,body})).statusCode,200);
  assert.equal((await inject('POST',base+'/'+documentId+'/submit',binding)).statusCode,200);
  who=reviewer;
  for(const op of ['approve','reject'])assert.equal((await inject('POST',base+'/'+documentId+'/'+op,binding)).statusCode,200);
  who=publisher;
  for(const op of ['publish','retire'])assert.equal((await inject('POST',base+'/'+documentId+'/'+op,binding)).statusCode,200);
  assert.equal(events.filter(x=>x==='COMMIT').length,7);
  for(const bad of [{id:otherId},{revision:2},{contentHash:'0'.repeat(64)},{actorId:author},{reviewerId:author},{publisherId:reviewer},{status:'approved'}]){
   patch=bad;const rejected=await inject('POST',base+'/'+documentId+'/publish',binding);assert.equal(rejected.statusCode,503,rejected.body);assert.equal(events.at(-1),'ROLLBACK');
  }
  patch={};denied=true;assert.equal((await inject('POST',base+'/'+documentId+'/publish',binding)).statusCode,403);assert.equal(events.at(-1),'ROLLBACK');denied=false;
  type='customer';const count=calls.length;assert.equal((await inject('POST',base,create)).statusCode,403);assert.equal(calls.length,count);type='staff';
  who=author;assert.equal((await inject('POST',base,{...create,body:'\u0000'})).statusCode,400);assert.equal(calls.length,count);
  assert.equal((await inject('POST',base,{...create,actorId:publisher})).statusCode,400);assert.equal(calls.length,count);
  const list=await inject('GET',base);assert.equal(list.statusCode,200,list.body);assert.equal('body' in list.json().items[0],false);assert.equal('privateField' in list.json().items[0],false);
  const detail=await inject('GET',base+'/'+documentId);assert.equal(detail.statusCode,200,detail.body);assert.equal(detail.json().body,body);
  patch={body:'corrupt'};assert.equal((await inject('GET',base+'/'+documentId)).statusCode,503);patch={};
  const history=await inject('GET',base+'/'+documentId+'/history');assert.equal(history.statusCode,200,history.body);assert.equal('privateField' in history.json().items[0],false);
 }finally{await app.close()}
});
