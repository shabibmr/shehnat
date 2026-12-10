import test from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';import {buildApp} from '../dist/app.js';
test('manager onboarding with preapproved synthetic identity and clean trading evidence',{skip:!process.env.DATABASE_URL},async()=>{
const pool=new Pool({connectionString:process.env.DATABASE_URL});const runtime=process.env.RESTRICTED_ONBOARDING_DATABASE_URL?new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL}):pool;process.env.KYC_ENCRYPTION_KEY_HEX='ab'.repeat(32);process.env.KYC_ENCRYPTION_KEY_ID='ci';
const cfg={databaseUrl:process.env.DATABASE_URL,issuer:'https://manager-ci.invalid/',audience:'ci',jwksUrl:'https://manager-ci.invalid/jwks',port:8080,swagger:false},token=crypto.randomUUID(),owner=crypto.randomUUID();
const app=await buildApp(cfg,runtime,async t=>({issuer:cfg.issuer,subject:t,email:t+'@example.invalid',emailVerified:true}));
const call=(method,url,t,payload)=>app.inject({method,url,headers:{authorization:'Bearer '+t},...(payload?{payload}:{})});
try{
const reg=await call('POST','/api/v1/auth/register',token,{firstName:'Synthetic',displayName:'Synthetic'});assert.equal(reg.statusCode,201,reg.body);const {partyId,userId}=reg.json();
const country=(await pool.query("SELECT id FROM countries WHERE iso2='IN'")).rows[0].id;
await pool.query("UPDATE parties SET kyc_status='approved',kyc_verified_at=now(),date_of_birth='1990-01-01',nationality_id=$1,residence_country_id=$1 WHERE id=$2",[country,partyId]);
const uid=(await pool.query("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'test','staff','active',$2,$3) RETURNING id",[owner+'@example.invalid',cfg.issuer,owner])).rows[0].id;
await pool.query("INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code='owner'",[uid]);
await pool.query("UPDATE approval_workflows SET status='published',published_at=now() WHERE code='manager_registration' AND status='draft'");
const d=(await pool.query("INSERT INTO documents(owner_party_id,document_type,created_by) VALUES($1,'trading_profile',$2) RETURNING id",[partyId,userId])).rows[0].id;
const dv=(await pool.query("INSERT INTO document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by) VALUES($1,1,'synthetic.pdf','application/pdf',10,$2,$3,'ci','clean',$4) RETURNING id",[d,'a'.repeat(64),crypto.randomUUID(),userId])).rows[0].id;
const draft=await call('POST','/api/v1/me/applications',token,{applicationType:'manager_registration'});assert.equal(draft.statusCode,201,draft.body);
const sub=await call('POST','/api/v1/me/manager-applications/'+draft.json().id+'/submit',token,{version:draft.json().version,tradingName:'Synthetic trade',registrationCountryId:country,activities:'Export goods',yearsOfExperience:5,previousShipmentCount:10,documentVersionId:dv,acknowledged:true});assert.equal(sub.statusCode,200,sub.body);
const id=sub.json().approvalRequestId;
assert.equal((await call('GET','/api/v1/staff/manager-applications/'+id,token)).statusCode,403);
const bad=await call('POST','/api/v1/staff/manager-applications/'+id+'/decision',owner,{version:1,action:'approve'});assert.equal(bad.statusCode,422,bad.body);
const yes=await call('POST','/api/v1/staff/manager-applications/'+id+'/decision',owner,{version:1,action:'approve',tradingVerified:true,exposureLimitCents:'50000000'});assert.equal(yes.statusCode,200,yes.body);assert.equal(yes.json().managerActivated,true);
const profile=await call('GET','/api/v1/me/manager-profile',token);assert.equal(profile.json().role,'active');assert.equal(profile.json().profile.exposure_limit,'50000000');
}finally{await app.close();if(runtime!==pool)await runtime.end();await pool.end();delete process.env.KYC_ENCRYPTION_KEY_HEX;delete process.env.KYC_ENCRYPTION_KEY_ID}
});
