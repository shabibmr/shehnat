import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';
const id='01900000-0000-7000-8000-000000000001';
const stamp='2026-12-11T12:00:00.123456+00:00';
const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
test('queue page preserves exact cursor, scope and nullable applicant',async()=>{
 let args;let role='staff';let permissions=['application.review'];
 const item={id,subject_type:'identity_kyc',status:'pending',current_step_id:id,assigned_to:null,version:2,requested_at:stamp,step_name:'Review',applicant_name:null};
 const pool={query:async(sql,params)=>{
  if(sql.includes('FROM users u'))return {rowCount:1,rows:[{id,account_type:role,party_id:null,permissions}]};
  assert.match(sql,/staff_approval_queue_page/);args=params;
  return {rows:[{result:{items:[item],hasMore:true,nextCursor:{requestedAt:stamp,id}}}]};
 }};
 const app=await buildApp(config,pool,async()=>({issuer:config.issuer,subject:'test',emailVerified:true}));
 const headers={authorization:'Bearer test'};
 const url='/api/v1/staff/approval-queue';
 try{
  const q=new URLSearchParams({type:'identity_kyc',assignment:'mine',afterAt:stamp,afterId:id,limit:'10'});
  let res=await app.inject({url:url+'?'+q,headers});assert.equal(res.statusCode,200,res.body);assert.equal(res.headers['cache-control'],'no-store');
  assert.deepEqual(args,[id,'identity_kyc','mine',stamp,id,10]);assert.equal(res.json().nextCursor.requestedAt,stamp);assert.deepEqual(res.json().items,[item]);
  assert.equal((await app.inject({url:url+'?afterId='+id,headers})).statusCode,400);
  assert.equal((await app.inject({url:url+'?limit=101',headers})).statusCode,400);
  permissions=[];assert.equal((await app.inject({url,headers})).statusCode,403);
  role='customer';permissions=['application.review'];assert.equal((await app.inject({url,headers})).statusCode,403);
  assert.equal((await app.inject(url)).statusCode,401);
 }finally{await app.close();}
});
