import test from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';import {buildApp} from '../dist/app.js';import {syntheticEvidence} from './fixtures/evidence.mjs';
test('manager onboarding with preapproved synthetic identity and clean trading evidence',{skip:!process.env.DATABASE_URL},async()=>{
const pool=new Pool({connectionString:process.env.DATABASE_URL});const runtime=process.env.RESTRICTED_ONBOARDING_DATABASE_URL?new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL}):pool;process.env.KYC_ENCRYPTION_KEY_HEX='ab'.repeat(32);process.env.KYC_ENCRYPTION_KEY_ID='ci';
const cfg={databaseUrl:process.env.DATABASE_URL,issuer:'https://manager-ci.invalid/',audience:'ci',jwksUrl:'https://manager-ci.invalid/jwks',port:8080,swagger:false},token=crypto.randomUUID(),owner=crypto.randomUUID();
const evidence=await syntheticEvidence();const app=await buildApp(cfg,runtime,async t=>({issuer:cfg.issuer,subject:t,email:t+'@example.invalid',emailVerified:true}));
const call=(method,url,t,payload)=>app.inject({method,url,headers:{authorization:'Bearer '+t},...(payload?{payload}:{})});
try{
const reg=await call('POST','/api/v1/auth/register',token,{firstName:'Synthetic',displayName:'Synthetic'});assert.equal(reg.statusCode,201,reg.body);const {partyId,userId}=reg.json();
const country=(await pool.query("SELECT id FROM countries WHERE iso2='IN'")).rows[0].id;
await pool.query("UPDATE parties SET kyc_status='approved',kyc_verified_at=now(),date_of_birth='1990-01-01',nationality_id=$1,residence_country_id=$1 WHERE id=$2",[country,partyId]);
const uid=(await pool.query("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'test','staff','active',$2,$3) RETURNING id",[owner+'@example.invalid',cfg.issuer,owner])).rows[0].id;
await pool.query("INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code='owner'",[uid]);
await pool.query("UPDATE approval_workflows SET status='published',published_at=now() WHERE code='manager_registration' AND status='draft'");
const upload=await call('POST','/api/v1/me/documents',token,{documentType:'trading_profile',mimeType:'application/pdf',filename:'synthetic.pdf',base64:evidence.bytes.toString('base64')});assert.equal(upload.statusCode,201,upload.body);const dv=upload.json().documentVersionId;
const other=crypto.randomUUID();const otherReg=await call('POST','/api/v1/auth/register',other,{firstName:'Other',displayName:'Other'});assert.equal(otherReg.statusCode,201,otherReg.body);
const foreign=await call('POST','/api/v1/me/documents',other,{documentType:'trading_profile',mimeType:'application/pdf',filename:'other.pdf',base64:evidence.bytes.toString('base64')});assert.equal(foreign.statusCode,201,foreign.body);

const draft=await call('POST','/api/v1/me/applications',token,{applicationType:'manager_registration'});assert.equal(draft.statusCode,201,draft.body);
const sub=await call('POST','/api/v1/me/manager-applications/'+draft.json().id+'/submit',token,{version:draft.json().version,tradingName:'Synthetic trade',registrationCountryId:country,activities:'Export goods',yearsOfExperience:5,previousShipmentCount:10,documentVersionId:dv,acknowledged:true});assert.equal(sub.statusCode,200,sub.body);
const id=sub.json().approvalRequestId;
assert.equal((await call('GET','/api/v1/staff/manager-applications/'+id,token)).statusCode,403);
const download='/api/v1/staff/manager-applications/'+id+'/documents/';
assert.equal((await call('GET',download+dv,token)).statusCode,403);
const ok=await call('GET',download+dv,owner);assert.equal(ok.statusCode,200,ok.body);assert.deepEqual(ok.rawPayload,evidence.bytes);assert.equal(ok.headers['cache-control'],'no-store');
assert.equal((await call('GET',download+foreign.json().documentVersionId,owner)).statusCode,404);
assert.deepEqual((await pool.query("SELECT actor_id FROM document_access_logs WHERE document_version_id=$1 AND action='download'",[dv])).rows,[{actor_id:uid}]);
const bad=await call('POST','/api/v1/staff/manager-applications/'+id+'/decision',owner,{version:1,action:'approve'});assert.equal(bad.statusCode,422,bad.body);
const ownerMe=await call('GET','/api/v1/me',owner);assert.equal(ownerMe.json().canReopenRegistrations,true);
assert.equal((await call('GET','/api/v1/staff/registrations/rejected',token)).statusCode,403);
const decisionRace=await Promise.all(Array.from({length:2},()=>call('POST','/api/v1/staff/manager-applications/'+id+'/decision',owner,{version:1,action:'reject',reason:'Synthetic correction'})));
assert.deepEqual(decisionRace.map(r=>r.statusCode).sort(),[200,409],decisionRace.map(r=>r.body).join(' '));
assert.equal(Number((await pool.query("SELECT count(*) FROM approval_actions WHERE request_id=$1 AND action='reject'",[id])).rows[0].count),1);
const own=await call('GET','/api/v1/me/applications',token);const entry=own.json().items.find(x=>x.id===draft.json().id);assert.equal(entry.status,'rejected');assert.equal(entry.decision_reason,'Synthetic correction');
const unrelated=await call('GET','/api/v1/me/applications',other);assert.ok(!unrelated.json().items.some(x=>x.id===entry.id));
const queue=await call('GET','/api/v1/staff/registrations/rejected',owner);assert.equal(queue.statusCode,200,queue.body);assert.ok(queue.json().items.some(x=>x.id===entry.id));
assert.equal((await call('POST','/api/v1/staff/registrations/'+entry.id+'/reopen',token,{version:entry.version,reason:'Denied'})).statusCode,403);
const reopenRace=await Promise.all(Array.from({length:2},()=>call('POST','/api/v1/staff/registrations/'+entry.id+'/reopen',owner,{version:entry.version,reason:'Synthetic owner exception'})));
assert.deepEqual(reopenRace.map(r=>r.statusCode).sort(),[200,409],reopenRace.map(r=>r.body).join(' '));
const reopened=reopenRace.find(r=>r.statusCode===200);assert.equal(reopened.json().status,'returned');
assert.equal(Number((await pool.query("SELECT count(*) FROM audit_logs WHERE entity_id=$1 AND action='registration.reopen'",[entry.id])).rows[0].count),1);
const submissionRace=await Promise.all(Array.from({length:2},()=>call('POST','/api/v1/me/manager-applications/'+entry.id+'/submit',token,{version:reopened.json().version,tradingName:'Synthetic trade',registrationCountryId:country,activities:'Export goods',yearsOfExperience:5,previousShipmentCount:10,documentVersionId:dv,acknowledged:true})));
assert.deepEqual(submissionRace.map(r=>r.statusCode).sort(),[200,409],submissionRace.map(r=>r.body).join(' '));
const resubmitted=submissionRace.find(r=>r.statusCode===200);
assert.equal(Number((await pool.query('SELECT count(*) FROM application_versions WHERE application_id=$1',[entry.id])).rows[0].count),2);
const yes=await call('POST','/api/v1/staff/manager-applications/'+resubmitted.json().approvalRequestId+'/decision',owner,{version:1,action:'approve',tradingVerified:true,exposureLimitCents:'50000000'});assert.equal(yes.statusCode,200,yes.body);assert.equal(yes.json().managerActivated,true);
const profile=await call('GET','/api/v1/me/manager-profile',token);assert.equal(profile.json().role,'active');assert.equal(profile.json().profile.exposure_limit,'50000000');
}finally{await app.close();if(runtime!==pool)await runtime.end();await pool.end();await evidence.close();delete process.env.KYC_ENCRYPTION_KEY_HEX;delete process.env.KYC_ENCRYPTION_KEY_ID}
});
