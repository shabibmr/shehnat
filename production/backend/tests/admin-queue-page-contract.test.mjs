import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';
const id='01900000-0000-7000-8000-000000000001';
const stamp='2026-12-11T12:00:00.123456+00:00';
const after='2026-12-11T12:00:00.123455+00:00';
const itemFixture={id,subject_type:'identity_kyc',status:'pending',current_step_id:id,assigned_to:id,version:2,requested_at:stamp,step_name:'Review',applicant_name:null};
const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
test('queue page preserves exact cursor, scope and nullable applicant',async()=>{
 let args;let role='staff';let permissions=['application.review'];
 const item=itemFixture;
 const pool={query:async(sql,params)=>{
  if(sql.includes('FROM users u'))return {rowCount:1,rows:[{id,account_type:role,party_id:null,permissions}]};
  assert.match(sql,/staff_approval_queue_page/);args=params;
  return {rows:[{result:{items:[item],hasMore:true,nextCursor:{requestedAt:stamp,id}}}]};
 }};
 const app=await buildApp(config,pool,async()=>({issuer:config.issuer,subject:'test',emailVerified:true}));
 const headers={authorization:'Bearer test'};
 const url='/api/v1/staff/approval-queue';
 try{
  const q=new URLSearchParams({type:'identity_kyc',assignment:'mine',afterAt:after,afterId:id,limit:'1'});
  let res=await app.inject({url:url+'?'+q,headers});assert.equal(res.statusCode,200,res.body);assert.equal(res.headers['cache-control'],'no-store');
  assert.deepEqual(args,[id,'identity_kyc','mine',after,id,1]);assert.equal(res.json().nextCursor.requestedAt,stamp);assert.deepEqual(res.json().items,[item]);
  assert.equal((await app.inject({url:url+'?afterId='+id,headers})).statusCode,400);
  assert.equal((await app.inject({url:url+'?limit=101',headers})).statusCode,400);
  permissions=[];assert.equal((await app.inject({url,headers})).statusCode,403);
  role='customer';permissions=['application.review'];assert.equal((await app.inject({url,headers})).statusCode,403);
  assert.equal((await app.inject(url)).statusCode,401);
 }finally{await app.close();}
});

import {validateApprovalQueuePage} from '../dist/admin-queue.js';
test('queue rejects inconsistent continuation and duplicate rows',()=>{
 const item=itemFixture;
 const good={items:[item],hasMore:true,nextCursor:{requestedAt:stamp,id}};
 assert.equal(validateApprovalQueuePage(good,1),good);
 for(const bad of [{...good,nextCursor:null},{...good,nextCursor:{requestedAt:'2026-12-11T12:00:00Z',id}},{...good,hasMore:false},{...good,items:[]},{...good,items:[item,item]}])assert.throws(()=>validateApprovalQueuePage(bad,1),/invalid approval queue projection/);
 assert.throws(()=>validateApprovalQueuePage(good,2),/invalid approval queue projection/);
 assert.deepEqual(validateApprovalQueuePage({items:[],hasMore:false,nextCursor:null},1),{items:[],hasMore:false,nextCursor:null});
});

test('queue enforces exclusive microsecond ordering and server filter consistency',()=>{
 const id2='01900000-0000-7000-8000-000000000002';
 const next={...itemFixture,id:id2,requested_at:'2026-12-11T13:00:00.123456+01:00'};
 const good={items:[itemFixture,next],hasMore:false,nextCursor:null};
 const scope={actorId:id,query:{type:'identity_kyc',assignment:'mine',afterAt:after,afterId:id}};
 assert.equal(validateApprovalQueuePage(good,2,scope),good);
 for(const bad of [{...good,items:[next,itemFixture]},{...good,items:[{...itemFixture,status:'approved'}]},
  {...good,items:[{...itemFixture,assigned_to:null}]},{...good,items:[{...itemFixture,subject_type:'listing_review'}]},
  {...good,items:[{...itemFixture,version:0}]},{...good,items:[{...itemFixture,current_step_id:'bad'}]},
  {...good,items:[{...itemFixture,requested_at:'2026-02-30T12:00:00Z'}]},
  {...good,items:[{...itemFixture,requested_at:after}]}])
  assert.throws(()=>validateApprovalQueuePage(bad,2,scope),/invalid approval queue projection/);
 assert.throws(()=>validateApprovalQueuePage(good,101),/invalid approval queue projection/);
 assert.throws(()=>validateApprovalQueuePage(good,2,{...scope,query:{...scope.query,afterAt:stamp}}),/invalid approval queue projection/);
});
