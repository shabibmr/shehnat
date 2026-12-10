import test from 'node:test';import assert from 'node:assert/strict';
import {Pool} from 'pg';import {buildApp} from '../dist/app.js';import {encryptSnapshot,decryptSnapshot} from '../dist/kyc-evidence.js';
test('encrypted snapshot roundtrip and tamper rejection',()=>{const env={KYC_ENCRYPTION_KEY_HEX:'ab'.repeat(32),KYC_ENCRYPTION_KEY_ID:'test'};const v=encryptSnapshot({idNumber:'test'},env);assert.deepEqual(decryptSnapshot(v.bytes,v.keyId,v.hash,env),{idNumber:'test'});assert.throws(()=>decryptSnapshot(v.bytes,v.keyId,'bad',env))});
test('KYC submission to reviewed activation with disposable database and synthetic evidence',{skip:!process.env.DATABASE_URL},async()=>{
 const pool=new Pool({connectionString:process.env.DATABASE_URL});const runtime=process.env.RESTRICTED_ONBOARDING_DATABASE_URL?new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL}):pool;const key='ab'.repeat(32);process.env.KYC_ENCRYPTION_KEY_HEX=key;process.env.KYC_ENCRYPTION_KEY_ID='ci';
 const cfg={databaseUrl:process.env.DATABASE_URL,issuer:'https://kyc-ci.invalid/',audience:'ci',jwksUrl:'https://kyc-ci.invalid/jwks',port:8080,swagger:false};
 const token=crypto.randomUUID(),reviewer=crypto.randomUUID();const app=await buildApp(cfg,runtime,async t=>({issuer:cfg.issuer,subject:t,email:t+'@example.invalid',emailVerified:true}));
 const call=(method,url,t,payload)=>app.inject({method,url,headers:{authorization:'Bearer '+t},...(payload?{payload}:{})});
 try{
 const reg=await call('POST','/api/v1/auth/register',token,{firstName:'Synthetic',displayName:'Synthetic'});assert.equal(reg.statusCode,201,reg.body);const {partyId,userId}=reg.json();
 const u=(await pool.query("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'test','staff','active',$2,$3) RETURNING id",[reviewer+'@example.invalid',cfg.issuer,reviewer])).rows[0].id;
 await pool.query("INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code='reviewer'",[u]);
 await pool.query("UPDATE approval_workflows SET status='published',published_at=now() WHERE code='identity_kyc' AND status='draft'");
 const docs=[];for(const type of ['photo_id','proof_of_address']){const d=(await pool.query("INSERT INTO documents(owner_party_id,document_type,created_by) VALUES($1,$2,$3) RETURNING id",[partyId,type,userId])).rows[0].id;docs.push((await pool.query("INSERT INTO document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by) VALUES($1,1,'synthetic.pdf','application/pdf',10,$2,$3,'ci','clean',$4) RETURNING id",[d,'a'.repeat(64),crypto.randomUUID(),userId])).rows[0].id)}
 const country=(await pool.query("SELECT id FROM countries WHERE iso2='IN'")).rows[0].id;
 const draft=await call('POST','/api/v1/me/applications',token,{applicationType:'identity_kyc'});assert.equal(draft.statusCode,201,draft.body);
 const submitted=await call('POST','/api/v1/me/applications/'+draft.json().id+'/submit',token,{version:draft.json().version,dateOfBirth:'1990-01-01',nationalityId:country,residenceId:country,occupation:'Test',sourceOfFunds:'Test',idType:'passport',idNumber:'SYNTHETIC',documentVersionIds:docs,acknowledged:true});assert.equal(submitted.statusCode,200,submitted.body);const id=submitted.json().approvalRequestId;
 assert.equal((await call('GET','/api/v1/staff/kyc/'+id,token)).statusCode,403);
 const assigned=await call('POST','/api/v1/staff/approvals/'+id+'/actions',reviewer,{action:'assign',assigneeId:u,version:1});assert.equal(assigned.statusCode,200,assigned.body);let ver=assigned.json().version;
 const detail=await call('GET','/api/v1/staff/kyc/'+id,reviewer);assert.equal(detail.statusCode,200,detail.body);
 const premature=await call('POST','/api/v1/staff/kyc/'+id+'/decision',reviewer,{action:'approve',version:ver});assert.equal(premature.statusCode,422,premature.body);
 for(const checkType of ['identity','address','sanctions']){const r=await call('POST','/api/v1/staff/kyc/'+id+'/checks',reviewer,{version:ver,checkType,result:'pass',notes:'Synthetic manual test'});assert.equal(r.statusCode,200,r.body);ver=r.json().version}
 const approved=await call('POST','/api/v1/staff/kyc/'+id+'/decision',reviewer,{version:ver,action:'approve'});assert.equal(approved.statusCode,200,approved.body);assert.equal(approved.json().investorActivated,true);
 assert.equal((await pool.query("SELECT status FROM party_roles WHERE party_id=$1 AND role_code='investor'",[partyId])).rows[0].status,'active');
 }finally{await app.close();if(runtime!==pool)await runtime.end();await pool.end();delete process.env.KYC_ENCRYPTION_KEY_HEX;delete process.env.KYC_ENCRYPTION_KEY_ID;}
});
