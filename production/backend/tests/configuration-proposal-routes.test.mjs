import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';
const config={databaseUrl:'',issuer:'https://config-proposal-ci.invalid/',audience:'ci',jwksUrl:'https://config-proposal-ci.invalid/jwks',port:8080,swagger:false};
const id=n=>'00000000-0000-4000-8000-'+String(n).padStart(12,'0');
const owner=id(1),base=id(2),proposal=id(3),key=id(4),date='2026-12-14T00:00:00Z';
const settings={shareholderShareBps:7500,waiverStandInBps:2000,reserveShareBps:2500};
const command={requestId:key,baseId:base,baseRevision:2,changes:{shareholderShareBps:7501},reason:'Synthetic proposal',supersedesId:null};
const raw={id:proposal,revision:1,proposerId:owner,baseId:base,baseRevision:2,supersedesId:null,changes:command.changes,before:settings,after:{...settings,shareholderShareBps:7501,reserveShareBps:2499},reason:command.reason,createdAt:date,executionAuthority:false};
const root='/api/v1/staff/configuration/proposals';
async function fixture(){
 const calls=[];let deny=false;let wrongReceipt=false;
 const client={query:async(sql,args)=>{
  calls.push({sql,args});if(sql.startsWith('SELECT public.configuration_candidate_propose')){
   if(deny)throw Object.assign(Error('denied'),{code:'42501'});
   return {rows:[{result:wrongReceipt?{...raw,proposerId:id(9)}:raw}]};
  }return {rows:[]};
 },release(){}};
 const pool={connect:async()=>client,query:async(sql,args)=>{
  calls.push({sql,args});
  if(sql.includes('configuration_candidate_proposal_outcome'))return {rows:[{result:args[1]===key?{state:'recorded',receipt:wrongReceipt?{...raw,proposerId:id(9)}:raw,publicationAuthority:false}:{state:'not_observed',receipt:null,publicationAuthority:false}}]};
  if(sql.includes('configuration_candidate_current'))return {rows:[{result:{baseline:{id:base,revision:2,settings},reason:null,publicationAuthority:false}}]};
  if(sql.includes('configuration_candidate_history'))return {rows:[{result:{items:[{...raw,review:null,correctionId:null,publicationAuthority:false}],nextCursor:null}}]};
  return {rowCount:1,rows:[{id:owner,account_type:'staff',permissions:args?.[1]==='owner'?['settings.manage']:[]}]};
 }};
 const app=await buildApp(config,pool,async token=>({issuer:config.issuer,subject:token,emailVerified:true}));
 const call=(url,method='GET',payload,token='owner')=>app.inject({url,method,headers:{authorization:'Bearer '+token},...(payload?{payload}:{})});
 return {app,calls,call,setDenied:v=>deny=v,setWrong:v=>wrongReceipt=v};
}
test('owner baseline, history, and proposal serialization are exact and no-store',async()=>{
 const f=await fixture();try{
  const b=await f.call(root+'/baseline');assert.equal(b.statusCode,200,b.body);assert.equal(b.headers['cache-control'],'no-store');assert.deepEqual(b.json(),{baseline:{id:base,revision:2,settings},reason:null,publicationAuthority:false});
  const h=await f.call(root+'?limit=1');assert.equal(h.statusCode,200,h.body);assert.deepEqual(h.json().items[0].changes,[{key:'shareholderShareBps',before:7500,after:7501}]);assert.equal(h.json().items[0].review,null);
  const p=await f.call(root,'POST',command);assert.equal(p.statusCode,200,p.body);assert.deepEqual(p.json(),{id:proposal,revision:1,executionAuthority:false});assert.equal(p.headers['cache-control'],'no-store');
  assert.deepEqual(f.calls.find(x=>x.sql.includes('configuration_candidate_propose')).args,[owner,key,base,2,command.changes,command.reason,null]);assert.ok(f.calls.some(x=>x.sql==='COMMIT'));
 }finally{await f.app.close()}
});
test('deny non-owner scope, malformed input, SQL denial and unbound receipts',async()=>{
 const f=await fixture();try{
  assert.equal((await f.call(root+'/baseline','GET',undefined,'reviewer')).statusCode,403);
  for(const body of [{...command,actorId:id(9)},{...command,changes:{feeBps:10}},{...command,changes:{shareholderShareBps:'7501'}},{...command,changes:{}},{...command,requestId:'bad'}])assert.equal((await f.call(root,'POST',body)).statusCode,400);
  assert.equal((await f.call(root+'?limit=101')).statusCode,400);
  assert.equal(f.calls.filter(x=>x.sql.includes('configuration_candidate_propose')).length,0);
  f.setDenied(true);assert.equal((await f.call(root,'POST',command)).statusCode,403);
  f.setDenied(false);f.setWrong(true);assert.equal((await f.call(root,'POST',command)).statusCode,500);
  assert.equal(f.calls.filter(x=>x.sql==='ROLLBACK').length,2);
  assert.equal((await f.call(root+'/review','POST',command)).statusCode,404);
 }finally{await f.app.close()}
});
test('OpenAPI exposes proposal operations, not review or publication commands',async()=>{
 const f=await fixture();try{await f.app.ready();const paths=f.app.swagger().paths;
  for(const [method,path] of [['get',root+'/baseline'],['get',root],['post',root],['post',root+'/reconcile']])assert.ok(paths[path][method].responses['200'].content['application/json'].schema.required.length);
  assert.equal(paths[root+'/review'],undefined);assert.equal(paths[root+'/publish'],undefined);
 }finally{await f.app.close()}
});

test('read-only exact-command proposal reconciliation does not run mutation',async()=>{
 const f=await fixture();try{
  const recorded=await f.call(root+'/reconcile','POST',command);assert.equal(recorded.statusCode,200,recorded.body);assert.deepEqual(recorded.json(),{state:'recorded',receipt:{id:proposal,revision:1,executionAuthority:false},publicationAuthority:false});assert.equal(recorded.headers['cache-control'],'no-store');
  const missing=await f.call(root+'/reconcile','POST',{...command,requestId:id(8)});assert.equal(missing.statusCode,200,missing.body);assert.deepEqual(missing.json(),{state:'not_observed',receipt:null,publicationAuthority:false});
  assert.equal((await f.call(root+'/reconcile','POST',command,'reviewer')).statusCode,403);
  f.setWrong(true);assert.equal((await f.call(root+'/reconcile','POST',command)).statusCode,500);
  assert.equal(f.calls.filter(x=>x.sql.includes('configuration_candidate_propose(')||x.sql==='BEGIN').length,0);
 }finally{await f.app.close();}
});
