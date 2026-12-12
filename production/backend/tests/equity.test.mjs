import test from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {buildApp} from '../dist/app.js';

test('equity contracts serialize exact cents and disabled financial capabilities',async()=>{
 const fail=async()=>{throw Error('unexpected DB call')};
 const cfg={databaseUrl:'',issuer:'https://equity-contract.invalid/',audience:'ci',jwksUrl:'https://equity-contract.invalid/jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,{query:fail,connect:fail},fail);
 try{
  await app.ready();
  const paths=app.swagger().paths;
  for(const path of ['/api/v1/me/equity','/api/v1/me/equity/treasury']){
   const response=paths[path].get.responses;
   assert.ok(response['200'].content['application/json'].schema);
   const schema=response['200'].content['application/json'].schema;
   assert.deepEqual(schema.properties.financialExecutionEnabled.enum,[false]);
   assert.deepEqual(schema.properties.capitalStatementAvailable.enum,[false]);
   assert.equal(paths[path].post,undefined);
   assert.ok(response['403'].content['application/json'].schema);
  }
  const row=paths['/api/v1/me/equity/treasury'].get.responses['200'].content['application/json'].schema.properties.items.items;
  assert.equal(row.properties.amount_cents.type,'string');
  assert.equal(row.additionalProperties,false);
 }finally{await app.close();}
});

test('restricted runtime equity routes require current shareholder eligibility and reject foreign inputs',{skip:!process.env.DATABASE_URL},async()=>{
 const pool=new Pool({connectionString:process.env.DATABASE_URL});
 const runtime=process.env.RESTRICTED_ONBOARDING_DATABASE_URL?new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL}):pool;
 const cfg={databaseUrl:process.env.DATABASE_URL,issuer:'https://equity-ci.invalid/',audience:'ci',jwksUrl:'https://equity-ci.invalid/jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,runtime,async token=>({issuer:cfg.issuer,subject:token,email:token+'@example.invalid',emailVerified:true}));
 const first=crypto.randomUUID(),other=crypto.randomUUID();
 const path='/api/v1/me/equity', statement=path+'/treasury';
 const call=(token,url,method='GET',payload)=>app.inject({method,url,headers:{authorization:'Bearer '+token},...(payload?{payload}:{})});
 try{
  const register=async token=>{
   const x=await call(token,'/api/v1/auth/register','POST',{firstName:'Synthetic',displayName:'Equity fixture'});
   assert.equal(x.statusCode,201,x.body);return x.json().partyId;
  };
  const own=await register(first), foreign=await register(other);
  for(const url of [path,statement]){
   assert.equal((await app.inject({url})).statusCode,401);
   assert.equal((await call(first,url)).statusCode,403);
   assert.equal((await call(other,url)).statusCode,403);
  }
  const staff=(await pool.query("INSERT INTO users(email,password_hash,account_type,status) VALUES($1,'synthetic','staff','active') RETURNING id",[crypto.randomUUID()+'@example.invalid'])).rows[0].id;
  await pool.query("UPDATE parties SET kyc_status='approved',date_of_birth='1990-01-01',nationality_id=(SELECT id FROM countries WHERE iso2='IN'),residence_country_id=(SELECT id FROM countries WHERE iso2='IN'),kyc_verified_at=now() WHERE id=$1",[own]);
  await pool.query("INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES($1,'investor','active',$2,now()),($1,'shareholder','active',$2,now())",[own,staff]);
  const allowed=await call(first,path);assert.equal(allowed.statusCode,200,allowed.body);
  assert.deepEqual(allowed.json(),{eligible:true,capitalStatementAvailable:false,financialExecutionEnabled:false});
  assert.equal(allowed.headers['cache-control'],'no-store');
  const profile=await call(first,'/api/v1/me/party');
  assert.equal(profile.statusCode,200,profile.body);assert.equal(profile.json().equity_eligible,true);
  assert.equal(profile.headers['cache-control'],'no-store');
  const history=await call(first,statement);assert.equal(history.statusCode,200,history.body);
  assert.deepEqual(history.json(),{items:[],nextCursor:null,currency:'USD',financialExecutionEnabled:false,capitalStatementAvailable:false});
  assert.equal(history.headers['cache-control'],'no-store');
  assert.equal((await call(first,statement+'?before=invalid')).statusCode,400);
  assert.equal((await call(first,statement+'?partyId='+foreign)).statusCode,400);
  assert.equal((await call(first,statement,'POST',{})).statusCode,404);
  assert.equal((await call(other,statement)).statusCode,403);
  await pool.query("INSERT INTO party_restrictions(party_id,restriction_type,reason,effective_from,imposed_by) VALUES($1,'account_suspension','synthetic restriction',now(),$2)",[own,staff]);
  assert.equal((await call(first,path)).statusCode,403);
  assert.equal((await call(first,statement)).statusCode,403);
  await pool.query("UPDATE party_restrictions SET released_at=now(),released_by=$2,release_reason='synthetic release' WHERE party_id=$1",[own,staff]);
  assert.equal((await call(first,statement)).statusCode,200);
  await pool.query("UPDATE party_roles SET status='revoked',revoked_at=now() WHERE party_id=$1 AND role_code='shareholder'",[own]);
  assert.equal((await call(first,path)).statusCode,403);
  assert.equal((await call(first,statement)).statusCode,403);
  const revoked=await call(first,'/api/v1/me/party');assert.equal(revoked.statusCode,200,revoked.body);assert.equal(revoked.json().equity_eligible,false);
 }finally{await app.close();if(runtime!==pool)await runtime.end();await pool.end();}
});
