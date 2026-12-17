import test from 'node:test';
import assert from 'node:assert/strict';
import Fastify from 'fastify';
import {buildApp} from '../dist/app.js';
import {adminDomainResponses as schemas} from '../dist/admin-read-contracts.js';
const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
const id='01900000-0000-7000-8000-000000000001';
const fixtures=[
 ['assignment',{id,status:'pending',assigned_to:null,version:2}],
 ['reopen',{applicationId:id,status:'returned',version:3,revision:1}],
 ['history',{items:[{id,step_id:id,actor_id:id,action:'assign',assignee_id:id,reason:null,created_at:'2026-01-01T00:00:00+00:00'}],hasMore:false,nextCursor:null,status:'pending',version:2}],
 ['kycCheck',{checkId:id,version:2}],
 ['kycDecision',{status:'pending',version:2}],
 ['kycDecision',{status:'approved',version:3,investorActivated:true}],
 ['managerExposure',{defaultExposureLimitCents:'9007199254740993',version:2}],
 ['managerDecision',{status:'pending',version:2}],
 ['managerDecision',{status:'approved',version:3,managerActivated:true,exposureLimitCents:'9007199254740993'}],
 ['managerDecision',{status:'rejected',version:3,managerActivated:false,exposureLimitCents:null}],
];
test('domain response serialization preserves exact existing payloads including omissions and text cents',async()=>{
 const app=Fastify();
 fixtures.forEach(([key,value],i)=>app.get('/fixture/'+i,{schema:{response:schemas[key]}},async()=>value));
 try{for(const [i,[key,value]] of fixtures.entries()){const r=await app.inject('/fixture/'+i);assert.equal(r.statusCode,200,key+' '+r.body);assert.deepEqual(r.json(),value,key)}}finally{await app.close()}
});
test('actual registered staff routes document their receipts and error envelope',async()=>{
 const app=await buildApp(config,{},async()=>{throw Error('unexpected auth')});
 try{await app.ready();const spec=app.swagger();for(const [method,path] of [
 ['post','/api/v1/staff/approvals/{id}/actions'],['post','/api/v1/staff/registrations/{id}/reopen'],
 ['get','/api/v1/staff/approvals/{id}/history'],['post','/api/v1/staff/kyc/{id}/checks'],
 ['post','/api/v1/staff/kyc/{id}/decision'],['patch','/api/v1/staff/settings/manager-default-exposure'],
 ['post','/api/v1/staff/manager-applications/{id}/decision']]){
 const responses=spec.paths[path][method].responses;assert.ok(responses['200'].content['application/json'].schema.required.length,path);
 for(const status of ['400','401','403','404','409','422','429','500','503'])assert.deepEqual(responses[status].content['application/json'].schema.required.slice().sort(),['code','requestId']);
 }}finally{await app.close()}
});
