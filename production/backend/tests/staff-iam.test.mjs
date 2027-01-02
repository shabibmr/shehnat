import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';
const id='01900000-0000-7000-8000-000000000001';
const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
const url='/api/v1/staff/approvals/'+id+'/reviewers';
test('reviewer picker binds actor and request, denies customer and suspended accounts',async()=>{
 let actor={id,account_type:'staff',permissions:['application.review']};let calls=0;let deny=false;
 const pool={query:async(sql,args)=>{if(sql.includes('staff_eligible_reviewers')){calls++;assert.deepEqual(args,[id,id]);if(deny)throw Object.assign(new Error('denied'),{code:'42501'});return {rows:[{result:{items:[{id,email:'reviewer@example.invalid',username:null}],hasMore:false}}]}}return {rowCount:actor?1:0,rows:actor?[actor]:[]}}};
 const app=await buildApp(config,pool,async()=>({issuer:config.issuer,subject:'staff',emailVerified:true}));
 const inject=()=>app.inject({url,headers:{authorization:'Bearer test'}});
 try{assert.equal((await app.inject(url)).statusCode,401);let r=await inject();assert.equal(r.statusCode,200);assert.equal(r.headers['cache-control'],'no-store');assert.equal(r.json().items[0].id,id);
 deny=true;assert.equal((await inject()).statusCode,403);actor={id,account_type:'customer',permissions:['application.review']};assert.equal((await inject()).statusCode,403);actor=null;assert.equal((await inject()).statusCode,403);assert.equal(calls,2)}finally{await app.close()}
});

test('staff IAM rejects foreign identity and inconsistent directory projections',async()=>{
 const target='01900000-0000-7000-8000-000000000002';
 const item={id:target,email:'synthetic@example.invalid',username:null,display_name:null,status:'active',version:1,roles:['reviewer'],can_manage:true};
 let result={id,email:'owner@example.invalid',username:null,displayName:null,roles:['owner'],roleNames:['owner']};
 let count=1;
 const pool={query:async(sql,args)=>{
  if(sql.includes('FROM users u'))return {rowCount:1,rows:[{id,account_type:'staff',permissions:[]}]};
  assert.equal(args[0],id);return {rowCount:count,rows:[{result}]};
 }};
 const app=await buildApp(config,pool,async()=>({issuer:config.issuer,subject:'staff',emailVerified:true}));
 const get=url=>app.inject({url,headers:{authorization:'Bearer synthetic'}});
 const denied=async url=>{const res=await get(url);assert.equal(res.statusCode,503,res.body);assert.equal(res.json().code,'staff_projection_unavailable')};
 try{
  const self='/api/v1/staff/identity',dir='/api/v1/staff/directory?limit=1';
  assert.equal((await get(self)).statusCode,200);
  result={...result,id:target};await denied(self);
  result={...result,id};count=2;await denied(self);count=1;
  result={items:[item],hasMore:true,nextCursor:target};assert.equal((await get(dir)).statusCode,200);
  for(const bad of [{...result,nextCursor:id},{...result,items:[]},{...result,hasMore:false},{...result,items:[item,item]},{...result,items:[{...item,version:0}]}]){
   const good=result;result=bad;await denied(dir);result=good;
  }
  await denied(dir+'&after='+target);
  result={items:[item],hasMore:false,nextCursor:null};assert.equal((await get(dir)).statusCode,200);
 }finally{await app.close()}
});
test('staff management validates target and version before committing',async()=>{
 const target='01900000-0000-7000-8000-000000000002';const calls=[];
 let result={id:target,version:2};
 const client={query:async(sql,args)=>{
  if(sql.includes('owner_staff_manage')){calls.push('manage');assert.deepEqual(args,[id,target,1,'display_name','Test','Synthetic']);return {rowCount:1,rows:[{result}]}}
  calls.push(sql);return {rows:[]};
 },release(){calls.push('release')}};
 const pool={query:async()=>({rowCount:1,rows:[{id,account_type:'staff',permissions:[]}]}),connect:async()=>client};
 const app=await buildApp(config,pool,async()=>({issuer:config.issuer,subject:'staff',emailVerified:true}));
 const patch=()=>app.inject({method:'PATCH',url:'/api/v1/staff/directory/'+target,headers:{authorization:'Bearer synthetic'},payload:{version:1,action:'display_name',value:'Test',reason:'Synthetic'}});
 try{
  for(const bad of [{id,version:2},{id:target,version:1},{id:target,version:3},null]){
   result=bad;calls.length=0;const res=await patch();assert.equal(res.statusCode,503,res.body);
   assert.deepEqual(calls,['BEGIN ISOLATION LEVEL READ COMMITTED','manage','ROLLBACK','release']);
  }
  result={id:target,version:2};calls.length=0;const res=await patch();assert.equal(res.statusCode,200,res.body);
  assert.deepEqual(res.json(),result);assert.deepEqual(calls,['BEGIN ISOLATION LEVEL READ COMMITTED','manage','COMMIT','release']);
 }finally{await app.close()}
});
