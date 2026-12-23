import test from 'node:test';import assert from 'node:assert/strict';
import {Pool} from 'pg';import Fastify from 'fastify';import {registerKycRoutes} from '../dist/kyc-routes.js';import {buildApp} from '../dist/app.js';import {syntheticEvidence} from './fixtures/evidence.mjs';import {encryptSnapshot,decryptSnapshot} from '../dist/kyc-evidence.js';
import {provision} from '../scripts/staff-provision.mjs';
import {recoverRegistrationOutcome} from '../dist/auth.js';
import {decryptReviewSnapshot,kycDecisionSnapshot} from '../dist/kyc-admin.js';
test('encrypted snapshot roundtrip and tamper rejection',()=>{const env={KYC_ENCRYPTION_KEY_HEX:'ab'.repeat(32),KYC_ENCRYPTION_KEY_ID:'test'};const v=encryptSnapshot({idNumber:'test'},env);assert.deepEqual(decryptSnapshot(v.bytes,v.keyId,v.hash,env),{idNumber:'test'});assert.throws(()=>decryptSnapshot(v.bytes,v.keyId,'bad',env))});
test('review snapshot rejects corrupt envelopes and invalid decision projections',()=>{
 const previousHex=process.env.KYC_ENCRYPTION_KEY_HEX,previousId=process.env.KYC_ENCRYPTION_KEY_ID;
 process.env.KYC_ENCRYPTION_KEY_HEX='ab'.repeat(32);process.env.KYC_ENCRYPTION_KEY_ID='test';
 try{
  const id='01900000-0000-7000-8000-000000000001';
  const valid={dateOfBirth:'1990-01-01',nationalityId:id,residenceId:id};
  const read=(f,value)=>{const x=encryptSnapshot(value);return f(x.bytes,x.keyId,x.hash)};
  assert.deepEqual(read(kycDecisionSnapshot,valid),valid);
  for(const value of [null,[],42,'invalid'])assert.throws(()=>read(decryptReviewSnapshot,value),e=>e.statusCode===503&&e.code==='kyc_snapshot_corrupt');
  for(const value of [{...valid,dateOfBirth:'1990-02-30'},{...valid,residenceId:'invalid'},{}])assert.throws(()=>read(kycDecisionSnapshot,value),e=>e.statusCode===503&&e.code==='kyc_snapshot_corrupt');
  const x=encryptSnapshot(valid);process.env.KYC_ENCRYPTION_KEY_HEX='cd'.repeat(32);
  assert.throws(()=>decryptReviewSnapshot(x.bytes,x.keyId,x.hash),e=>e.statusCode===503&&e.code==='kyc_snapshot_corrupt');
 }finally{
  if(previousHex===undefined)delete process.env.KYC_ENCRYPTION_KEY_HEX;else process.env.KYC_ENCRYPTION_KEY_HEX=previousHex;
  if(previousId===undefined)delete process.env.KYC_ENCRYPTION_KEY_ID;else process.env.KYC_ENCRYPTION_KEY_ID=previousId;
 }
});
test('KYC submission to reviewed activation with disposable database and synthetic evidence',{skip:!process.env.DATABASE_URL},async()=>{
 const pool=new Pool({connectionString:process.env.DATABASE_URL});const runtime=process.env.RESTRICTED_ONBOARDING_DATABASE_URL?new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL}):pool;const key='ab'.repeat(32);process.env.KYC_ENCRYPTION_KEY_HEX=key;process.env.KYC_ENCRYPTION_KEY_ID='ci';
 const cfg={databaseUrl:process.env.DATABASE_URL,issuer:'https://securetoken.google.com/kyc-ci',audience:'ci',jwksUrl:'https://kyc-ci.invalid/jwks',port:8080,swagger:false};
 const evidence=await syntheticEvidence();const token=crypto.randomUUID(),reviewer=crypto.randomUUID();const app=await buildApp(cfg,runtime,async t=>({issuer:cfg.issuer,subject:t,email:t+'@example.invalid',emailVerified:true}));
 const call=(method,url,t,payload)=>app.inject({method,url,headers:{authorization:'Bearer '+t},...(payload?{payload}:{})});
 try{
 // Real concurrent commands through the restricted runtime, not mocked SQL.
 const registration=await Promise.all(Array.from({length:2},()=>call('POST','/api/v1/auth/register',token,{firstName:'Synthetic',displayName:'Synthetic'})));
 assert.deepEqual(registration.map(r=>r.statusCode).sort(),[201,409]);
 const reg=registration.find(r=>r.statusCode===201);const {partyId,userId}=reg.json();
 // Recover committed binding via the restricted login, without replaying registration.
 const recover=subject=>recoverRegistrationOutcome({headers:{authorization:'Bearer '+subject}},runtime,async t=>({issuer:cfg.issuer,subject:t,email:t+'@example.invalid',emailVerified:true}));
 assert.deepEqual(await recover(token),{userId,partyId});
 assert.deepEqual(await recover(token),{userId,partyId});
 await assert.rejects(recover(crypto.randomUUID()),e=>e.statusCode===403);
 await pool.query("UPDATE users SET status='suspended' WHERE id=$1",[userId]);
 try{await assert.rejects(recover(token),e=>e.statusCode===403);}
 finally{await pool.query("UPDATE users SET status='active' WHERE id=$1",[userId]);}
 assert.deepEqual(await recover(token),{userId,partyId});

 assert.equal((await pool.query('SELECT count(*)::int n FROM users WHERE oidc_issuer=$1 AND oidc_subject=$2',[cfg.issuer,token])).rows[0].n,1);
 assert.equal((await pool.query('SELECT count(*)::int n FROM parties WHERE user_id=$1',[userId])).rows[0].n,1);
 assert.equal((await pool.query("SELECT count(*)::int n FROM audit_logs WHERE entity_id=$1 AND action='registration'",[partyId])).rows[0].n,1);
 if(runtime!==pool){
  const signatures=[
   'public.iam_register_customer(text,text,text,text,text)','public.iam_create_draft_application(uuid,text)',
   'public.kyc_submit_identity(uuid,uuid,integer,date,uuid,uuid,text,text,uuid[],boolean,bytea,text,text)',
   'public.kyc_submit_complete(uuid,uuid,integer,date,uuid,uuid,text,text,uuid[],boolean,bytea,text,text,text,text,text,jsonb,uuid[],text)',
   'public.kyc_submit_complete(uuid,uuid,integer,date,uuid,uuid,text,text,uuid[],boolean,bytea,text,text,text,text,text,jsonb,uuid[],text,date)',
   'public.kyc_read_own_application(uuid,uuid)','public.kyc_decide_identity(uuid,uuid,integer,text,text,date,uuid,uuid)',
   'public.kyc_record_check(uuid,uuid,integer,text,text,text)','public.kyc_record_check(uuid,uuid,integer,text,text,text,text)','public.kyc_recover_own_evidence(uuid)'
  ];
  for(const signature of signatures){
   const row=(await runtime.query("SELECT p.prosecdef, p.proconfig, has_function_privilege(current_user,p.oid,'EXECUTE') allowed, pg_has_role(current_user,p.proowner,'MEMBER') owner_member, EXISTS(SELECT 1 FROM aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a WHERE a.grantee=0 AND a.privilege_type='EXECUTE') public_execute FROM pg_proc p WHERE p.oid=$1::regprocedure",[signature])).rows[0];
   assert.ok(row,signature);assert.equal(row.prosecdef,true,signature);assert.equal(row.owner_member,false,signature);assert.equal(row.public_execute,false,signature);
   const search=row.proconfig.find(x=>x.startsWith('search_path=')).slice('search_path='.length).split(',').map(x=>x.trim());
   assert.deepEqual(search,['pg_catalog','public','pg_temp'],signature);
   assert.equal(row.allowed,!signature.startsWith('public.kyc_submit_identity(')&&!signature.endsWith('jsonb,uuid[],text)'),signature);
  }
  await assert.rejects(runtime.query('SELECT public.kyc_submit_identity(NULL::uuid,NULL::uuid,NULL::integer,NULL::date,NULL::uuid,NULL::uuid,NULL::text,NULL::text,NULL::uuid[],NULL::boolean,NULL::bytea,NULL::text,NULL::text)'),e=>e.code==='42501');
 }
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

 // A broken adapter must never create a trusted clean document receipt.
 // Use the real restricted login and current actor, replacing only storage.
 const ownEvidenceCount=async()=>Number((await pool.query('SELECT count(*) n FROM document_versions v JOIN documents d ON d.id=v.document_id WHERE d.owner_party_id=$1',[partyId])).rows[0].n);
 const beforeAdapterFailure=await ownEvidenceCount();
 const verifyIdentity=async t=>({issuer:cfg.issuer,subject:t,email:t+'@example.invalid',emailVerified:true});
 const adapterApp=Fastify();let saved=0,removed=0;
 let receipt={storageKey:'a'.repeat(64),keyId:'ci',sha256:'0'.repeat(64)};
 registerKycRoutes(adapterApp,runtime,verifyIdentity,{save:async()=>{saved++;return receipt},remove:async()=>{removed++}});
 try{
  const request=()=>adapterApp.inject({method:'POST',url:'/api/v1/me/documents',headers:{authorization:'Bearer '+token},payload:{documentType:'photo_id',mimeType:'application/pdf',filename:'synthetic.pdf',base64:evidence.bytes.toString('base64')}});
  const mismatch=await request();assert.equal(mismatch.statusCode,503,mismatch.body);assert.equal(mismatch.json().code,'document_storage_unavailable');assert.equal(mismatch.headers['cache-control'],'no-store');
  receipt={...receipt,storageKey:''};assert.equal((await request()).statusCode,503);
  receipt={...receipt,storageKey:'a'.repeat(64),keyId:''};assert.equal((await request()).statusCode,503);
  assert.equal(saved,3);assert.equal(removed,0);assert.equal(await ownEvidenceCount(),beforeAdapterFailure);
 }finally{await adapterApp.close()}
 if(runtime!==pool){
  // Inspect effective writes through every reachable role, including column
  // grants; the API must mutate identity/evidence only through scoped commands.
  const direct=(await runtime.query(`SELECT r.rolname,c.relname
   FROM pg_roles r CROSS JOIN pg_class c
   WHERE pg_has_role(current_user,r.oid,'MEMBER')
   AND c.relnamespace='public'::regnamespace
   AND c.relname=ANY($1::text[]) AND c.relkind IN ('r','p','v','m','f')
   AND (has_table_privilege(r.oid,c.oid,'INSERT,UPDATE,DELETE,TRUNCATE') OR has_any_column_privilege(r.oid,c.oid,'INSERT,UPDATE'))`,
   [['users','parties','user_roles','roles','role_permissions','permissions','applications','application_versions','approval_requests','documents','document_versions','document_links','user_consents','compliance_checks','party_addresses','party_contacts']])).rows;
  assert.deepEqual(direct,[]);
  for(const sig of ['public.iam_provision_staff(uuid,text,text,text,text,text)','public.iam_set_staff_status(uuid,uuid,integer,text,text)','public.iam_provision_named_staff(uuid,text,text,text,text,text,text)','public.iam_change_staff_role(uuid,uuid,integer,text,boolean,text)']){
   const row=(await runtime.query("SELECT has_function_privilege(current_user,$1::regprocedure,'EXECUTE') allowed",[sig])).rows[0];
   assert.equal(row.allowed,false,sig);
  }
  await assert.rejects(runtime.query('SELECT public.kyc_recover_own_evidence($1)',[deniedReg.json().userId]),e=>e.code==='42501');
  await assert.rejects(runtime.query('SELECT public.kyc_recover_own_evidence($1)',[u]),e=>e.code==='42501');
 }
 const country=(await pool.query("SELECT id FROM countries WHERE iso2='IN'")).rows[0].id;
 const draft=await call('POST','/api/v1/me/applications',token,{applicationType:'identity_kyc'});assert.equal(draft.statusCode,201,draft.body);
 const payload={firstName:'Synthetic',lastName:'Investor',mobile:'+919999999999',address:{line1:'Synthetic address',city:'Test city'},legalDocumentIds:legal,version:draft.json().version,dateOfBirth:'1990-01-01',nationalityId:country,residenceId:country,occupation:'Test',sourceOfFunds:'Test',idType:'passport',idNumber:'SYNTHETIC',idExpiryDate:'2099-12-31',documentVersionIds:docs,acknowledged:true};
 // POL-02: the database clock decides what has expired; an ID is valid through its expiry date.
 const day=async offset=>(await pool.query('SELECT (current_date+$1::integer)::text d',[offset])).rows[0].d;
 const refusedExpiry=async(idExpiryDate,status,code)=>{const r=await call('POST','/api/v1/me/applications/'+draft.json().id+'/submit',token,{...payload,idExpiryDate});assert.equal(r.statusCode,status,r.body);if(code)assert.equal(r.json().code,code);};
 await refusedExpiry(undefined,400);
 await refusedExpiry('31-12-2099',400);
 await refusedExpiry('2099-02-30',400,'invalid_id_expiry_date');
 await refusedExpiry(await day(-1),422,'id_expired');
 assert.equal((await pool.query('SELECT count(*)::int n FROM application_versions WHERE application_id=$1',[draft.json().id])).rows[0].n,0);
 assert.equal((await pool.query('SELECT count(*)::int n FROM user_consents WHERE user_id=$1',[userId])).rows[0].n,0);
 const recordedExpiry=async requestId=>(await pool.query('SELECT e.expiry_date::text d FROM approval_requests r JOIN approval_subjects s ON s.id=r.subject_id JOIN identity_document_expiries e ON e.application_version_id=s.application_version_id WHERE r.id=$1',[requestId])).rows[0]?.d;
 const missing=await call('POST','/api/v1/me/applications/'+draft.json().id+'/submit',token,{...payload,legalDocumentIds:[crypto.randomUUID(),legal[1]]});assert.equal(missing.statusCode,409,missing.body);
 assert.equal((await pool.query('SELECT count(*)::int n FROM user_consents WHERE user_id=$1',[userId])).rows[0].n,0);
 const deniedEvidence=await call('POST','/api/v1/me/applications/'+draft.json().id+'/submit',token,{...payload,documentVersionIds:[foreignId,docs[1]]});assert.equal(deniedEvidence.statusCode,422,deniedEvidence.body);
 const blankId=await call('POST','/api/v1/me/applications/'+draft.json().id+'/submit',token,{...payload,idNumber:'   '});assert.equal(blankId.statusCode,400,blankId.body);
 assert.equal((await pool.query('SELECT count(*)::int n FROM application_versions WHERE application_id=$1',[draft.json().id])).rows[0].n,0);
 const submissions=await Promise.all(Array.from({length:2},()=>call('POST','/api/v1/me/applications/'+draft.json().id+'/submit',token,payload)));
 assert.deepEqual(submissions.map(r=>r.statusCode).sort(),[200,409]);
 const submitted=submissions.find(r=>r.statusCode===200);assert.equal(submitted.headers['cache-control'],'no-store');let id=submitted.json().approvalRequestId;
 assert.equal(await recordedExpiry(id),'2099-12-31');
 assert.equal((await pool.query('SELECT count(*)::int n FROM application_versions WHERE application_id=$1',[draft.json().id])).rows[0].n,1);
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
 const lastValidDay=await day(0);
 const returnedSubmission=await call('POST','/api/v1/me/applications/'+appId+'/submit',token,{...payload,version:ownState.version,idExpiryDate:lastValidDay});assert.equal(returnedSubmission.statusCode,200,returnedSubmission.body);
 assert.equal(await recordedExpiry(returnedSubmission.json().approvalRequestId),lastValidDay);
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
 assert.equal(historyBody.nextCursor,null);
 assert.equal((await call('GET',history+'?before=malformed',reviewer)).statusCode,400);
 const unknownCursor=await call('GET',history+'?before='+crypto.randomUUID(),reviewer);
 assert.equal(unknownCursor.statusCode,400,unknownCursor.body);
 assert.equal(unknownCursor.json().code,'invalid_history_cursor');
 const foreignCursor=(await pool.query('SELECT id FROM approval_actions WHERE request_id=$1 LIMIT 1',[firstId])).rows[0].id;
 const foreignPage=await call('GET',history+'?before='+foreignCursor,reviewer);
 assert.equal(foreignPage.statusCode,400,foreignPage.body);
 assert.equal(foreignPage.json().code,'invalid_history_cursor');
 const afterAssignment=await call('GET',history+'?before='+historyBody.items[0].id,reviewer);
 assert.equal(afterAssignment.statusCode,200,afterAssignment.body);
 assert.deepEqual(afterAssignment.json().items,[]);
 assert.equal(afterAssignment.headers['cache-control'],'no-store');
 assert.equal((await call('GET',history+'?before='+historyBody.items[0].id,unassignedReviewer)).statusCode,403);
 assert.ok(historyBody.items.some(a=>a.action==='assign'&&a.actor_id===u&&a.assignee_id===u));
 assert.ok(historyBody.items.every(a=>Object.keys(a).every(k=>['id','step_id','actor_id','action','assignee_id','reason','created_at'].includes(k))));
 await evidence.corrupt(keys[1]);assert.equal((await call('GET',download+docs[1],reviewer)).statusCode,503);
 const access=(await pool.query("SELECT document_version_id,actor_id FROM document_access_logs WHERE document_version_id=ANY($1::uuid[]) AND action='download'",[[...docs,foreignId]])).rows;
 assert.deepEqual(access,[{document_version_id:docs[0],actor_id:u}]);
 const premature=await call('POST','/api/v1/staff/kyc/'+id+'/decision',reviewer,{action:'approve',version:ver});assert.equal(premature.statusCode,422,premature.body);
 const checksUrl='/api/v1/staff/kyc/'+id+'/checks';
 const checkBody={version:ver,checkType:'identity',result:'pass',notes:'Synthetic manual test'};
 const concurrentChecks=await Promise.all([call('POST',checksUrl,reviewer,checkBody),call('POST',checksUrl,reviewer,checkBody)]);
 assert.deepEqual(concurrentChecks.map(r=>r.statusCode).sort(),[200,409]);
 ver=concurrentChecks.find(r=>r.statusCode===200).json().version;
 const address=await call('POST',checksUrl,reviewer,{version:ver,checkType:'address',result:'pass',notes:'Synthetic manual test'});
 assert.equal(address.statusCode,200,address.body);ver=address.json().version;
 const sanctions={version:ver,checkType:'sanctions',result:'pass'};
 for(const input of [{notes:'Generic note only'},{lookupReference:' \t '}]) {
  const rejected=await call('POST',checksUrl,reviewer,{...sanctions,...input});
  assert.equal(rejected.statusCode,400,rejected.body);
  assert.equal(rejected.json().code,'sanctions_lookup_reference_required');
 }
 await assert.rejects(runtime.query("SELECT public.kyc_record_check($1,$2,$3,'sanctions','pass','Legacy note')",[u,id,ver]),e=>e.code==='22023');
 const reference='Synthetic sanctions lookup 42';
 const recorded=await call('POST',checksUrl,reviewer,{...sanctions,lookupReference:' '+reference+' '});
 assert.equal(recorded.statusCode,200,recorded.body);ver=recorded.json().version;
 const sanctionsId=recorded.json().checkId;
 const time=(await pool.query('SELECT extract(epoch from expires_at-reviewed_at)::integer seconds FROM compliance_checks WHERE id=$1',[sanctionsId])).rows[0];
 assert.equal(time.seconds,604800);
 const passingDecision=()=>call('POST','/api/v1/staff/kyc/'+id+'/decision',reviewer,{action:'approve',version:ver});
 // Simulate an unexpired pre-policy sanctions record containing only a generic note.
 await pool.query("UPDATE compliance_checks SET external_reference=NULL,notes='Legacy note' WHERE id=$1",[sanctionsId]);
 const legacy=await passingDecision();
 assert.equal(legacy.statusCode,422,legacy.body);assert.equal(legacy.json().code,'compliance_checks_required');
 await pool.query("UPDATE compliance_checks SET external_reference=$2,notes=NULL,expires_at=now() WHERE id=$1",[sanctionsId,reference]);
 const expired=await passingDecision();
 assert.equal(expired.statusCode,422,expired.body);assert.equal(expired.json().code,'compliance_checks_required');
 await pool.query("UPDATE compliance_checks SET expires_at=reviewed_at+interval '168 hours' WHERE id=$1",[sanctionsId]);
 // Scoped review projection must round-trip actual recorded notes and timestamps.
 const reviewed=await call('GET','/api/v1/staff/kyc/'+id,reviewer);
 assert.equal(reviewed.statusCode,200,reviewed.body);
 assert.equal(reviewed.json().submission.idExpiryDate,'2099-12-31');
 assert.equal(reviewed.headers['cache-control'],'no-store');
 assert.equal(reviewed.json().version,ver);
 const checks=reviewed.json().checks;
 assert.equal(checks.length,3);
 assert.deepEqual(checks.map(c=>c.check_type).sort(),['address','identity','sanctions']);
 for(const c of checks){
  assert.match(c.id,/^[0-9a-f-]{36}$/i);
  assert.equal(c.notes,c.check_type==='sanctions'?null:'Synthetic manual test');
  assert.equal(c.lookup_reference,c.check_type==='sanctions'?reference:null);
  assert.equal(c.result,'pass');assert.ok(Number.isFinite(Date.parse(c.created_at)));assert.equal(c.created_at,c.reviewed_at);
  assert.ok(Math.abs(Date.parse(c.expires_at)-Date.parse(c.reviewed_at)-7*24*60*60*1000)<=1);
 }
 const newestFail=await call('POST',checksUrl,reviewer,{...sanctions,version:ver,result:'review',lookupReference:'Synthetic sanctions unresolved'});
 assert.equal(newestFail.statusCode,200,newestFail.body);ver=newestFail.json().version;
 const unresolved=await passingDecision();
 assert.equal(unresolved.statusCode,422,unresolved.body);assert.equal(unresolved.json().code,'compliance_checks_required');
 const refreshed=await call('POST',checksUrl,reviewer,{...sanctions,version:ver,lookupReference:'Synthetic sanctions cleared'});
 assert.equal(refreshed.statusCode,200,refreshed.body);ver=refreshed.json().version;
 assert.equal((await call('GET','/api/v1/staff/kyc/'+id,token)).statusCode,403);
 assert.equal((await call('GET','/api/v1/staff/kyc/'+id,other)).statusCode,403);
 // An ID can expire while its review waits. Recorded dates are immutable, so
 // stand in for the passage of time with triggers off on the owner connection.
 const rewrite=async(sql)=>{const c=await pool.connect();try{await c.query("SET session_replication_role='replica'");await c.query(sql,[id]);}finally{await c.query('RESET session_replication_role');c.release();}};
 const forRequest='application_version_id=(SELECT s.application_version_id FROM approval_requests r JOIN approval_subjects s ON s.id=r.subject_id WHERE r.id=$1)';
 await assert.rejects(pool.query('UPDATE identity_document_expiries SET expiry_date=expiry_date WHERE '+forRequest,[id]),e=>e.code==='P0001');
 await rewrite('UPDATE identity_document_expiries SET expiry_date=current_date-1 WHERE '+forRequest);
 const lapsed=await passingDecision();
 assert.equal(lapsed.statusCode,422,lapsed.body);assert.equal(lapsed.json().code,'id_expired');
 assert.equal((await pool.query("SELECT count(*)::int n FROM approval_actions WHERE request_id=$1 AND action='approve'",[id])).rows[0].n,0);
 // A request submitted before expiry dates were collected has none, and can still be approved.
 await rewrite('DELETE FROM identity_document_expiries WHERE '+forRequest);
 const decisions=await Promise.all(Array.from({length:2},()=>call('POST','/api/v1/staff/kyc/'+id+'/decision',reviewer,{version:ver,action:'approve'})));
 const approved=decisions.find(r=>r.statusCode===200);assert.ok(approved,decisions.map(r=>r.body).join('; '));assert.equal(approved.json().investorActivated,true);
 assert.equal(decisions.filter(r=>r.statusCode===200).length,1);
 assert.ok([403,409].includes(decisions.find(r=>r!==approved).statusCode));
 assert.equal((await pool.query("SELECT count(*)::int n FROM audit_logs WHERE entity_id=$1 AND action='kyc.approved'",[appId])).rows[0].n,1);
 assert.equal((await pool.query("SELECT count(*)::int n FROM outbox_events WHERE aggregate_id=$1 AND event_type='kyc.approved'",[appId])).rows[0].n,1);
 assert.equal((await pool.query("SELECT status FROM party_roles WHERE party_id=$1 AND role_code='investor'",[partyId])).rows[0].status,'active');
 // A completed assignment permits managed staff changes. The same verified
 // token must observe current local status and roles on every request.
 const directory='/api/v1/staff/directory/'+u;
 const beforeStaff=await call('GET','/api/v1/me',reviewer);assert.equal(beforeStaff.statusCode,200,beforeStaff.body);
 assert.ok(beforeStaff.json().permissions.includes('application.approve'));
 let staffVersion=(await pool.query('SELECT version FROM users WHERE id=$1',[u])).rows[0].version;
 const manage=async(action,value)=>{
  const r=await call('PATCH',directory,ownerToken,{version:staffVersion,action,value,reason:'Synthetic CI staff lifecycle'});
  assert.equal(r.statusCode,200,r.body);staffVersion=r.json().version;
 };
 await manage('status','suspended');
 const suspended=await call('GET','/api/v1/me',reviewer);assert.equal(suspended.statusCode,403,suspended.body);
 assert.equal(suspended.json().code,'account_not_active');
 await manage('status','active');
 assert.equal((await call('GET','/api/v1/me',reviewer)).statusCode,200);
 await manage('grant_role','operations');
 await manage('revoke_role','reviewer');
 const staffIdentity=await call('GET','/api/v1/staff/identity',reviewer);
 assert.equal(staffIdentity.statusCode,200,staffIdentity.body);assert.deepEqual(staffIdentity.json().roles,['operations']);
 const current=await call('GET','/api/v1/me',reviewer);assert.equal(current.statusCode,200,current.body);
 const expectedPermissions=(await pool.query("SELECT DISTINCT pm.code FROM roles r JOIN role_permissions rp ON rp.role_id=r.id JOIN permissions pm ON pm.id=rp.permission_id WHERE r.code='operations' AND r.is_active")).rows.map(r=>r.code).sort();
 assert.deepEqual([...current.json().permissions].sort(),expectedPermissions);
 assert.equal((await pool.query("SELECT count(*)::int n FROM user_roles ur JOIN roles r ON r.id=ur.role_id WHERE ur.user_id=$1 AND r.code='reviewer' AND ur.revoked_at IS NULL",[u])).rows[0].n,0);
 }finally{await app.close();if(runtime!==pool)await runtime.end();await pool.end();await evidence.close();delete process.env.KYC_ENCRYPTION_KEY_HEX;delete process.env.KYC_ENCRYPTION_KEY_ID;}
});

test('restricted evidence history page is bounded, complete and owner-only',{skip:!process.env.DATABASE_URL},async()=>{
 const pool=new Pool({connectionString:process.env.DATABASE_URL});
 const runtime=process.env.RESTRICTED_ONBOARDING_DATABASE_URL?new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL}):pool;
 const previousHex=process.env.KYC_ENCRYPTION_KEY_HEX,previousId=process.env.KYC_ENCRYPTION_KEY_ID;
 process.env.KYC_ENCRYPTION_KEY_HEX='ab'.repeat(32);process.env.KYC_ENCRYPTION_KEY_ID='pagination-ci';
 const evidence=await syntheticEvidence();
 try{
  const issuer='https://securetoken.google.com/kyc-pagination-ci';
  const register=async()=>{const uid=crypto.randomUUID();return (await runtime.query('SELECT public.iam_register_customer($1,$2,$3,$4,$5) result',[issuer,uid,uid+'@example.invalid','Synthetic','Evidence history'])).rows[0].result};
  const owner=await register(),other=await register(),empty=await register();
  const upload=async(actor,type,filename)=>{
   const saved=await evidence.store.save(evidence.bytes,'application/pdf');
   return (await runtime.query('SELECT public.kyc_upload_evidence($1,$2,$3,$4,$5,$6,$7,$8) result',[actor,type,filename,'application/pdf',evidence.bytes.length,saved.sha256,saved.storageKey,saved.keyId])).rows[0].result;
  };
  // Use the actual restricted upload command with encrypted synthetic bytes,
  // not fake posted receipts. More than the legacy 100-item cap.
  const ids=[];
  for(let n=0;n<103;n++){
   const v=await upload(owner.userId,n%2?'photo_id':'proof_of_address','history-'+n+'.pdf');
   ids.push(v.documentVersionId);
  }
  const foreign=await upload(other.userId,'photo_id','foreign.pdf');
  const unrelated=await upload(owner.userId,'trading_profile','trading.pdf');
  const archived=await upload(owner.userId,'photo_id','archived.pdf');
  await pool.query("UPDATE public.documents SET status='archived' WHERE id=$1",[archived.documentId]);
  // Non-clean versions are seeded only in this disposable database; the
  // encrypted synthetic object exists, but no clean receipt is fabricated.
  const nonclean=[];
  for(const status of ['pending','rejected']){
   const saved=await evidence.store.save(evidence.bytes,'application/pdf');
   const doc=(await pool.query("INSERT INTO public.documents(owner_party_id,document_type,created_by) VALUES($1,'photo_id',$2) RETURNING id",[owner.partyId,owner.userId])).rows[0].id;
   const v=(await pool.query("INSERT INTO public.document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by) VALUES($1,1,'non-clean.pdf','application/pdf',$2,$3,$4,$5,$6,$7) RETURNING id",[doc,evidence.bytes.length,saved.sha256,saved.storageKey,saved.keyId,status,owner.userId])).rows[0];
   nonclean.push(v.id);
  }
  const page=async(actor,cursor,limit)=>(await runtime.query('SELECT public.kyc_recover_own_evidence_page($1,$2,$3) result',[actor,cursor,limit])).rows[0].result;
  const expected=[...ids].sort().reverse();
  const counts=async()=> (await pool.query("SELECT (SELECT count(*)::int FROM public.document_versions v JOIN public.documents d ON d.id=v.document_id WHERE d.owner_party_id=$1) versions,(SELECT count(*)::int FROM public.audit_logs WHERE actor_id=$2) audits",[owner.partyId,owner.userId])).rows[0];
  const before=await counts();
  const first=await page(owner.userId,null,100);
  assert.deepEqual(first.items.map(x=>x.documentVersionId),expected.slice(0,100));
  assert.equal(first.hasMore,true);assert.equal(first.nextCursor,expected[99]);
  const last=await page(owner.userId,first.nextCursor,100);
  assert.deepEqual(last.items.map(x=>x.documentVersionId),expected.slice(100));
  assert.equal(last.hasMore,false);assert.equal(last.nextCursor,null);
  assert.deepEqual([...first.items,...last.items].map(x=>x.documentVersionId),expected);
  for(const item of [...first.items,...last.items]){
   assert.deepEqual(Object.keys(item).sort(),['documentType','documentVersionId','filename','scanStatus']);
   assert.equal(item.scanStatus,'clean');assert.ok(['photo_id','proof_of_address'].includes(item.documentType));
  }
  assert.deepEqual(await page(owner.userId,expected.at(-1),1),{items:[],hasMore:false,nextCursor:null});
  const small=await page(owner.userId,null,1);assert.equal(small.items[0].documentVersionId,expected[0]);assert.equal(small.nextCursor,expected[0]);
  assert.deepEqual((await page(other.userId,null,100)).items.map(x=>x.documentVersionId),[foreign.documentVersionId]);
  assert.deepEqual(await page(empty.userId,null,100),{items:[],hasMore:false,nextCursor:null});
  for(const cursor of [foreign.documentVersionId,unrelated.documentVersionId,archived.documentVersionId,...nonclean,crypto.randomUUID()]){
   await assert.rejects(page(owner.userId,cursor,100),e=>e.code==='22023'&&e.message==='invalid pagination');
  }
  for(const limit of [0,101,null])await assert.rejects(page(owner.userId,null,limit),e=>e.code==='22023');
  const legacy=(await runtime.query('SELECT public.kyc_recover_own_evidence($1) result',[owner.userId])).rows[0].result;
  assert.deepEqual(Object.keys(legacy),['items']);
  assert.deepEqual(legacy.items.map(x=>x.documentVersionId),expected.slice(0,100).reverse());
  assert.deepEqual(await counts(),before);
  if(runtime!==pool){
   const sig='public.kyc_recover_own_evidence_page(uuid,uuid,integer)';
   const acl=(await runtime.query("SELECT p.prosecdef,p.provolatile,p.proconfig,has_function_privilege(current_user,p.oid,'EXECUTE') allowed,pg_has_role(current_user,p.proowner,'MEMBER') owner_member FROM pg_proc p WHERE p.oid=$1::regprocedure",[sig])).rows[0];
   assert.equal(acl.prosecdef,true);assert.equal(acl.provolatile,'s');assert.equal(acl.allowed,true);assert.equal(acl.owner_member,false);
   assert.deepEqual(acl.proconfig.find(x=>x.startsWith('search_path=')).slice(12).split(',').map(x=>x.trim()),['pg_catalog','public','pg_temp']);
   const grants=(await runtime.query("SELECT coalesce(r.rolname,'PUBLIC') role, a.is_grantable FROM pg_proc p CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a LEFT JOIN pg_roles r ON r.oid=a.grantee WHERE p.oid=$1::regprocedure AND a.grantee<>p.proowner AND a.privilege_type='EXECUTE'",[sig])).rows;
   assert.deepEqual(grants,[{role:'shehnat_api_onboarding',is_grantable:false}]);
  }
  await pool.query('UPDATE public.user_roles SET revoked_at=now() WHERE user_id=$1',[owner.userId]);
  await assert.rejects(page(owner.userId,null,100),e=>e.code==='42501');
  await assert.rejects(page(crypto.randomUUID(),null,100),e=>e.code==='42501');
 }finally{
  if(runtime!==pool)await runtime.end();await pool.end();await evidence.close();
  if(previousHex===undefined)delete process.env.KYC_ENCRYPTION_KEY_HEX;else process.env.KYC_ENCRYPTION_KEY_HEX=previousHex;
  if(previousId===undefined)delete process.env.KYC_ENCRYPTION_KEY_ID;else process.env.KYC_ENCRYPTION_KEY_ID=previousId;
 }
});

test('own KYC application read enforces current permission at restricted SQL boundary',{skip:!process.env.DATABASE_URL},async()=>{
 const pool=new Pool({connectionString:process.env.DATABASE_URL});
 const runtime=process.env.RESTRICTED_ONBOARDING_DATABASE_URL?new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL}):pool;
 try{
  const issuer='https://securetoken.google.com/kyc-own-read-ci';
  const register=async()=>{const sub=crypto.randomUUID();return (await runtime.query('SELECT public.iam_register_customer($1,$2,$3,$4,$5) result',[issuer,sub,sub+'@example.invalid','Synthetic','Own read'])).rows[0].result};
  const owner=await register(),other=await register();
  await runtime.query("SELECT public.iam_create_draft_application($1,'identity_kyc') result",[owner.userId]);
  const id=(await pool.query("SELECT id FROM public.applications WHERE party_id=$1 AND application_type='identity_kyc'",[owner.partyId])).rows[0].id;
  const read=async(actor,application)=>(await runtime.query('SELECT public.kyc_read_own_application($1,$2) result',[actor,application])).rows[0].result;
  const result=await read(owner.userId,id);
  assert.deepEqual(Object.keys(result).sort(),['approvalStatus','decisionReason','id','revision','status','submittedAt','version']);
  assert.equal(result.id,id);assert.equal(result.status,'draft');assert.equal(result.approvalStatus,null);
  await assert.rejects(read(other.userId,id),e=>e.code==='P0002');
  await assert.rejects(read(owner.userId,crypto.randomUUID()),e=>e.code==='P0002');
  await pool.query("UPDATE public.parties SET status='suspended' WHERE id=$1",[owner.partyId]);
  await assert.rejects(read(owner.userId,id),e=>e.code==='P0002');
  await pool.query("UPDATE public.parties SET status='active' WHERE id=$1",[owner.partyId]);
  await pool.query("UPDATE public.users SET status='suspended' WHERE id=$1",[owner.userId]);
  await assert.rejects(read(owner.userId,id),e=>e.code==='P0002');
  await pool.query("UPDATE public.users SET status='active' WHERE id=$1",[owner.userId]);
  assert.deepEqual(await read(owner.userId,id),result);
  await pool.query('UPDATE public.user_roles SET revoked_at=now() WHERE user_id=$1',[owner.userId]);
  await assert.rejects(read(owner.userId,id),e=>e.code==='42501');
  await assert.rejects(read(owner.userId,crypto.randomUUID()),e=>e.code==='P0002');
  if(runtime!==pool){
   const sig='public.kyc_read_own_application(uuid,uuid)';
   const acl=(await runtime.query("SELECT p.prosecdef,p.provolatile,p.proconfig,has_function_privilege(current_user,p.oid,'EXECUTE') allowed,pg_has_role(current_user,p.proowner,'MEMBER') owner_member FROM pg_proc p WHERE p.oid=$1::regprocedure",[sig])).rows[0];
   assert.equal(acl.prosecdef,true);assert.equal(acl.provolatile,'s');assert.equal(acl.allowed,true);assert.equal(acl.owner_member,false);
   assert.deepEqual(acl.proconfig.find(x=>x.startsWith('search_path=')).slice(12).split(',').map(x=>x.trim()),['pg_catalog','public','pg_temp']);
   const grants=(await runtime.query("SELECT coalesce(r.rolname,'PUBLIC') role,a.is_grantable FROM pg_proc p CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a LEFT JOIN pg_roles r ON r.oid=a.grantee WHERE p.oid=$1::regprocedure AND a.grantee<>p.proowner AND a.privilege_type='EXECUTE'",[sig])).rows;
   assert.deepEqual(grants,[{role:'shehnat_api_onboarding',is_grantable:false}]);
  }
 }finally{if(runtime!==pool)await runtime.end();await pool.end();}
});


test('own KYC HTTP projection rejects foreign or malformed results and strips extra fields',async()=>{
 const id='01900000-0000-7000-8000-000000000001',actorId='01900000-0000-7000-8000-000000000002';
 const valid={id,status:'draft',version:1,revision:0,decisionReason:null,submittedAt:null,approvalStatus:null};
 let response={rowCount:1,rows:[{result:{...valid,privateSnapshot:'hidden'}}]};
 const pool={query:async(sql,args)=>{
  if(sql.includes('FROM users u'))return {rowCount:1,rows:[{id:actorId,account_type:'customer',party_id:actorId,permissions:['application.submit']}]};
  assert.match(sql,/kyc_read_own_application/);assert.deepEqual(args,[actorId,id]);return response;
 }};
 const cfg={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,pool,async()=>({issuer:cfg.issuer,subject:'synthetic',emailVerified:true}));
 const read=()=>app.inject({url:'/api/v1/me/kyc/applications/'+id,headers:{authorization:'Bearer synthetic'}});
 try{
  const good=await read();assert.equal(good.statusCode,200,good.body);assert.deepEqual(good.json(),valid);assert.equal(good.headers['cache-control'],'no-store');
  for(const bad of [{rowCount:0,rows:[]},{rowCount:2,rows:[{result:valid},{result:valid}]},...([null,{...valid,id:actorId},{...valid,version:0},{...valid,revision:-1},{...valid,decisionReason:{}},{...valid,approvalStatus:undefined}].map(result=>({rowCount:1,rows:[{result}]})))]){
   response=bad;const res=await read();assert.equal(res.statusCode,503,res.body);assert.equal(res.json().code,'kyc_projection_unavailable');
  }
 }finally{await app.close()}
});


test('KYC upload receipt validation rolls back and preserves stored evidence',async()=>{
 const id='01900000-0000-7000-8000-000000000001',other='01900000-0000-7000-8000-000000000002';
 const {createHash}=await import('node:crypto');
 const evidence=await syntheticEvidence();
 const valid={documentId:id,documentVersionId:other,scanStatus:'clean'};
 let result={rowCount:1,rows:[{result:{...valid,storageKey:'private'}}]},commands=[],removed=0;
 const client={query:async sql=>{commands.push(sql);return sql.includes('kyc_upload_evidence')?result:{rowCount:0,rows:[]}},release(){}};
 const pool={query:async()=>({rowCount:1,rows:[{id,account_type:'customer',party_id:other,permissions:['application.submit']}]}),connect:async()=>client};
 const app=Fastify();app.setErrorHandler((e,_q,r)=>r.code(e.statusCode||500).send({code:e.code}));
 registerKycRoutes(app,pool,async()=>({issuer:'issuer',subject:'synthetic',emailVerified:true}),{save:async bytes=>({storageKey:'synthetic',keyId:'test',sha256:createHash('sha256').update(bytes).digest('hex')}),remove:async()=>{removed++}});
 const send=()=>app.inject({method:'POST',url:'/api/v1/me/documents',headers:{authorization:'Bearer synthetic'},payload:{documentType:'photo_id',mimeType:'application/pdf',filename:'synthetic.pdf',base64:evidence.bytes.toString('base64')}});
 try{
  const ok=await send();assert.equal(ok.statusCode,201,ok.body);assert.deepEqual(ok.json(),valid);assert.equal(commands.at(-1),'COMMIT');
  for(const bad of [{rowCount:0,rows:[]},...([null,{...valid,documentId:'invalid'},{...valid,scanStatus:'pending'}].map(result=>({rowCount:1,rows:[{result}]})))]){
   commands=[];result=bad;const denied=await send();assert.equal(denied.statusCode,503,denied.body);assert.equal(denied.json().code,'kyc_projection_unavailable');assert.equal(commands.at(-1),'ROLLBACK');assert.ok(!commands.includes('COMMIT'));assert.equal(removed,0);
  }
 }finally{await app.close()}
});

test('KYC own evidence and profile projections strip private fields and deny malformed results',async()=>{
 const id='01900000-0000-7000-8000-000000000001';
 const item={documentVersionId:id,documentType:'photo_id',filename:'a.pdf',scanStatus:'clean'};
 const profile={firstName:'Test',lastName:null,displayName:null,dateOfBirth:null,nationalityId:null,residenceId:null,occupation:null,sourceOfFunds:null,kycStatus:'pending',version:1,address:null,mobile:null};
 let result;
 const pool={query:async sql=>sql.includes('FROM users u')?{rowCount:1,rows:[{id,account_type:'customer',party_id:id,permissions:['application.submit','profile.own']}]}:result};
 const app=Fastify();app.setErrorHandler((e,_q,r)=>r.code(e.statusCode||500).send({code:e.code}));
 registerKycRoutes(app,pool,async()=>({issuer:'issuer',subject:'synthetic',emailVerified:true}));
 const read=path=>app.inject({url:'/api/v1/me/kyc/'+path,headers:{authorization:'Bearer synthetic'}});
 try{
  result={rowCount:1,rows:[{result:{items:[{...item,storageKey:'private'}]}}]};let r=await read('evidence');assert.equal(r.statusCode,200,r.body);assert.deepEqual(r.json(),{items:[item]});
  result={rowCount:1,rows:[{result:{items:[item,item]}}]};assert.equal((await read('evidence')).statusCode,503);
  result={rowCount:1,rows:[{result:{...profile,privateSnapshot:'hidden'}}]};r=await read('profile');assert.equal(r.statusCode,200,r.body);assert.deepEqual(r.json(),profile);
  result={rowCount:1,rows:[{result:{...profile,mobile:{value:'x',verified:1}}}]};assert.equal((await read('profile')).statusCode,503);
 }finally{await app.close()}
});

// Append to production/backend/tests/kyc-admin.test.mjs (uses existing imports).
test('KYC submission validates receipt before commit and rolls back malformed outcomes', async()=>{
 const id='01900000-0000-7000-8000-000000000001', actorId='01900000-0000-7000-8000-000000000002', approvalId='01900000-0000-7000-8000-000000000003';
 const valid={applicationId:id,revision:1,status:'submitted',approvalRequestId:approvalId,version:2};
 let result={rowCount:1,rows:[{result:{...valid,privateSnapshot:'hidden'}}]},commands=[],released=0;
 const client={query:async(sql,args)=>{commands.push(sql);if(sql.includes('kyc_submit_complete')){assert.equal(args[0],actorId);assert.equal(args[1],id);assert.equal(args[2],1);return result;}return {rowCount:0,rows:[]};},release(){released++;}};
 const pool={query:async()=>({rowCount:1,rows:[{id:actorId,account_type:'customer',party_id:actorId,permissions:['application.submit']}]}),connect:async()=>client};
 const previousHex=process.env.KYC_ENCRYPTION_KEY_HEX,previousId=process.env.KYC_ENCRYPTION_KEY_ID;
 process.env.KYC_ENCRYPTION_KEY_HEX='ab'.repeat(32);process.env.KYC_ENCRYPTION_KEY_ID='test';
 const app=Fastify();
 app.setErrorHandler((e,_q,r)=>r.code(e.statusCode||500).send({code:e.code}));
 const payload={firstName:'Synthetic',lastName:'Customer',mobile:'+919876543210',address:{line1:'Test street',city:'Test city'},legalDocumentIds:[id,approvalId],version:1,dateOfBirth:'1990-01-01',nationalityId:id,residenceId:id,occupation:'Test',sourceOfFunds:'Test',idType:'passport',idNumber:'synthetic',idExpiryDate:'2099-12-31',documentVersionIds:[id,approvalId],acknowledged:true};
 try{
  registerKycRoutes(app,pool,async()=>({issuer:'issuer',subject:'synthetic',emailVerified:true}));
  const submit=()=>app.inject({method:'POST',url:'/api/v1/me/applications/'+id+'/submit',headers:{authorization:'Bearer synthetic'},payload});
  const ok=await submit();assert.equal(ok.statusCode,200,ok.body);assert.deepEqual(ok.json(),valid);assert.equal(ok.headers['cache-control'],'no-store');assert.equal(commands.at(-1),'COMMIT');
  const malformed=[{rowCount:0,rows:[]},{rowCount:null,rows:[]},{rowCount:2,rows:[{result:valid},{result:valid}]},{rowCount:1,rows:[]},...[null,{...valid,applicationId:actorId},{...valid,approvalRequestId:'invalid'},{...valid,version:1},{...valid,version:3},{...valid,revision:0},{...valid,status:'draft'}].map(value=>({rowCount:1,rows:[{result:value}]}))];
  for(const bad of malformed){commands=[];result=bad;const denied=await submit();assert.equal(denied.statusCode,503,denied.body);assert.equal(denied.json().code,'kyc_projection_unavailable');assert.equal(commands.at(-1),'ROLLBACK');assert.ok(!commands.includes('COMMIT'));}
  assert.equal(released,malformed.length+1);
 }finally{await app.close();if(previousHex===undefined)delete process.env.KYC_ENCRYPTION_KEY_HEX;else process.env.KYC_ENCRYPTION_KEY_HEX=previousHex;if(previousId===undefined)delete process.env.KYC_ENCRYPTION_KEY_ID;else process.env.KYC_ENCRYPTION_KEY_ID=previousId;}
});

test('KYC evidence history HTTP page validates continuation and maps pagination errors',async()=>{
 const actorId='01900000-0000-7000-8000-000000000001';
 const ids=['01900000-0000-7000-8000-0000000000f3','01900000-0000-7000-8000-0000000000f2','01900000-0000-7000-8000-0000000000f1'];
 const item=id=>({documentVersionId:id,documentType:'photo_id',filename:'a.pdf',scanStatus:'clean'});
 let result,calls=[];
 const pool={query:async(sql,args)=>{if(sql.includes('FROM users u'))return {rowCount:1,rows:[{id:actorId,account_type:'customer',party_id:actorId,permissions:['application.submit']}]};calls.push(args);if(result instanceof Error)throw result;return result}};
 // Same validator options as buildApp: no coercion, no silent stripping.
 const app=Fastify({ajv:{customOptions:{removeAdditional:false,coerceTypes:false}}});app.setErrorHandler((e,_q,r)=>r.code(e.statusCode||500).send({code:e.code}));
 registerKycRoutes(app,pool,async()=>({issuer:'issuer',subject:'synthetic',emailVerified:true}));
 const read=qs=>app.inject({url:'/api/v1/me/kyc/evidence/history'+qs,headers:{authorization:'Bearer synthetic'}});
 const ok=v=>({rowCount:1,rows:[{result:v}]});
 try{
  result=ok({items:[{...item(ids[0]),storageKey:'private'},item(ids[1])],hasMore:true,nextCursor:ids[1]});
  let r=await read('?limit=2');assert.equal(r.statusCode,200,r.body);
  assert.deepEqual(r.json(),{items:[item(ids[0]),item(ids[1])],hasMore:true,nextCursor:ids[1]});
  assert.equal(r.headers['cache-control'],'no-store');assert.deepEqual(calls.at(-1),[actorId,null,2]);
  result=ok({items:[item(ids[2])],hasMore:false,nextCursor:null});
  r=await read('?cursor='+ids[1]);assert.equal(r.statusCode,200,r.body);assert.deepEqual(calls.at(-1),[actorId,ids[1],25]);
  // A well-ordered page may still violate the exclusive request boundary.
  for(const invalidId of [ids[0],ids[1],ids[1].toUpperCase()]){
   result=ok({items:[item(invalidId)],hasMore:false,nextCursor:null});
   r=await read('?cursor='+ids[1]);assert.equal(r.statusCode,503,r.body);assert.equal(r.json().code,'kyc_projection_unavailable');
  }
  result=ok({items:[item(ids[1])],hasMore:true,nextCursor:ids[1]});
  r=await read('?limit=1&cursor='+ids[1]);assert.equal(r.statusCode,503,r.body);
  result=ok({items:[item(ids[2])],hasMore:false,nextCursor:null});
  r=await read('?cursor='+ids[1].toUpperCase());assert.equal(r.statusCode,200,r.body);
  result=ok({items:[],hasMore:false,nextCursor:null});
  r=await read('?cursor='+ids[2]);assert.equal(r.statusCode,200,r.body);
  // Malformed continuation, ordering, overfull page and unknown cursor state fail closed.
  for(const bad of [
   {items:[item(ids[0]),item(ids[1])],hasMore:true,nextCursor:ids[0]},
   {items:[item(ids[0])],hasMore:true,nextCursor:ids[0]},
   {items:[item(ids[1]),item(ids[0])],hasMore:false,nextCursor:null},
   {items:[item(ids[0])],hasMore:false,nextCursor:ids[0]},
   {items:[item(ids[0])],hasMore:'no',nextCursor:null},
   {items:[item(ids[0]),item(ids[1]),item(ids[2])],hasMore:false,nextCursor:null}
  ]){result=ok(bad);assert.equal((await read('?limit=2')).statusCode,503,JSON.stringify(bad))}
  const before=calls.length;
  for(const qs of ['?limit=0','?limit=101','?limit=abc','?cursor=nope','?other=1'])assert.equal((await read(qs)).statusCode,400,qs);
  assert.equal(calls.length,before,'invalid queries never reach SQL');
  result=Object.assign(new Error('invalid pagination'),{code:'22023'});r=await read('?cursor='+ids[2]);assert.equal(r.statusCode,400);assert.equal(r.json().code,'invalid_pagination');
  result=Object.assign(new Error('forbidden'),{code:'42501'});assert.equal((await read('')).statusCode,403);
 }finally{await app.close()}
});
