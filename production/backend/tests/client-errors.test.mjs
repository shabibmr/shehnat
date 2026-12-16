import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';

const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
const verify=async()=>({issuer:config.issuer,subject:'s',email:'a@example.invalid',emailVerified:true});
const headers={authorization:'Bearer x','content-type':'application/json'};
const poolFailing=code=>{const fail=async()=>{throw Object.assign(new Error('secret value'),{code})};return {query:fail,connect:async()=>({query:async sql=>{if(/^(BEGIN|ROLLBACK|COMMIT)/.test(sql))return {rows:[]};return fail()},release(){}})}};
const register=(app,payload,h=headers)=>app.inject({method:'POST',url:'/api/v1/auth/register',headers:h,payload});

test('malformed requests are client errors',async()=>{
 const app=await buildApp(config,poolFailing('XX000'),verify);
 try{
  const status=async(payload,h)=>{const r=await register(app,payload,h);return [r.statusCode,r.json().code]};
  assert.deepEqual(await status('{"firstName":'),[400,'invalid_request']);
  assert.deepEqual(await status(''),[400,'invalid_request']);
  assert.deepEqual(await status('x'.repeat(1024*1024+1)),[413,'payload_too_large']);
  assert.deepEqual(await status('a=b',{...headers,'content-type':'application/x-www-form-urlencoded'}),[415,'unsupported_media_type']);
  assert.deepEqual(await status({firstName:'   ',displayName:'A'}),[400,'invalid_request']);
 }finally{await app.close()}
});

test('database input errors are 400; other failures stay 500',async()=>{
 for(const [sqlState,expected] of [['22021',400],['22P05',400],['22003',400],['P0001',400],['XX000',500]]){
  const app=await buildApp(config,poolFailing(sqlState),verify);
  try{
   const r=await register(app,{firstName:'A',displayName:'B'});
   assert.equal(r.statusCode,expected,sqlState);
   assert.ok(!r.body.includes('secret value'));
  }finally{await app.close()}
 }
});
