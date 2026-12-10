import test from 'node:test';
import assert from 'node:assert/strict';
import {config} from '../dist/config.js';
const env={DATABASE_URL:'postgresql://localhost/test',OIDC_ISSUER:'https://issuer.invalid',OIDC_JWKS_URL:'https://issuer.invalid/jwks',OIDC_AUDIENCE:'test',NODE_ENV:'production'};
test('production defaults require staff MFA and verified database TLS',()=>{
 const c=config(env);assert.equal(c.requireStaffMfa,true);assert.equal(c.requireVerifiedDbTls,true);
 for(const key of ['REQUIRE_STAFF_MFA','REQUIRE_VERIFIED_DB_TLS'])for(const value of ['false','invalid'])assert.throws(()=>config({...env,[key]:value}));
});
test('disposable test configuration remains supported',()=>{
 const c=config({...env,NODE_ENV:'test'});assert.equal(c.requireStaffMfa,false);assert.equal(c.requireVerifiedDbTls,false);
});
