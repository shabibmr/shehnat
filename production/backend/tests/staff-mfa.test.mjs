import test from 'node:test';
import assert from 'node:assert/strict';
import { actor } from '../dist/auth.js';
import { config } from '../dist/config.js';
const req={headers:{authorization:'Bearer synthetic'}};
const identity={issuer:'https://issuer.example',subject:'test',emailVerified:true};
const db=(account_type)=>({query:async()=>({rowCount:1,rows:[{account_type,id:'staff',permissions:[]}]})});
test('staff MFA gate rejects absent and unsupported factors',async()=>{
 for(const secondFactor of [undefined,'phone']){
  await assert.rejects(actor(req,db('staff'),async()=>({...identity,requireStaffMfa:true,secondFactor})),e=>e.statusCode===403&&e.code==='staff_mfa_required');
 }
});
test('staff MFA permits verified TOTP; customer unaffected; disabled gate preserves existing access',async()=>{
 assert.equal((await actor(req,db('staff'),async()=>({...identity,requireStaffMfa:true,secondFactor:'totp'}))).id,'staff');
 assert.equal((await actor(req,db('customer'),async()=>({...identity,requireStaffMfa:true}))).account_type,'customer');
 assert.equal((await actor(req,db('staff'),async()=>identity)).id,'staff');
});
test('invalid MFA configuration rejected',()=>{
 const env={DATABASE_URL:'postgres://example',OIDC_ISSUER:'https://issuer.example',OIDC_JWKS_URL:'https://issuer.example/jwks',OIDC_AUDIENCE:'test'};
 assert.equal(config(env).requireStaffMfa,false);
 assert.equal(config({...env,REQUIRE_STAFF_MFA:'true'}).requireStaffMfa,true);
 assert.throws(()=>config({...env,REQUIRE_STAFF_MFA:'maybe'}),/Invalid REQUIRE_STAFF_MFA/);
});
