import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';
const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
const id='01900000-0000-7000-8000-000000000001';
test('server-generated request references correlate X-Request-ID and reject untrusted headers',async()=>{
 const pool={query:async(sql)=>{
  if(sql.includes('staff_approval_queue'))return {rows:[{result:[{id,subject_type:'identity_kyc',status:'pending',current_step_id:id,assigned_to:null,version:1,requested_at:'2026-01-01'}]}]};
  return {rowCount:1,rows:[{id,account_type:'staff',party_id:null,permissions:['application.review']}]};
 }};
 const app=await buildApp(config,pool,async()=>({issuer:config.issuer,subject:'staff',emailVerified:true}));
 try{
  await app.ready();
  const a=await app.inject({url:'/api/v1/staff/approvals',headers:{authorization:'Bearer test','x-request-id':'untrusted'}});
  assert.equal(a.statusCode,200);
  assert.ok(a.headers['x-request-id']);
  assert.notEqual(a.headers['x-request-id'],'untrusted');
  const b=await app.inject('/api/v1/staff/approvals');
  assert.equal(b.statusCode,401);
  assert.equal(b.json().requestId,b.headers['x-request-id']);
  assert.notEqual(a.headers['x-request-id'],b.headers['x-request-id']);
 }finally{await app.close()}
});
