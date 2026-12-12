import test from 'node:test';
import assert from 'node:assert/strict';
import {validateStaging,PROJECT,DB_REF,ORIGIN} from './staging-preflight.mjs';
import {syntheticIdentity,verifyMfa,seedCustomer} from './synthetic-uat.mjs';
const env={FIREBASE_PROJECT_ID:PROJECT,OIDC_ISSUER:'https://securetoken.google.com/'+PROJECT,OIDC_AUDIENCE:PROJECT,OIDC_JWKS_URL:'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com',DATABASE_URL:'postgresql://shehnat_api.'+DB_REF+':fake@aws-0-ap-south-1.pooler.supabase.com:5432/postgres?sslmode=verify-full',REQUIRE_STAFF_MFA:'true',KYC_ENCRYPTION_KEY_HEX:'a'.repeat(64)};
test('preflight pins staging identity and restricted verified pooler',()=>{
 assert.deepEqual(validateStaging(env),{mfaEnforced:true});
 for(const patch of [{FIREBASE_PROJECT_ID:'production'},{OIDC_AUDIENCE:'other'},{REQUIRE_STAFF_MFA:''},{OIDC_JWKS_URL:'https://example.com'},{DATABASE_URL:env.DATABASE_URL.replace(DB_REF,'wrong')},{DATABASE_URL:env.DATABASE_URL.replace('5432','6543')},{DATABASE_URL:env.DATABASE_URL.replace('verify-full','require')},{DATABASE_URL:env.DATABASE_URL.replace('shehnat_api','postgres')},{DATABASE_URL:env.DATABASE_URL.replace('pooler.supabase.com','pooler.supabase.com.evil.test')},{KYC_ENCRYPTION_KEY_HEX:'bad'}])assert.throws(()=>validateStaging({...env,...patch}),/Invalid staging configuration/);
 assert.deepEqual(validateStaging({...env,REQUIRE_STAFF_MFA:'false'}),{mfaEnforced:false});
});
const token=(name,factor,patch={})=>'header.'+Buffer.from(JSON.stringify({sub:name,email:'shehnat.uat.'+name+'@gmail.com',iss:env.OIDC_ISSUER,aud:PROJECT,email_verified:true,iat:Date.now()/1000,exp:Date.now()/1000+300,firebase:factor?{sign_in_second_factor:factor}:{},...patch})).toString('base64url')+'.signature';
const reply=(status,data)=>({status,json:async()=>data});
test('local token safety filters reject non-staging, non-synthetic, old and wrong factors',()=>{
 assert.equal(syntheticIdentity(token('alice','totp'),'totp').subject,'alice');
 for(const t of [token('alice',null,{aud:'prod'}),token('alice',null,{email:'real@example.com'}),token('alice',null,{iat:0}),token('alice',null,{email_verified:false})])assert.throws(()=>syntheticIdentity(t));
 assert.throws(()=>syntheticIdentity(token('alice','phone'),'totp'));
});
test('synthetic seed dry run does not write; apply invokes only registration',async()=>{
 let calls=[];const fetcher=async(url,options)=>{assert.ok(url.startsWith(ORIGIN+'/'));assert.equal(options.redirect,'error');calls.push([url.slice(ORIGIN.length),options.method]);switch(calls.at(-1)[0]){
 case '/api/v1/auth/registration-eligibility':return reply(200,{eligible:true});
 case '/api/v1/auth/register':assert.deepEqual(JSON.parse(options.body),{firstName:'Synthetic',displayName:'SYNTHETIC UAT alice'});return reply(201,{});
 case '/api/v1/me':return reply(200,{accountType:'customer',partyId:'p'});
 case '/api/v1/me/party':return reply(200,{id:'p',display_name:'SYNTHETIC UAT alice'});
 default:throw Error('unexpected call');
 }};
 await seedCustomer(token('alice'),{fetcher});assert.equal(calls.length,1);
 calls=[];await seedCustomer(token('alice'),{fetcher,apply:true});assert.equal(calls.filter(x=>x[1]==='POST').length,1);
});
test('existing synthetic account is read-only; mismatched fixture is rejected',async()=>{
 const t=token('alice');const fetcher=async(url,o)=>{assert.equal(o.method,'GET');return url.endsWith('eligibility')?reply(200,{eligible:false}):url.endsWith('/party')?reply(200,{id:'p',display_name:'Unrelated'}):reply(200,{accountType:'customer',partyId:'p'})};
 await assert.rejects(seedCustomer(t,{fetcher,apply:true}),/existing synthetic fixture identity/);
});
test('MFA acceptance checks denied staff, allowed staff and customer isolation',async()=>{
 const input={singleFactor:token('one'),totp:token('two','totp'),customer:token('three')};
 const fetcher=async(url,o)=>{assert.equal(o.method,'GET');if(url.endsWith('/approvals'))return reply(403,{code:'staff_required'});if(o.headers.Authorization.endsWith(input.singleFactor))return reply(403,{code:'staff_mfa_required'});return reply(200,{accountType:o.headers.Authorization.endsWith(input.totp)?'staff':'customer'})};
 assert.match(await verifyMfa(input,fetcher),/passed/);
 await assert.rejects(verifyMfa(input,async()=>reply(200,{accountType:'staff'})),/Google-only staff denied/);
});
