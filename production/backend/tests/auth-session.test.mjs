import test from 'node:test';
import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {generateKeyPair,exportJWK,SignJWT} from 'jose';
import {verifier,actor,staff,identity,registrationEligibility,recoverRegistrationOutcome} from '../dist/auth.js';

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
  for(const overrides of [{iat:now-901},{iat:now+60},{exp:now-1},{iss:'https://other.invalid'},{aud:'other-project'},{sub:''},{iat:undefined},{iat:now+20,exp:now+10},{auth_time:now},{auth_time:'invalid'},{auth_time:-1}]){
   await assert.rejects(verify(await signed(overrides)),e=>e.statusCode===401&&e.code==='invalid_token');
  }
  assert.equal((await verify(await signed({auth_time:now-86400}))).subject,'synthetic-uid');
  const parts=valid.split('.');parts[2]=(parts[2][0]==='A'?'B':'A')+parts[2].slice(1);
  await assert.rejects(verify(parts.join('.')),e=>e.statusCode===401);
  await assert.rejects(verify('invalid'),e=>e.statusCode===401);
  const req={headers:{authorization:'Bearer '+valid}};
  await assert.rejects(actor(req,{query:async()=>({rowCount:0,rows:[]})},verify),e=>e.statusCode===403&&e.code==='account_not_active');
  const staffRow={id:'01900000-0000-7000-8000-000000000001',account_type:'staff',party_id:null,permissions:['application.review']};
  let currentPermissions=staffRow.permissions;
  const staffPool={query:async()=>({rowCount:1,rows:[{...staffRow,permissions:currentPermissions}]})};
  const resolveStaff=async (token=valid)=>actor({headers:{authorization:'Bearer '+token}},staffPool,verify);
  staff(await resolveStaff(),'application.review');
  for(const firebase of [undefined,{sign_in_second_factor:'phone'}]){
   await assert.rejects(resolveStaff(await signed({firebase})),e=>e.statusCode===403&&e.code==='staff_mfa_required');
  }
  currentPermissions=[];
  const revoked=await resolveStaff();
  assert.throws(()=>staff(revoked,'application.review'),e=>e.statusCode===403&&e.code==='forbidden');
  const customer=await actor(req,{query:async()=>({rowCount:1,rows:[{id:'01900000-0000-7000-8000-000000000001',account_type:'customer',party_id:'01900000-0000-7000-8000-000000000002',permissions:['application.review']}]})},verify);
  assert.throws(()=>staff(customer,'application.review'),e=>e.statusCode===403&&e.code==='staff_required');
 }finally{await new Promise(resolve=>server.close(resolve));}
});

test('registration eligibility is bound to verified identity and denies every existing account',async()=>{
 const req={headers:{authorization:'Bearer synthetic'}};
 const verify=async()=>({issuer:'issuer',subject:'uid',email:'test@example.invalid',emailVerified:true});
 for(const count of [0,1]){
  const pool={query:async(sql,args)=>{assert.deepEqual(args,['issuer','uid']);assert.ok(!sql.includes("status='active'"));return {rowCount:count,rows:count?[{'?column?':1}]:[]}}};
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

test('malformed bearer framing and ambiguous actor rows fail closed before authorization',async()=>{
 let verifies=0,queries=0;
 const verify=async()=>{verifies++;return {issuer:'issuer',subject:'uid',emailVerified:true}};
 for(const authorization of [undefined,'Bearer ','Bearer  synthetic','Bearer synthetic extra','Bearer synthetic,other','Basic synthetic']){
  await assert.rejects(identity({headers:{authorization}},verify),e=>e.statusCode===401&&e.code==='authentication_required');
 }
 assert.equal(verifies,0);
 const req={headers:{authorization:'Bearer synthetic'}};
 const row={id:'synthetic',account_type:'staff',permissions:['application.approve']};
 await assert.rejects(actor(req,{query:async()=>{queries++;return {rowCount:2,rows:[row,row]}}},verify),e=>e.statusCode===503&&e.code==='authentication_unavailable');
 assert.equal(queries,1);
 assert.equal(verifies,1);
});


test('staff actor lookup denies authorization when the current account store is unavailable',async()=>{
 const req={headers:{authorization:'Bearer synthetic'}};
 const verify=async()=>({issuer:'issuer',subject:'uid',emailVerified:true,requireStaffMfa:true,secondFactor:'totp'});
 const pool={query:async()=>{throw Error('database unavailable')}};
 await assert.rejects(actor(req,pool,verify),e=>e.statusCode===503&&e.code==='authentication_unavailable');
});

test('inconsistent actor lookup cannot be interpreted as an inactive account or a valid actor',async()=>{
 const req={headers:{authorization:'Bearer synthetic'}};
 const verify=async()=>({issuer:'issuer',subject:'uid',emailVerified:true});
 for(const result of [{rowCount:0,rows:[{account_type:'staff',permissions:[]}]},{rowCount:null,rows:[]},{rowCount:1,rows:[]},{rowCount:2,rows:[]}]){
  await assert.rejects(actor(req,{query:async()=>result},verify),e=>e.statusCode===503&&e.code==='authentication_unavailable');
 }
 await assert.rejects(actor(req,{query:async()=>({rowCount:0,rows:[]})},verify),e=>e.statusCode===403&&e.code==='account_not_active');
});

test('registration recovery binds verified identity, returns only exact IDs and fails closed',async()=>{
 const req={headers:{authorization:'Bearer synthetic'},body:{issuer:'foreign',subject:'foreign'},query:{userId:'foreign'}};
 const verify=async()=>({issuer:'issuer',subject:'uid',email:'test@example.invalid',emailVerified:true});
 const row={userId:'01900000-0000-7000-8000-000000000001',partyId:'01900000-0000-7000-8000-000000000002'};
 const pool={query:async(sql,args)=>{assert.deepEqual(args,['issuer','uid']);assert.match(sql,/u\.account_type='customer'/);assert.match(sql,/u\.status='active'/);assert.match(sql,/p\.status='active'/);assert.match(sql,/p\.user_id=u\.id/);assert.doesNotMatch(sql,/email|INSERT|UPDATE|DELETE/i);return {rowCount:1,rows:[{...row,secret:'excluded'}]}}};
 assert.deepEqual(await recoverRegistrationOutcome(req,pool,verify),row);
 for(const result of [{rowCount:0,rows:[row]},{rowCount:1,rows:[]},{rowCount:2,rows:[row,row]},{rowCount:null,rows:[]},{rowCount:1,rows:[null]},{rowCount:1,rows:[[]]},{rowCount:1,rows:[{...row,partyId:null}]}]){
  await assert.rejects(recoverRegistrationOutcome(req,{query:async()=>result},verify),e=>e.statusCode===503);
 }
 await assert.rejects(recoverRegistrationOutcome(req,{query:async()=>({rowCount:0,rows:[]})},verify),e=>e.statusCode===403);
 await assert.rejects(recoverRegistrationOutcome(req,{query:async()=>{throw Error('must not query')}},async()=>({...await verify(),emailVerified:false})),e=>e.code==='verified_email_required');
});


test('registration eligibility fails closed on inconsistent database cardinality',async()=>{
 const req={headers:{authorization:'Bearer synthetic'}};
 const verify=async()=>({issuer:'issuer',subject:'uid',email:'test@example.invalid',emailVerified:true});
 for(const result of [{rowCount:null,rows:[]},{rowCount:0,rows:[{}]},{rowCount:1,rows:[]},{rowCount:2,rows:[{},{}]}]){
  await assert.rejects(registrationEligibility(req,{query:async()=>result},verify),e=>e.statusCode===503&&e.code==='authentication_unavailable');
 }
});


test('actor projection rejects malformed authorization and excludes surplus fields',async()=>{
 const req={headers:{authorization:'Bearer synthetic'}};
 const verify=async()=>({issuer:'issuer',subject:'uid',emailVerified:true,requireStaffMfa:true,secondFactor:'totp'});
 const valid={id:'01900000-0000-7000-8000-000000000001',account_type:'staff',party_id:null,permissions:['application.review']};
 const read=(row,v=verify)=>actor(req,{query:async()=>({rowCount:1,rows:[row]})},v);
 assert.deepEqual(await read({...valid,secret:'excluded'}),valid);
 for(const row of [null,[],{...valid,id:''},{...valid,id:7},{...valid,account_type:'owner'},{...valid,permissions:'application.review'},{...valid,permissions:[null]},{...valid,permissions:['']},{...valid,permissions:[' application.review']},{...valid,permissions:['application.review','application.review']},{...valid,party_id:7},{...valid,party_id:''}])await assert.rejects(read(row),e=>e.statusCode===503&&e.code==='authentication_unavailable');
 await assert.rejects(read(valid,async()=>({...await verify(),secondFactor:undefined})),e=>e.statusCode===403&&e.code==='staff_mfa_required');
});
