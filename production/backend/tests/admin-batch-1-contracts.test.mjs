import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';
const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'offline',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
const fail=async()=>{throw Error('Offline route inventory attempted DB or identity access')};
const expected=[
 ['get','/api/v1/staff/identity'],['get','/api/v1/staff/directory'],['patch','/api/v1/staff/directory/{id}'],
 ['get','/api/v1/staff/approval-queue'],['get','/api/v1/staff/deal-brokers'],
 ['get','/api/v1/staff/deal-brokers/{id}/exposure-history'],['patch','/api/v1/staff/deal-brokers/{id}/exposure'],
 ['patch','/api/v1/staff/deal-brokers/{id}/status'],['get','/api/v1/staff/audit-log'],['post','/api/v1/staff/audit-log/export'],
 ['get','/api/v1/staff/notifications'],['post','/api/v1/staff/notifications/{id}/read']
];
test('Batch 1 routes coexist with explicit success/error contracts and bearer auth',async()=>{
 const app=await buildApp(config,{query:fail,connect:fail},fail);
 try{await app.ready();const spec=app.swagger();for(const [method,path] of expected){
  const operation=spec.paths[path]?.[method];assert.ok(operation,method+' '+path);
  assert.deepEqual(operation.security,[{bearerAuth:[]}]);
  for(const status of ['200','400','401','403','500']){
   assert.ok(operation.responses[status]?.content?.['application/json']?.schema,method+' '+path+' '+status);
  }
 }}finally{await app.close();}
});
