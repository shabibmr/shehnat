import test from 'node:test';import assert from 'node:assert/strict';
import {Pool} from 'pg';import {buildApp} from '../dist/app.js';import {syntheticEvidence} from './fixtures/evidence.mjs';import {encryptSnapshot,decryptSnapshot} from '../dist/kyc-evidence.js';
import {provision} from '../scripts/staff-provision.mjs';
test('encrypted snapshot roundtrip and tamper rejection',()=>{const env={KYC_ENCRYPTION_KEY_HEX:'ab'.repeat(32),KYC_ENCRYPTION_KEY_ID:'test'};const v=encryptSnapshot({idNumber:'test'},env);assert.deepEqual(decryptSnapshot(v.bytes,v.keyId,v.hash,env),{idNumber:'test'});assert.throws(()=>decryptSnapshot(v.bytes,v.keyId,'bad',env))});
test('KYC submission to reviewed activation with disposable database and synthetic evidence',{skip:!process.env.DATABASE_URL},async()=>{
 const pool=new Pool({connectionString:process.env.DATABASE_URL});const runtime=process.env.RESTRICTED_ONBOARDING_DATABASE_URL?new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL}):pool;const key='ab'.repeat(32);process.env.KYC_ENCRYPTION_KEY_HEX=key;process.env.KYC_ENCRYPTION_KEY_ID='ci';
 const cfg={databaseUrl:process.env.DATABASE_URL,issuer:'https://securetoken.google.com/kyc-ci',audience:'ci',jwksUrl:'https://kyc-ci.invalid/jwks',port:8080,swagger:false};
 const evidence=await syntheticEvidence();const token=crypto.randomUUID(),reviewer=crypto.randomUUID();const app=await buildApp(cfg,runtime,async t=>({issuer:cfg.issuer,subject:t,email:t+'@example.invalid',emailVerified:true}));
 const call=(method,url,t,payload)=>app.inject({method,url,headers:{authorization:'Bearer '+t},...(payload?{payload}:{})});
 try{
 const reg=await call('POST','/api/v1/auth/register',token,{firstName:'Synthetic',displayName:'Synthetic'});assert.equal(reg.statusCode,201,reg.body);const {partyId,userId}=reg.json();
 const u=(await pool.query("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'test','staff','active',$2,$3) RETURNING id",[reviewer+'@example.invalid',cfg.issuer,reviewer])).rows[0].id;
 await pool.query("INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code='reviewer'",[u]);
 await pool.query("UPDATE approval_workflows SET status='published',published_at=now() WHERE code='identity_kyc' AND status='draft'");
 const ownerToken=crypto.randomUUID();
 const owner=(await pool.query("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'test','staff','active',$2,$3) RETURNING id",[ownerToken+'@example.invalid',cfg.issuer,ownerToken])).rows[0].id;
 await pool.query("INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code='owner'",[owner]);
 const legal=[];for(const code of ['terms_of_service','privacy_notice']){
 const d=(await pool.query("INSERT INTO legal_documents(code,locale,revision,title,body,content_hash,created_by) VALUES($1,'en',1,$1,'Synthetic CI only',encode(sha256(convert_to('Synthetic CI only','UTF8')),'hex'),$2) RETURNING id",[code,owner])).rows[0].id;
 await pool.query("UPDATE legal_documents SET status='published',effective_from=now(),published_by=$2 WHERE id=$1",[d,owner]);legal.push(d);
 }
 const terms=await call('GET','/api/v1/me/kyc/legal-documents',token);assert.equal(terms.statusCode,200,terms.body);assert.equal(terms.json().ready,true);
 const docs=[],keys=[];for(const documentType of ['photo_id','proof_of_address']){
 const upload=await call('POST','/api/v1/me/documents',token,{documentType,mimeType:'application/pdf',filename:'synthetic.pdf',base64:evidence.bytes.toString('base64')});assert.equal(upload.statusCode,201,upload.body);docs.push(upload.json().documentVersionId);
 keys.push((await pool.query('SELECT storage_key FROM document_versions WHERE id=$1',[docs.at(-1)])).rows[0].storage_key);
 }
 const other=crypto.randomUUID();const otherReg=await call('POST','/api/v1/auth/register',other,{firstName:'Other',displayName:'Other'});assert.equal(otherReg.statusCode,201,otherReg.body);
 const foreign=await call('POST','/api/v1/me/documents',other,{documentType:'photo_id',mimeType:'application/pdf',filename:'other.pdf',base64:evidence.bytes.toString('base64')});assert.equal(foreign.statusCode,201,foreign.body);
 const foreignId=foreign.json().documentVersionId;
 const recovery='/api/v1/me/kyc/evidence';
 const recovered=await call('GET',recovery,token);assert.equal(recovered.statusCode,200,recovered.body);
 assert.equal(recovered.headers['cache-control'],'no-store');
 assert.deepEqual(recovered.json().items.map(x=>x.documentVersionId).sort(),[...docs].sort());
 for(const row of recovered.json().items)assert.deepEqual(Object.keys(row).sort(),['documentType','documentVersionId','filename','scanStatus']);
 const otherEvidence=await call('GET',recovery+'?actorId='+userId,other);
 assert.equal(otherEvidence.statusCode,200,otherEvidence.body);
 assert.deepEqual(otherEvidence.json().items.map(x=>x.documentVersionId),[foreignId]);
 assert.equal((await app.inject({method:'GET',url:recovery})).statusCode,401);
 assert.equal((await call('GET',recovery,reviewer)).statusCode,403);
 const deniedActor=crypto.randomUUID();
 const deniedReg=await call('POST','/api/v1/auth/register',deniedActor,{firstName:'No',displayName:'Permission'});
 assert.equal(deniedReg.statusCode,201,deniedReg.body);
 await pool.query('UPDATE user_roles SET revoked_at=now() WHERE user_id=$1',[deniedReg.json().userId]);
 assert.equal((await call('GET',recovery,deniedActor)).statusCode,403);

 const country=(await pool.query("SELECT id FROM countries WHERE iso2='IN'")).rows[0].id;
 const draft=await call('POST','/api/v1/me/applications',token,{applicationType:'identity_kyc'});assert.equal(draft.statusCode,201,draft.body);
 const payload={firstName:'Synthetic',lastName:'Investor',mobile:'+919999999999',address:{line1:'Synthetic address',city:'Test city'},legalDocumentIds:legal,version:draft.json().version,dateOfBirth:'1990-01-01',nationalityId:country,residenceId:country,occupation:'Test',sourceOfFunds:'Test',idType:'passport',idNumber:'SYNTHETIC',documentVersionIds:docs,acknowledged:true};
 const missing=await call('POST','/api/v1/me/applications/'+draft.json().id+'/submit',token,{...payload,legalDocumentIds:[crypto.randomUUID(),legal[1]]});assert.equal(missing.statusCode,409,missing.body);
 assert.equal((await pool.query('SELECT count(*)::int n FROM user_consents WHERE user_id=$1',[userId])).rows[0].n,0);
 const deniedEvidence=await call('POST','/api/v1/me/applications/'+draft.json().id+'/submit',token,{...payload,documentVersionIds:[foreignId,docs[1]]});assert.equal(deniedEvidence.statusCode,422,deniedEvidence.body);
 const submitted=await call('POST','/api/v1/me/applications/'+draft.json().id+'/submit',token,payload);assert.equal(submitted.statusCode,200,submitted.body);let id=submitted.json().approvalRequestId;
 const profile=await call('GET','/api/v1/me/kyc/profile',token);assert.equal(profile.statusCode,200,profile.body);assert.equal(profile.json().address.city,'Test city');assert.equal(profile.json().mobile.verified,false);
 assert.equal((await pool.query('SELECT count(*)::int n FROM user_consents WHERE user_id=$1',[userId])).rows[0].n,2);
 const status=await call('GET','/api/v1/me/kyc/applications/'+draft.json().id,token);assert.equal(status.statusCode,200,status.body);assert.equal(status.json().status,'submitted');
 assert.equal((await call('GET','/api/v1/me/kyc/applications/'+draft.json().id,other)).statusCode,404);

 // Exercise the existing return/reject/reopen lifecycle through actual HTTP,
 // retaining the original immutable revisions and consent receipts.
 const appId=draft.json().id;
 const readOwn=async()=>{const r=await call('GET','/api/v1/me/kyc/applications/'+appId,token);assert.equal(r.statusCode,200,r.body);return r.json();};
 const decide=(requestId,action,reason,who=ownerToken)=>call('POST','/api/v1/staff/kyc/'+requestId+'/decision',who,{version:1,action,...(reason===undefined?{}:{reason})});
 assert.equal((await decide(id,'return',undefined)).statusCode,400);
 const firstReturn=await decide(id,'return','Synthetic correction');assert.equal(firstReturn.statusCode,200,firstReturn.body);
 let ownState=await readOwn();assert.equal(ownState.status,'returned');assert.equal(ownState.revision,1);
 const resubmit=version=>call('POST','/api/v1/me/applications/'+appId+'/submit',token,{...payload,version});
 const returnedSubmission=await resubmit(ownState.version);assert.equal(returnedSubmission.statusCode,200,returnedSubmission.body);
 const firstId=id;id=returnedSubmission.json().approvalRequestId;assert.notEqual(id,firstId);
 const rejected=await decide(id,'reject','Synthetic final rejection');assert.equal(rejected.statusCode,200,rejected.body);
 ownState=await readOwn();assert.equal(ownState.status,'rejected');assert.equal(ownState.revision,2);
 assert.equal((await resubmit(ownState.version)).statusCode,409);
 const reopenUrl='/api/v1/staff/registrations/'+appId+'/reopen';
 assert.equal((await call('POST',reopenUrl,reviewer,{version:ownState.version,reason:'Denied'})).statusCode,403);
 assert.equal((await call('POST',reopenUrl,ownerToken,{version:ownState.version,reason:' '})).statusCode,400);
 assert.equal((await call('POST',reopenUrl,ownerToken,{version:ownState.version-1,reason:'Stale'})).statusCode,409);
 const reopened=await call('POST',reopenUrl,ownerToken,{version:ownState.version,reason:'Synthetic owner exception'});assert.equal(reopened.statusCode,200,reopened.body);
 assert.equal(reopened.json().status,'returned');
 const replay=await call('POST',reopenUrl,ownerToken,{version:ownState.version,reason:'Synthetic owner exception'});assert.equal(replay.statusCode,409);
 const finalSubmission=await resubmit(reopened.json().version);assert.equal(finalSubmission.statusCode,200,finalSubmission.body);
 const rejectedId=id;id=finalSubmission.json().approvalRequestId;assert.notEqual(id,rejectedId);
 assert.equal((await readOwn()).revision,3);
 assert.equal((await pool.query('SELECT count(*)::int n FROM application_versions WHERE application_id=$1',[appId])).rows[0].n,3);
 assert.equal((await pool.query('SELECT count(*)::int n FROM user_consents WHERE user_id=$1',[userId])).rows[0].n,2);
 assert.equal((await pool.query("SELECT count(*)::int n FROM audit_logs WHERE entity_id=$1 AND action='registration.reopen'",[appId])).rows[0].n,1);
 assert.equal((await call('GET','/api/v1/staff/kyc/'+id,token)).statusCode,403);
 const download='/api/v1/staff/kyc/'+id+'/documents/';
 const history='/api/v1/staff/approvals/'+id+'/history';
 const unassignedReviewer=crypto.randomUUID();
 const otherStaff=(await pool.query("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'test','staff','active',$2,$3) RETURNING id",[unassignedReviewer+'@example.invalid',cfg.issuer,unassignedReviewer])).rows[0].id;
 await pool.query("INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code='reviewer'",[otherStaff]);
 assert.equal((await app.inject({method:'GET',url:history})).statusCode,401);
 assert.equal((await call('GET',history,token)).statusCode,403);
 assert.equal((await call('GET',history,reviewer)).statusCode,403);
 assert.equal((await call('GET',download+docs[0],reviewer)).statusCode,403);
 assert.equal((await call('GET',download+docs[0],token)).statusCode,403);
 const assigned=await call('POST','/api/v1/staff/approvals/'+id+'/actions',reviewer,{action:'assign',assigneeId:u,version:1});assert.equal(assigned.statusCode,200,assigned.body);let ver=assigned.json().version;
 // Ordinary operator mutations must not strand a pending assigned review.
 const staffBefore=(await pool.query('SELECT status,version,token_version FROM users WHERE id=$1',[u])).rows[0];
 const operatorInput={issuer:cfg.issuer,uid:reviewer,actorId:owner,reason:'Synthetic pending assignment denial',version:staffBefore.version,apply:true};
 await assert.rejects(provision(pool,{...operatorInput,action:'suspend'}),e=>e.code==='23514');
 await assert.rejects(provision(pool,{...operatorInput,action:'revoke',role:'reviewer'}),e=>e.code==='23514');
 assert.deepEqual((await pool.query('SELECT status,version,token_version FROM users WHERE id=$1',[u])).rows[0],staffBefore);
 const detail=await call('GET','/api/v1/staff/kyc/'+id,reviewer);assert.equal(detail.statusCode,200,detail.body);
 const ok=await call('GET',download+docs[0],reviewer);assert.equal(ok.statusCode,200,ok.body);assert.deepEqual(ok.rawPayload,evidence.bytes);assert.equal(ok.headers['cache-control'],'no-store');
 assert.equal(ok.headers['x-content-type-options'],'nosniff');
 assert.equal(ok.headers['content-type'],'application/pdf');
 assert.equal(ok.headers['content-disposition'],'attachment; filename="kyc-evidence"');
 assert.equal((await call('GET',download+foreignId,reviewer)).statusCode,404);
 assert.equal((await call('GET',download+docs[0],unassignedReviewer)).statusCode,403);
 assert.equal((await call('GET','/api/v1/staff/kyc/'+id,unassignedReviewer)).statusCode,403);
 assert.equal((await call('GET',history,unassignedReviewer)).statusCode,403);
 const historyResult=await call('GET',history,reviewer);
 assert.equal(historyResult.statusCode,200,historyResult.body);
 assert.equal(historyResult.headers['cache-control'],'no-store');
 const historyBody=historyResult.json();
 assert.equal(historyBody.version,ver);
 assert.equal(historyBody.status,'pending');
 assert.equal(historyBody.hasMore,false);
 assert.ok(historyBody.items.some(a=>a.action==='assign'&&a.actor_id===u&&a.assignee_id===u));
 assert.ok(historyBody.items.every(a=>Object.keys(a).every(k=>['id','step_id','actor_id','action','assignee_id','reason','created_at'].includes(k))));
 await evidence.corrupt(keys[1]);assert.equal((await call('GET',download+docs[1],reviewer)).statusCode,503);
 const access=(await pool.query("SELECT document_version_id,actor_id FROM document_access_logs WHERE document_version_id=ANY($1::uuid[]) AND action='download'",[[...docs,foreignId]])).rows;
 assert.deepEqual(access,[{document_version_id:docs[0],actor_id:u}]);
 const premature=await call('POST','/api/v1/staff/kyc/'+id+'/decision',reviewer,{action:'approve',version:ver});assert.equal(premature.statusCode,422,premature.body);
 for(const checkType of ['identity','address','sanctions']){const r=await call('POST','/api/v1/staff/kyc/'+id+'/checks',reviewer,{version:ver,checkType,result:'pass',notes:'Synthetic manual test'});assert.equal(r.statusCode,200,r.body);ver=r.json().version}
 // Scoped review projection must round-trip actual recorded notes and timestamps.
 const reviewed=await call('GET','/api/v1/staff/kyc/'+id,reviewer);
 assert.equal(reviewed.statusCode,200,reviewed.body);
 assert.equal(reviewed.headers['cache-control'],'no-store');
 assert.equal(reviewed.json().version,ver);
 const checks=reviewed.json().checks;
 assert.equal(checks.length,3);
 assert.deepEqual(checks.map(c=>c.check_type).sort(),['address','identity','sanctions']);
 for(const c of checks){assert.match(c.id,/^[0-9a-f-]{36}$/i);assert.equal(c.notes,'Synthetic manual test');assert.equal(c.result,'pass');assert.ok(Number.isFinite(Date.parse(c.created_at)));assert.equal(c.created_at,c.reviewed_at);}
 assert.equal((await call('GET','/api/v1/staff/kyc/'+id,token)).statusCode,403);
 assert.equal((await call('GET','/api/v1/staff/kyc/'+id,other)).statusCode,403);
 const approved=await call('POST','/api/v1/staff/kyc/'+id+'/decision',reviewer,{version:ver,action:'approve'});assert.equal(approved.statusCode,200,approved.body);assert.equal(approved.json().investorActivated,true);
 assert.equal((await pool.query("SELECT status FROM party_roles WHERE party_id=$1 AND role_code='investor'",[partyId])).rows[0].status,'active');
 }finally{await app.close();if(runtime!==pool)await runtime.end();await pool.end();await evidence.close();delete process.env.KYC_ENCRYPTION_KEY_HEX;delete process.env.KYC_ENCRYPTION_KEY_ID;}
});
