import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {Pool} from 'pg';
import {buildApp} from '../dist/app.js';
import {assertRestrictedRuntime} from '../dist/db.js';
import {syntheticEvidence} from './fixtures/evidence.mjs';
import {approvedIdentity} from './fixtures/identity-expiry.mjs';

const runtimeUrl=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const ownerUrl=process.env.DATABASE_URL;

test('restricted Broker KYC renewal: queue scope, review, decisions and profile expiry',
 {skip:!runtimeUrl||!ownerUrl},async()=>{
 for(const u of [new URL(runtimeUrl),new URL(ownerUrl)]){
  assert.ok(['127.0.0.1','localhost','[::1]'].includes(u.hostname));
  assert.ok(['/shehnat_ci','/adm006_validation'].includes(u.pathname));
 }
 Object.assign(process.env,{KYC_ENCRYPTION_KEY_HEX:'ab'.repeat(32),KYC_ENCRYPTION_KEY_ID:'ci'});
 const evidence=await syntheticEvidence();
 const owner=new Pool({connectionString:ownerUrl}),runtime=new Pool({connectionString:runtimeUrl});
 const issuer='https://broker-renewal-ci.invalid/';
 const config={databaseUrl:runtimeUrl,issuer,audience:'ci',jwksUrl:issuer+'jwks',port:8080,swagger:false};
 const one=async(sql,values)=>(await owner.query(sql,values)).rows[0];
 let app;
 try{
  await assertRestrictedRuntime(runtime);
  app=await buildApp(config,runtime,async token=>({issuer,subject:token,email:token+'@example.invalid',emailVerified:true,requireStaffMfa:true,secondFactor:'totp'}));
  const call=(who,url,method='GET',payload)=>app.inject({method,url,remoteAddress:'127.0.2.'+(who.n+10),headers:{authorization:'Bearer '+who.token},...(payload?{payload}:{})});
  const ok=async(who,url,method,payload,status=200)=>{const r=await call(who,url,method,payload);assert.equal(r.statusCode,status,url+' '+r.body);return r.json();};
  const refused=async(who,url,method,payload,status,code)=>{const r=await call(who,url,method,payload);assert.equal(r.statusCode,status,url+' '+r.body);if(code)assert.equal(r.json().code,code);};
  let n=0;
  const staff=async role=>{
   const token=randomUUID();
   const u=await one("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'!ci','staff','active',$2,$3) RETURNING id",[token+'@example.invalid',issuer,token]);
   await owner.query('INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code=$2',[u.id,role]);
   return {id:u.id,token,n:n++};
  };
  const boss=await staff('owner'),reviewer=await staff('reviewer');
  await owner.query("UPDATE approval_workflows SET status='published',published_at=now() WHERE code='kyc_renewal' AND status='draft'");
  for(const code of ['terms_of_service','privacy_notice']){
   if(await one("SELECT 1 FROM legal_documents WHERE code=$1 AND locale='en' AND status='published'",[code]))continue;
   const d=await one("INSERT INTO legal_documents(code,locale,revision,title,body,content_hash,created_by) SELECT $1,'en',coalesce(max(revision),0)+1,$1,'Synthetic CI only',encode(sha256(convert_to('Synthetic CI only','UTF8')),'hex'),$2 FROM legal_documents WHERE code=$1 AND locale='en' RETURNING id",[code,boss.id]);
   await owner.query("UPDATE legal_documents SET status='published',effective_from=now(),published_by=$2 WHERE id=$1",[d.id,boss.id]);
  }
  const legal=(await owner.query("SELECT id FROM legal_documents WHERE code IN ('terms_of_service','privacy_notice') AND locale='en' AND status='published'")).rows.map(x=>x.id);
  const country=(await one("SELECT id FROM countries WHERE iso2='IN'",[])).id;

  // An approved customer whose ID lapsed yesterday; optionally a Deal Broker.
  const customer=async broker=>{
   const who={token:randomUUID(),n:n++};
   const r=await ok(who,'/api/v1/auth/register','POST',{firstName:'Before',displayName:'Renewal '+who.n},201);
   Object.assign(who,{party:r.partyId,user:r.userId});
   await owner.query("UPDATE parties SET last_name='Renewal',kyc_status='approved',kyc_verified_at=now()-interval '2 years',date_of_birth='1990-01-01',nationality_id=$2,residence_country_id=$2 WHERE id=$1",[who.party,country]);
   if(broker){
    await owner.query("INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES($1,'manager','active',$2,now())",[who.party,boss.id]);
    await owner.query('INSERT INTO manager_profiles(party_id,exposure_limit,approved_at) VALUES($1,10000000,now())',[who.party]);
   }
   who.identity=await approvedIdentity(owner,who.party,who.user,-1);
   return who;
  };
  const upload=async who=>{const ids=[];for(const documentType of ['photo_id','proof_of_address'])ids.push((await ok(who,'/api/v1/me/documents','POST',{documentType,mimeType:'application/pdf',filename:'synthetic.pdf',base64:evidence.bytes.toString('base64')},201)).documentVersionId);return ids;};
  const day=async offset=>(await one('SELECT (current_date+$1::integer)::text d',[offset])).d;
  const broker=await customer(true),investor=await customer(false);
  const nextYear=await day(365);
  const body=(version,documentVersionIds,extra={})=>({firstName:'After',lastName:'Renewal',mobile:'+919999999999',address:{line1:'New address',city:'New city'},legalDocumentIds:legal,version,dateOfBirth:'1990-01-01',nationalityId:country,residenceId:country,occupation:'Trader',sourceOfFunds:'Trade',idType:'passport',idNumber:'SYNTHETIC-2',idExpiryDate:nextYear,documentVersionIds,acknowledged:true,...extra});
  const party=id=>one('SELECT first_name,kyc_status,version FROM parties WHERE id=$1',[id]);
  const profile=()=>ok(boss,'/api/v1/staff/deal-brokers/'+broker.party,'GET');

  let view=await profile();
  assert.equal(view.party.idExpiryDate,await day(-1));assert.equal(view.party.idExpired,true);

  // ---- submission ----
  const draft=await ok(broker,'/api/v1/me/applications','POST',{applicationType:'kyc_renewal'},201);
  const submit=(who,application,payload)=>call(who,'/api/v1/me/applications/'+application+'/submit','POST',payload);
  const old=await upload(broker);
  // Files an earlier approval was based on cannot be offered again.
  await owner.query("INSERT INTO document_links(document_version_id,application_version_id,purpose,linked_by) VALUES($1,$2,'photo_id',$3)",[old[0],broker.identity.version,broker.user]);
  const reused=await submit(broker,draft.id,body(draft.version,old));assert.equal(reused.statusCode,422,reused.body);assert.equal(reused.json().code,'required_evidence_missing');
  const docs=await upload(broker);
  const birth=await submit(broker,draft.id,body(draft.version,docs,{dateOfBirth:'1991-01-01'}));assert.equal(birth.statusCode,422,birth.body);assert.equal(birth.json().code,'identity_mismatch');
  const lapsed=await submit(broker,draft.id,body(draft.version,docs,{idExpiryDate:await day(-1)}));assert.equal(lapsed.statusCode,422,lapsed.body);assert.equal(lapsed.json().code,'id_expired');
  assert.equal((await submit(investor,draft.id,body(draft.version,docs))).statusCode>=400,true,'another party cannot submit it');
  const before=await party(broker.party);
  const sent=await submit(broker,draft.id,body(draft.version,docs));assert.equal(sent.statusCode,200,sent.body);
  let request=sent.json().approvalRequestId;
  assert.deepEqual(await party(broker.party),before,'a submitted renewal changes nothing on the party');
  assert.equal((await ok(broker,'/api/v1/me/kyc/applications/'+draft.id,'GET')).status,'submitted');

  // The submission notice can be delivered, as for a first-time check.
  const event=await one("UPDATE outbox_events SET status='processing',lease_token=gen_random_uuid(),lease_until=clock_timestamp()+interval '1 minute' WHERE aggregate_id=$1 AND event_type='kyc.submitted' RETURNING id,lease_token",[draft.id]);
  assert.equal((await one('SELECT public.outbox_dispatch_local($1,$2) done',[event.id,event.lease_token])).done,true);

  // ---- broker queue ----
  const other=await ok(investor,'/api/v1/me/applications','POST',{applicationType:'kyc_renewal'},201);
  const investorSent=await submit(investor,other.id,body(other.version,await upload(investor)));assert.equal(investorSent.statusCode,200,investorSent.body);
  const queued=async scope=>{
   const ids=[];let cursor='';
   for(;;){
    const page=await ok(boss,`/api/v1/staff/approval-queue?type=kyc_renewal&limit=1${scope}${cursor}`,'GET');
    ids.push(...page.items.map(x=>x.id));
    if(!page.hasMore)return ids;
    cursor='&'+new URLSearchParams({afterAt:page.nextCursor.requestedAt,afterId:page.nextCursor.id});
   }
  };
  const every=await queued(''),brokers=await queued('&scope=broker');
  assert.ok(every.includes(request)&&every.includes(investorSent.json().approvalRequestId));
  assert.ok(brokers.includes(request)&&!brokers.includes(investorSent.json().approvalRequestId),'only Deal Brokers in the broker queue');
  await refused(broker,'/api/v1/staff/approval-queue?scope=broker','GET',undefined,403);
  await refused(boss,'/api/v1/staff/approval-queue?scope=investor','GET',undefined,400);

  // ---- review ----
  const review='/api/v1/staff/kyc/'+request;
  await refused(reviewer,review,'GET',undefined,403);
  const assigned=await ok(boss,'/api/v1/staff/approvals/'+request+'/actions','POST',{version:1,action:'assign',assigneeId:reviewer.id});
  const detail=await ok(reviewer,review,'GET');
  assert.equal(detail.applicationType,'kyc_renewal');assert.equal(detail.previousExpiryDate,await day(-1));
  assert.equal(detail.submission.idExpiryDate,nextYear);assert.equal(detail.documents.length,2);
  assert.equal((await call(reviewer,review+'/documents/'+docs[0])).statusCode,200);
  let version=assigned.version;
  await refused(reviewer,review+'/decision','POST',{version,action:'approve'},422,'compliance_checks_required');
  for(const checkType of ['identity','address','sanctions'])version=(await ok(reviewer,review+'/checks','POST',{version,checkType,result:'pass',...(checkType==='sanctions'?{lookupReference:'Synthetic lookup 1'}:{notes:'Synthetic'})})).version;
  const decided=await ok(reviewer,review+'/decision','POST',{version,action:'approve'});
  assert.equal(decided.status,'approved');assert.equal(decided.investorActivated,false);
  assert.equal((await party(broker.party)).first_name,'After');assert.equal((await party(broker.party)).kyc_status,'approved');
  view=await profile();assert.equal(view.party.idExpiryDate,nextYear);assert.equal(view.party.idExpired,false);
  assert.ok((await ok(boss,'/api/v1/staff/approvals/'+request+'/history','GET')).items.some(x=>x.action==='approve'));
  assert.equal(Number((await one("SELECT count(*) n FROM notifications WHERE recipient_user_id=$1 AND template_code='kyc.approved'",[broker.user])).n),1);

  // ---- return, resubmit, reject, submit again ----
  const second=await ok(broker,'/api/v1/me/applications','POST',{applicationType:'kyc_renewal'},201);
  const decide=async(action,application,payload)=>{
   const r=await submit(broker,application,payload);assert.equal(r.statusCode,200,r.body);
   return ok(boss,'/api/v1/staff/kyc/'+r.json().approvalRequestId+'/decision','POST',{version:1,action,reason:'Synthetic '+action});
  };
  const approved=await party(broker.party);
  assert.equal((await decide('return',second.id,body(second.version,await upload(broker)))).status,'returned');
  let state=await ok(broker,'/api/v1/me/kyc/applications/'+second.id,'GET');
  assert.equal((await decide('reject',second.id,body(state.version,await upload(broker)))).status,'rejected');
  assert.deepEqual(await party(broker.party),approved,'returning or rejecting leaves the approved identity alone');
  view=await profile();assert.equal(view.party.idExpiryDate,nextYear);
  await ok(broker,'/api/v1/me/applications','POST',{applicationType:'kyc_renewal'},201);
 }finally{
  if(app)await app.close();
  await runtime.end();await owner.end();await evidence.close();
  delete process.env.KYC_ENCRYPTION_KEY_HEX;delete process.env.KYC_ENCRYPTION_KEY_ID;
 }
});
