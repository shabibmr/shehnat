import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';
const cfg={databaseUrl:'',issuer:'https://config-template-ci.invalid/',audience:'ci',jwksUrl:'https://config-template-ci.invalid/jwks',port:8080,swagger:false};
const id=n=>'00000000-0000-4000-8000-'+String(n).padStart(12,'0');
const owner=id(1),root='/api/v1/staff/configuration/templates';
const step={sequence:1,name:'Purchase',plannedDurationDays:2,stageId:id(5),verificationRequired:true};
const original={kind:'step',id:id(2),code:'standard_export',revision:1,name:'Original',status:'published',subjectType:null,items:[step],publicationAuthority:false};
const options={rolePermissions:[{roleId:id(10),roleName:'Reviewer',permissionId:id(11),permissionName:'Review'}],stages:[{id:step.stageId,number:1,name:'Purchase'}],subjects:['identity_kyc'],publicationAuthority:false};
const command={requestId:id(3),kind:'step',code:original.code,name:'New draft',subjectType:null,expected:original,items:[step],reason:'Synthetic template edit'};
const created={...original,id:id(4),revision:2,name:command.name,status:'draft'};
async function fixture(){
 const calls=[];let wrong=false;
 const client={query:async(sql,args)=>{calls.push({sql,args});return {rows:sql.includes('configuration_candidate_template_save')?[{result:wrong?{...created,status:'published'}:created}]:[]};},release(){}};
 const pool={connect:async()=>client,query:async(sql,args)=>{calls.push({sql,args});if(sql.includes('configuration_candidate_template_outcome'))return {rows:[{result:args[1]===command.requestId?{state:'recorded',receipt:wrong?{...created,status:'published'}:created,publicationAuthority:false}:{state:'not_observed',receipt:null,publicationAuthority:false}}]};if(sql.includes('configuration_candidate_template_options'))return {rows:[{result:options}]};if(sql.includes('configuration_candidate_template_read'))return {rows:[{result:original}]};return {rowCount:1,rows:[{id:owner,account_type:'staff',permissions:args?.[1]==='owner'?['settings.manage']:[]}]};}};
 const app=await buildApp(cfg,pool,async token=>({issuer:cfg.issuer,subject:token,emailVerified:true}));
 const call=(url,method='GET',payload,token='owner')=>app.inject({url,method,headers:{authorization:'Bearer '+token},...(payload?{payload}:{})});
 return {app,calls,call,wrong:v=>wrong=v};
}
test('template draft routes bind authenticated actor, exact snapshot and JSON array parameters',async()=>{
 const f=await fixture();try{
  const lookup=await f.call(root+'/options');assert.equal(lookup.statusCode,200,lookup.body);assert.equal(lookup.headers['cache-control'],'no-store');assert.deepEqual(lookup.json(),options);
  const read=await f.call(root+'/step/'+original.id);assert.equal(read.statusCode,200,read.body);assert.equal(read.headers['cache-control'],'no-store');assert.deepEqual(read.json(),original);
  const saved=await f.call(root+'/drafts','POST',command);assert.equal(saved.statusCode,200,saved.body);assert.deepEqual(saved.json(),created);assert.equal(saved.headers['cache-control'],'no-store');
  const call=f.calls.find(x=>x.sql.includes('configuration_candidate_template_save'));assert.deepEqual(call.args,[owner,command.requestId,command.kind,command.code,command.name,null,JSON.stringify(original),JSON.stringify(command.items),command.reason]);assert.ok(f.calls.some(x=>x.sql==='COMMIT'));
 }finally{await f.app.close();}
});
test('deny non-owner, malformed draft, mismatched receipt and publication',async()=>{
 const f=await fixture();try{
  assert.equal((await f.call(root+'/options','GET',undefined,'reviewer')).statusCode,403);
  assert.equal((await f.call(root+'/step/'+original.id,'GET',undefined,'reviewer')).statusCode,403);
  for(const body of [{...command,actorId:id(9)},{...command,items:[{...step,plannedDurationDays:1.5}]},{...command,items:[{...step,sequence:2}]},{...command,kind:'workflow'}])assert.equal((await f.call(root+'/drafts','POST',body)).statusCode,400);
  assert.equal(f.calls.filter(x=>x.sql.includes('configuration_candidate_template_save')).length,0);
  f.wrong(true);assert.equal((await f.call(root+'/drafts','POST',command)).statusCode,500);assert.ok(f.calls.some(x=>x.sql==='ROLLBACK'));
  assert.equal((await f.call(root+'/publish','POST',command)).statusCode,404);
 }finally{await f.app.close();}
});
test('template operations have concrete OpenAPI success schemas and no publication operation',async()=>{
 const f=await fixture();try{await f.app.ready();const p=f.app.swagger().paths;for(const [method,path] of [['get',root+'/options'],['get',root+'/{kind}/{id}'],['post',root+'/drafts'],['post',root+'/reconcile']])assert.ok(p[path][method].responses['200'].content['application/json'].schema.required.length);assert.equal(p[root+'/publish'],undefined);}finally{await f.app.close();}
});

// Both independently built packages use the exact same template contract.
test('Admin and backend template contract sources remain identical',async()=>{
 const {readFile}=await import('node:fs/promises');
 const backend=await readFile(new URL('../src/configuration-template-draft.ts',import.meta.url),'utf8');
 const admin=await readFile(new URL('../../admin/src/lib/configuration-template-draft.ts',import.meta.url),'utf8');
 assert.equal(admin,backend);
});

test('read-only exact-command template reconciliation does not save a draft',async()=>{
 const f=await fixture();try{
  const recorded=await f.call(root+'/reconcile','POST',command);assert.equal(recorded.statusCode,200,recorded.body);assert.deepEqual(recorded.json(),{state:'recorded',receipt:created,publicationAuthority:false});assert.equal(recorded.headers['cache-control'],'no-store');
  const missing=await f.call(root+'/reconcile','POST',{...command,requestId:id(8)});assert.equal(missing.statusCode,200,missing.body);assert.deepEqual(missing.json(),{state:'not_observed',receipt:null,publicationAuthority:false});
  assert.equal((await f.call(root+'/reconcile','POST',command,'reviewer')).statusCode,403);
  f.wrong(true);assert.equal((await f.call(root+'/reconcile','POST',command)).statusCode,500);
  assert.equal(f.calls.filter(x=>x.sql.includes('configuration_candidate_template_save(')||x.sql==='BEGIN').length,0);
 }finally{await f.app.close();}
});
