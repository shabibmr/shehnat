import test from 'node:test';
import assert from 'node:assert/strict';
import Fastify from 'fastify';
import {buildApp} from '../dist/app.js';
import {adminTreasuryResponses as schemas} from '../dist/admin-read-contracts.js';
const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
const id='01900000-0000-7000-8000-000000000001',date='2026-01-01T00:00:00Z',amount='9007199254740993';
const request={id,listing_id:id,listing_version_id:id,request_type:'overdue_fill',amount_cents:amount,reason:'Synthetic',requested_by:id,status:'proposed',approval_request_id:id,created_at:date,overrun_request_id:null,approval_version:1,current_step_id:id,assigned_to:null};
const detail={id,listingId:id,status:'proposed',approvalStatus:'pending',version:1,amountCents:amount,remainingCents:amount,treasuryBalanceCents:'-9007199254740993',amountStillMatches:true,hasSufficientBalance:false,executionEnabled:false,contributionId:null,journalId:null,history:[{id,actor_id:id,action:'assign',assignee_id:id,reason:null,created_at:date}],hasMore:false,canCancel:false};
const fixtures=[
 ['overdue',{items:[{id,name:'Synthetic',live_at:date,remaining_cents:amount}]}],
 ['propose',{id,approvalRequestId:id,status:'proposed'},201],
 ['requests',{items:[request]}],['review',{status:'approved',version:2,assigned_to:null}],
 ['execute',{contributionId:id,journalId:id,replayed:false}],['execute',{contributionId:id,journalId:id,replayed:true}],
 ['detail',detail],['detail',{...detail,remainingCents:null,amountStillMatches:null,treasuryBalanceCents:null}],
 ['cancel',{id,status:'cancelled',version:2}],
 ['withdrawalList',{items:[{id,party_id:id,amount_cents:amount,status:'pending',version:1,bank_name_snapshot:null,bank_last_four_snapshot:null,created_at:date,finance_approved_by:null,owner_approved_by:null,hold_status:'active'}],hasMore:false,externalPayoutEnabled:false}],
 ['withdrawalDecision',{id,status:'approved',version:2}],
 ['withdrawalDecision',{id,status:'cancelled',version:3}],
 ['withdrawalAudit',{items:[{id,action:'withdrawal.cancel',createdAt:date,actorId:id,reason:'Synthetic',version:3}],hasMore:false}],
 ['withdrawalAudit',{items:[{id,action:'withdrawal.request',createdAt:date,actorId:id,reason:null,version:null}],hasMore:true}],
 ['expenseDecision',{id,status:'approved',version:2,journalId:null,replayed:false}],
 ['expenseDecision',{id,status:'paid',version:3,journalId:id,replayed:true}],
];
test('financial response serialization preserves exact cents, nulls and replay receipts',async()=>{
 const app=Fastify();fixtures.forEach(([key,value,status=200],i)=>app.get('/fixture/'+i,{schema:{response:schemas[key]}},async(req,reply)=>reply.code(status).send(value)));
 try{for(const [i,[key,value,status=200]] of fixtures.entries()){const r=await app.inject('/fixture/'+i);assert.equal(r.statusCode,status,key+' '+r.body);assert.deepEqual(r.json(),value,key)}}finally{await app.close()}
});
test('staff treasury, withdrawal and expense operations expose audited contracts',async()=>{
 const app=await buildApp(config,{},async()=>{throw Error('unexpected auth')});
 try{await app.ready();const spec=app.swagger();
 for(const [method,path,key] of [["get","/api/v1/staff/treasury/overdue","overdue"],["post","/api/v1/staff/treasury/requests","propose"],["get","/api/v1/staff/treasury/requests","requests"],["post","/api/v1/staff/treasury/requests/{id}/decision","review"],["post","/api/v1/staff/treasury/requests/{id}/execute","execute"],["get","/api/v1/staff/treasury/requests/{id}","detail"],["post","/api/v1/staff/treasury/requests/{id}/cancel","cancel"],["post","/api/v1/staff/withdrawals/{id}/decision","withdrawalDecision"],["get","/api/v1/staff/withdrawals/{id}/approval-history","withdrawalAudit"],["post","/api/v1/staff/expenses/{id}/decision","expenseDecision"],["get","/api/v1/staff/withdrawals","withdrawalList"]]){
 const responses=spec.paths[path][method].responses;const status=key==='propose'?'201':'200';
 assert.ok(responses[status].content['application/json'].schema.required.length,method+' '+path);
 for(const error of ['400','401','403','404','409','422','429','500','503'])assert.deepEqual(responses[error].content['application/json'].schema.required.slice().sort(),['code','requestId']);
 }
 // Do not apply a staff serialization change to the shared customer withdrawal route.
 assert.equal(spec.paths['/api/v1/me/withdrawals'].get.responses['200'].content,undefined);
 }finally{await app.close()}
});
