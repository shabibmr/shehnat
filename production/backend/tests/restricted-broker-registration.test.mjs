import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {Pool} from 'pg';
import {buildApp} from '../dist/app.js';
import {assertRestrictedRuntime} from '../dist/db.js';
import {syntheticEvidence} from './fixtures/evidence.mjs';

const runtimeUrl=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const ownerUrl=process.env.DATABASE_URL;

test('restricted staff-created Deal Broker: create, link, documents, submission, return and independent approval',
 {skip:!runtimeUrl||!ownerUrl},async()=>{
 for(const u of [new URL(runtimeUrl),new URL(ownerUrl)]){
  assert.ok(['127.0.0.1','localhost','[::1]'].includes(u.hostname));
  assert.ok(['/shehnat_ci','/adm006_validation'].includes(u.pathname));
 }
 Object.assign(process.env,{KYC_ENCRYPTION_KEY_HEX:'ab'.repeat(32),KYC_ENCRYPTION_KEY_ID:'ci'});
 const evidence=await syntheticEvidence();
 const owner=new Pool({connectionString:ownerUrl}),runtime=new Pool({connectionString:runtimeUrl});
 const issuer='https://broker-registration-ci.invalid/';
 const config={databaseUrl:runtimeUrl,issuer,audience:'ci',jwksUrl:issuer+'jwks',port:8080,swagger:false};
 const one=async(sql,values=[])=>(await owner.query(sql,values)).rows[0];
 let app;
 try{
  await assertRestrictedRuntime(runtime);
  app=await buildApp(config,runtime,async token=>({issuer,subject:token,email:token+'@example.invalid',emailVerified:true,requireStaffMfa:true,secondFactor:'totp'}));
  let n=0;
  const call=async(who,method,url,payload,status=200,code)=>{
   const r=await app.inject({method,url:'/api/v1'+url,remoteAddress:'127.0.3.'+(who.n+10),headers:{authorization:'Bearer '+who.token},...(payload?{payload}:{})});
   assert.equal(r.statusCode,status,method+' '+url+' '+r.body);if(code)assert.equal(r.json().code,code);
   return r.headers['content-type']?.includes('json')?r.json():r.rawPayload;
  };
  const staff=async role=>{
   const token=randomUUID();
   const u=await one("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'!ci','staff','active',$2,$3) RETURNING id",[token+'@example.invalid',issuer,token]);
   await owner.query('INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code=$2',[u.id,role]);
   return {id:u.id,token,n:n++};
  };
  const boss=await staff('owner'),maker=await staff('reviewer'),checker=await staff('reviewer'),finance=await staff('finance');
  await owner.query("UPDATE approval_workflows SET status='published',published_at=now() WHERE code='manager_registration' AND status='draft' AND NOT EXISTS(SELECT 1 FROM approval_workflows WHERE code='manager_registration' AND status='published')");
  const country=(await one("SELECT id FROM countries WHERE iso2='IN'")).id;
  const root='/staff/broker-registrations';

  // ---- create: no login, no broker role; the email's owner takes it over ----
  const broker={token:randomUUID(),n:n++};
  const person={email:broker.token+'@example.invalid',firstName:'Amina',displayName:'Amina Trading'};
  await call(finance,'POST',root,person,403);
  const {partyId}=await call(maker,'POST',root,person,201);
  await call(maker,'POST',root,person,409,'email_in_use');
  await call(maker,'POST',root+'/'+partyId,undefined,409,'registration_exists');
  await call(maker,'POST',root+'/'+randomUUID(),undefined,404);
  let item=(await call(maker,'GET',root)).items.find(x=>x.partyId===partyId);
  assert.deepEqual([item.signedIn,item.kycStatus,item.status],[false,'not_submitted','draft']);
  const linked=await call(broker,'POST','/auth/register',{firstName:'Amina',displayName:'Amina Trading'},201);
  assert.equal(linked.partyId,partyId);
  await call(broker,'GET',root,undefined,403);

  // ---- documents ----
  const upload=async(documentType,status=201,code)=>(await call(maker,'POST',root+'/'+partyId+'/documents',{documentType,mimeType:'application/pdf',filename:documentType+'.pdf',base64:evidence.bytes.toString('base64')},status,code)).documentVersionId;
  const documentVersionId=await upload('trading_profile'),licenceVersionId=await upload('trade_licence'),agreementVersionId=await upload('broker_agreement');
  let state=await call(maker,'GET',root+'/'+partyId);
  assert.equal(state.documents.length,3);assert.equal(state.submitted,null);

  // ---- submission ----
  const body={version:state.version,traderType:'business',tradingName:'Amina Trading LLC',registrationCountryId:country,registrationNumber:'R-1',activities:'Rice',yearsOfExperience:3,previousShipmentCount:4,documentVersionId,licenceVersionId,agreementVersionId,acknowledged:true};
  const send=(change,status,code)=>call(maker,'POST',root+'/'+partyId+'/submission',{...body,...change},status,code);
  await send({},422,'manager_not_eligible');
  await owner.query("UPDATE parties SET last_name='K',date_of_birth='1990-01-01',nationality_id=$2,residence_country_id=$2,kyc_status='approved',kyc_verified_at=now() WHERE id=$1",[partyId,country]);
  await send({acknowledged:false},400);
  await send({registrationNumber:undefined},400,'invalid_submission');
  await send({licenceVersionId:undefined},400,'invalid_submission');
  await send({traderType:'individual'},400,'invalid_submission');
  await send({agreementVersionId:licenceVersionId},422,'broker_documents_required');
  await send({version:body.version+1},409,'stale_version');
  const first=await send({},200);
  await send({},409,'stale_version');
  await upload('trade_licence',422,'registration_closed');

  // ---- review: not by the maker; the reviewer opens every document ----
  const approvals='/staff/approvals/'+first.approvalRequestId,review='/staff/manager-applications/';
  await call(boss,'POST',approvals+'/actions',{action:'assign',assigneeId:maker.id,version:1},403);
  await call(boss,'POST',approvals+'/actions',{action:'assign',assigneeId:checker.id,version:1});
  const opened=await call(boss,'GET',review+first.approvalRequestId);
  assert.deepEqual(opened.documents.map(d=>d.document_type).sort(),['broker_agreement','trade_licence','trading_profile']);
  assert.equal(opened.profile.traderType,'business');
  for(const d of opened.documents)assert.deepEqual(await call(boss,'GET',review+first.approvalRequestId+'/documents/'+d.id),evidence.bytes);
  await call(maker,'POST',review+first.approvalRequestId+'/decision',{version:opened.version,action:'return',reason:'x'},403);
  await call(boss,'POST',review+first.approvalRequestId+'/decision',{version:opened.version,action:'return',reason:'Licence unreadable'});

  // ---- returned: prefilled, corrected, approved ----
  state=await call(maker,'GET',root+'/'+partyId);
  assert.equal(state.decisionReason,'Licence unreadable');
  assert.deepEqual(state.submitted,{traderType:'business',tradingName:'Amina Trading LLC',registrationCountryId:country,registrationNumber:'R-1',activities:'Rice',yearsOfExperience:3,previousShipmentCount:4});
  const second=await send({version:state.version,licenceVersionId:await upload('trade_licence')},200);
  const again=await call(boss,'GET',review+second.approvalRequestId);
  const done=await call(boss,'POST',review+second.approvalRequestId+'/decision',{version:again.version,action:'approve',reason:'Synthetic limit',tradingVerified:true,exposureLimitCents:'10000000'});
  assert.equal(done.partyId,partyId);
  assert.equal((await call(boss,'GET','/staff/deal-brokers/'+partyId)).partyId,partyId);
  const files=(await call(boss,'GET','/staff/deal-brokers/'+partyId+'/documents')).items;
  assert.ok(files.length>=3&&files.every(f=>f.uploadedBy==='staff'));
  await call(maker,'POST',root+'/'+partyId,undefined,422,'manager_not_eligible');
 }finally{await app?.close();await evidence.close();await runtime.end();await owner.end();}
});
