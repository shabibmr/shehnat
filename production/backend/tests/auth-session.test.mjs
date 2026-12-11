import test from 'node:test';
import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {generateKeyPair,exportJWK,SignJWT} from 'jose';
import {verifier,actor,staff,registrationEligibility} from '../dist/auth.js';

test('signed JWT verifier rejects stale, future, expired, foreign and tampered tokens',async()=>{
 const {publicKey,privateKey}=await generateKeyPair('RS256');
 const jwk={...await exportJWK(publicKey),kid:'test-key',alg:'RS256',use:'sig'};
 const server=createServer((_req,res)=>{res.setHeader('Content-Type','application/json');res.end(JSON.stringify({keys:[jwk]}));});
 await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
 try{
  const issuer='https://securetoken.google.com/test-project',audience='test-project';
  const verify=verifier({issuer,audience,jwksUrl:'http://127.0.0.1:'+server.address().port+'/jwks',requireStaffMfa:true});
  const now=Math.floor(Date.now()/1000);
  const signed=async(overrides={})=>new SignJWT({sub:'synthetic-uid',iss:issuer,aud:audience,iat:now-600,exp:now+3600,email_verified:true,firebase:{sign_in_second_factor:'totp'},...overrides}).setProtectedHeader({alg:'RS256',kid:'test-key'}).sign(privateKey);
  const valid=await signed();
  assert.equal((await verify(valid)).secondFactor,'totp');
  assert.equal((await verify(valid)).requireStaffMfa,true);
  assert.equal((await verify(await signed({iat:now-890}))).subject,'synthetic-uid');
  for(const overrides of [{iat:now-901},{iat:now+60},{exp:now-1},{iss:'https://other.invalid'},{aud:'other-project'},{sub:''},{iat:undefined}]){
   await assert.rejects(verify(await signed(overrides)),e=>e.statusCode===401&&e.code==='invalid_token');
  }
  const parts=valid.split('.');parts[2]=(parts[2][0]==='A'?'B':'A')+parts[2].slice(1);
  await assert.rejects(verify(parts.join('.')),e=>e.statusCode===401);
  await assert.rejects(verify('invalid'),e=>e.statusCode===401);
  const req={headers:{authorization:'Bearer '+valid}};
  await assert.rejects(actor(req,{query:async()=>({rowCount:0,rows:[]})},verify),e=>e.statusCode===403&&e.code==='account_not_active');
  const customer=await actor(req,{query:async()=>({rowCount:1,rows:[{account_type:'customer',permissions:['application.review']}]})},verify);
  assert.throws(()=>staff(customer,'application.review'),e=>e.statusCode===403&&e.code==='staff_required');
 }finally{await new Promise(resolve=>server.close(resolve));}
});

test('registration eligibility is bound to verified identity and denies every existing account',async()=>{
 const req={headers:{authorization:'Bearer synthetic'}};
 const verify=async()=>({issuer:'issuer',subject:'uid',email:'test@example.invalid',emailVerified:true});
 for(const count of [0,1]){
  const pool={query:async(sql,args)=>{assert.deepEqual(args,['issuer','uid']);assert.ok(!sql.includes("status='active'"));return {rowCount:count,rows:[]}}};
  assert.deepEqual(await registrationEligibility(req,pool,verify),{eligible:count===0});
 }
 await assert.rejects(registrationEligibility(req,{query:async()=>{throw Error('must not query')}},async()=>({...await verify(),emailVerified:false})),e=>e.code==='verified_email_required');
});

test('unavailable JWKS denies authorization transiently and recovers without bypass',async()=>{
 const {publicKey,privateKey}=await generateKeyPair('RS256');
 const jwk={...await exportJWK(publicKey),kid:'outage-key',alg:'RS256',use:'sig'};
 let unavailable=true, malformed=null,queries=0;
 const server=createServer((_req,res)=>{
  if(unavailable){res.statusCode=503;res.end('unavailable');return}
  res.setHeader('Content-Type','application/json');res.end(malformed??JSON.stringify({keys:[jwk]}));
 });
 await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
 try{
  const issuer='https://securetoken.google.com/test-project',audience='test-project',now=Math.floor(Date.now()/1000);
  const verify=verifier({issuer,audience,jwksUrl:'http://127.0.0.1:'+server.address().port+'/jwks'});
  const valid=await new SignJWT({sub:'test-uid',iss:issuer,aud:audience,iat:now,exp:now+3600}).setProtectedHeader({alg:'RS256',kid:'outage-key'}).sign(privateKey);
  const req={headers:{authorization:'Bearer '+valid}};
  const pool={query:async()=>{queries++;return {rowCount:1,rows:[{id:'customer',account_type:'customer',party_id:'p',permissions:[]}]}}};
  await assert.rejects(actor(req,pool,verify),e=>e.statusCode===503&&e.code==='authentication_unavailable');
  assert.equal(queries,0);
  unavailable=false;
  for(const bad of ['not-json','{"keys":{}}','{"keys":[null]}','{"keys":[{}]}']){
   malformed=bad;
   await assert.rejects(actor(req,pool,verify),e=>e.statusCode===503&&e.code==='authentication_unavailable');
   assert.equal(queries,0);
  }
  malformed=null;
  assert.equal((await actor(req,pool,verify)).id,'customer');
  assert.equal(queries,1);
  await assert.rejects(verify('invalid'),e=>e.statusCode===401&&e.code==='invalid_token');
 }finally{await new Promise(resolve=>server.close(resolve))}
});
