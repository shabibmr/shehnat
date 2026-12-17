import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';
const id='01900000-0000-7000-8000-000000000001';
const before='01900000-0000-7000-8000-000000000002';
const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
test('approval history is authenticated and database authorization is authoritative',async()=>{
 let deny=false;
 const calls=[];
 const history={items:[],hasMore:false,nextCursor:null,status:'rejected',version:2};
 const pool={query:async(sql,args)=>{
  if(sql.includes('staff_approval_history')){
   calls.push(args);
   if(deny)throw Object.assign(new Error('denied'),{code:'42501'});
   return {rows:[{result:history}]};
  }
  return {rowCount:1,rows:[{id,account_type:'staff',permissions:['application.review']}]};
 }};
 const app=await buildApp(config,pool,async()=>({issuer:config.issuer,subject:'staff',emailVerified:true}));
 const url='/api/v1/staff/approvals/'+id+'/history';
 const get=path=>app.inject({url:path,headers:{authorization:'Bearer test'}});
 try{
  assert.equal((await app.inject(url)).statusCode,401);
  const first=await get(url);
  assert.equal(first.statusCode,200,first.body);
  assert.equal(first.headers['cache-control'],'no-store');
  assert.deepEqual(first.json(),history);
  const next=await get(url+'?before='+before);
  assert.equal(next.statusCode,200,next.body);
  assert.equal(next.headers['cache-control'],'no-store');
  assert.equal((await get(url+'?before=invalid')).statusCode,400);
  deny=true;
  assert.equal((await get(url+'?before='+before)).statusCode,403);
  assert.deepEqual(calls,[[id,id,null],[id,id,before],[id,id,before]]);
 }finally{await app.close()}
});
