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

test('explicit staging rollout exception is realm-bound and never disables TLS',()=>{
 const staging={...env,SHEHNAT_RUNTIME_ENV:'staging',OIDC_ISSUER:'https://securetoken.google.com/shehnat-staging',OIDC_AUDIENCE:'shehnat-staging'};
 assert.equal(config(staging).requireStaffMfa,true);
 assert.equal(config({...staging,REQUIRE_STAFF_MFA:'false'}).requireStaffMfa,false);
 assert.throws(()=>config({...staging,REQUIRE_VERIFIED_DB_TLS:'false'}));
 for(const override of [{OIDC_ISSUER:env.OIDC_ISSUER},{OIDC_AUDIENCE:env.OIDC_AUDIENCE},{SHEHNAT_RUNTIME_ENV:'production'},{SHEHNAT_RUNTIME_ENV:'typo'}])assert.throws(()=>config({...staging,...override,REQUIRE_STAFF_MFA:'false'}));
 assert.throws(()=>config({...env,NODE_ENV:'development',SHEHNAT_RUNTIME_ENV:'production',REQUIRE_STAFF_MFA:'false'}));
});
