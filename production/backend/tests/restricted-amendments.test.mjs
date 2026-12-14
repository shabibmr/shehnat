import test from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {buildApp} from '../dist/app.js';
import {assertRestrictedRuntime} from '../dist/db.js';
const url=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
test('BE-20 restricted HTTP: scoped revisions, independent decisions, idempotency and preserved funding',{skip:!url||!process.env.DATABASE_URL},async()=>{
 const owner=new Pool({connectionString:process.env.DATABASE_URL});
 const runtime=new Pool({connectionString:url});
 const cfg={databaseUrl:url,issuer:'https://amendment-ci.invalid/',audience:'ci',jwksUrl:'https://amendment-ci.invalid/jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,runtime,async token=>({issuer:cfg.issuer,subject:token,email:token+'@example.invalid',emailVerified:true}));
 const call=(method,path,token,payload,key)=>app.inject({method,url:path,headers:{authorization:'Bearer '+token,...(key?{'idempotency-key':key}:{})},...(payload?{payload}:{})});
 try{
  await assertRestrictedRuntime(runtime);
  const f=(await owner.query("SELECT a.change_id,a.step_id,a.requested_by manager_id,a.evidence_version_id,p.shipment_id,l.id listing_id,ar.reviewer_id reviewer_id,(SELECT pa.user_id FROM contributions c JOIN parties pa ON pa.id=c.party_id WHERE c.listing_id=l.id AND c.source='investor' ORDER BY c.id LIMIT 1) investor_id,(SELECT id FROM ledger_accounts WHERE listing_id=l.id AND kind='escrow') escrow_id FROM shipment_amendment_requests a JOIN shipment_plan_changes p ON p.id=a.change_id JOIN shipments sh ON sh.id=p.shipment_id JOIN listings l ON l.approved_version_id=sh.listing_version_id JOIN shipment_amendment_requests ar ON ar.requested_by=a.requested_by AND ar.request_key IN ('amendment-race-a','amendment-race-b') AND ar.status='applied' WHERE a.request_key IN ('amendment-race-a','amendment-race-b') AND a.status='proposed'")).rows[0];
  assert.ok(f,'disposable amendment race fixture required');
  const manager=crypto.randomUUID(),reviewer=crypto.randomUUID(),investor=crypto.randomUUID();
  for(const [id,token] of [[f.manager_id,manager],[f.reviewer_id,reviewer],[f.investor_id,investor]]) await owner.query('UPDATE users SET oidc_issuer=$1,oidc_subject=$2 WHERE id=$3',[cfg.issuer,token,id]);
  const path='/api/v1/shipments/'+f.shipment_id+'/amendments';
  const read=await call('GET',path,manager);assert.equal(read.statusCode,200,read.body);
  assert.equal(read.json().planRevision,1);
  assert.equal(read.json().executionEnabled,false);
  // Real SQL projection vs HTTP serializer, including raw original/effective
  // fields and immutable snapshots. Compare stable data only (late is time-based).
  const projected=(await runtime.query('SELECT public.amendment_read($1,$2,0) result',[f.manager_id,f.shipment_id])).rows[0].result;
  for(const key of ['shipmentId','planRevision','effectiveCycleDays','operationsTakeover','effectivePlan','items','incidents','hasMore','incidentsHasMore','executionEnabled'])
    assert.deepEqual(read.json()[key],projected[key],key+' changed by HTTP serialization');
  const execPath='/api/v1/shipments/'+f.shipment_id+'/execution';
  const exec=await call('GET',execPath,manager);assert.equal(exec.statusCode,200,exec.body);
  const execProjection=(await runtime.query('SELECT public.shipment_execution_read($1,$2) result',[f.manager_id,f.shipment_id])).rows[0].result;
  for(const key of ['shipmentId','planRevision','effectiveCycleDays','operationsTakeover','version','derivedStage','steps','history'])
    assert.deepEqual(exec.json()[key],execProjection[key],key+' changed by HTTP serialization');
  assert.equal((await call('GET',execPath,investor)).statusCode,403);
  assert.equal((await call('GET',path,investor)).statusCode,403);
  const oldDecision='/api/v1/staff/shipment-amendments/'+f.change_id+'/decision';
  assert.equal((await call('POST',oldDecision,manager,{version:1,action:'approve',reason:'Self'})).statusCode,403);
  assert.equal((await call('POST',oldDecision,reviewer,{version:1,action:'approve',reason:'Gate closed'})).statusCode,503);
  const before=(await owner.query('SELECT balance_cents::text balance FROM ledger_balances WHERE account_id=$1',[f.escrow_id])).rows[0].balance;
  const payload={stepId:f.step_id,planRevision:1,executionVersion:2,kind:'duration',value:4,reason:'HTTP schedule revision',documentVersionId:f.evidence_version_id};
  assert.equal((await call('POST',path,investor,payload,'denied')).statusCode,403);
  const [a,b]=await Promise.all([call('POST',path,manager,payload,'amendment-http-replay'),call('POST',path,manager,payload,'amendment-http-replay')]);
  assert.deepEqual([a.statusCode,b.statusCode].sort(),[200,201],[a.body,b.body].join('\n'));
  assert.equal(a.json().id,b.json().id);
  const initial=(a.statusCode===201?a:b).json(),replay=(a.statusCode===200?a:b).json();
  assert.equal(initial.financeRequired,false);
  assert.equal(initial.replayed,false);assert.equal(replay.replayed,true);
  assert.equal(Object.hasOwn(replay,'financeRequired'),false);
  assert.equal((await call('POST',path,manager,{...payload,value:5},'amendment-http-replay')).statusCode,409);
  const d='/api/v1/staff/shipment-amendments/'+a.json().id+'/decision';
  const cancelled=await call('POST',d,manager,{version:1,action:'cancel',reason:'Withdraw'});assert.equal(cancelled.statusCode,200,cancelled.body);assert.equal(cancelled.json().status,'cancelled');
  // Exercise new structural request schema and verify cancellation without insertion.
  const newStep=crypto.randomUUID();
  const structural={...payload,kind:'add',value:{id:newStep,name:'HTTP added inspection',ownerKind:'operations',durationDays:2,stage:2,costCents:'1000',verificationRequired:true,requiredDocuments:['inspection_report']},reason:'Synthetic structural amendment'};
  const proposed=await call('POST',path,manager,structural,'amendment-http-structural');
  assert.equal(proposed.statusCode,201,proposed.body);
  assert.equal(proposed.json().financeRequired,true);
  const sd='/api/v1/staff/shipment-amendments/'+proposed.json().id+'/decision';
  assert.equal((await call('POST',sd,reviewer,{version:1,action:'approve',reason:'Gate closed'})).statusCode,503);
  assert.equal((await call('POST',sd,manager,{version:1,action:'cancel',reason:'Withdraw structural request'})).statusCode,200);
  assert.equal((await owner.query('SELECT count(*)::integer n FROM shipment_steps WHERE id=$1',[newStep])).rows[0].n,0);
  // Use dedicated synthetic finance identity, not a token shared with another test.
  const fin=crypto.randomUUID();
  const financeId=(await owner.query("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'test','staff','active',$2,$3) RETURNING id",[fin+'@example.invalid',cfg.issuer,fin])).rows[0].id;
  await owner.query("INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code='finance'",[financeId]);
  const proof=(await owner.query("SELECT sale_evidence_upload($1,$2,'incident_evidence','loss.pdf','application/pdf',10,repeat('a',64),$3,'test') result",[f.reviewer_id,f.shipment_id,crypto.randomUUID().replaceAll('-','')+crypto.randomUUID().replaceAll('-','')])).rows[0].result.documentVersionId;
  const ip='/api/v1/shipments/'+f.shipment_id+'/incidents';
  const report=await call('POST',ip,reviewer,{kind:'lost',proposedOutcome:'write_off',reason:'Synthetic loss',documentVersionId:proof},'amendment-http-incident');
  assert.equal(report.statusCode,201,report.body);
  assert.deepEqual(report.json(),{id:report.json().id,status:'reported',version:1,replayed:false});
  const idp='/api/v1/staff/shipment-incidents/'+report.json().id;
  assert.equal((await call('POST',idp+'/decision',fin,{version:1,action:'review',reason:'Independent review'})).statusCode,200);
  const incidentReplay=await call('POST',ip,reviewer,{kind:'lost',proposedOutcome:'write_off',reason:'Synthetic loss',documentVersionId:proof},'amendment-http-incident');
  assert.equal(incidentReplay.statusCode,200,incidentReplay.body);
  assert.deepEqual(incidentReplay.json(),{id:report.json().id,status:'reviewed',version:2,replayed:true});
  assert.equal((await call('POST',idp+'/execute-zero-writeoff',reviewer,{version:2,reason:'Self'})).statusCode,403);
  assert.equal((await call('POST',idp+'/execute-zero-writeoff',fin,{version:2,reason:'Gate closed'})).statusCode,503);
  // BE-20-R1: preflight is evidence-only, never a financial execution command.
  const resale=await call('POST',ip,reviewer,{kind:'rejected',proposedOutcome:'resale',reason:'Synthetic replacement sale',documentVersionId:proof},'amendment-http-resale');
  assert.equal(resale.statusCode,201,resale.body);
  const resalePath='/api/v1/staff/shipment-incidents/'+resale.json().id+'/resale-preflight';
  const invoice=(await owner.query("SELECT sale_evidence_upload($1,$2,'sale_invoice','replacement.pdf','application/pdf',10,repeat('b',64),$3,'test') result",[f.reviewer_id,f.shipment_id,crypto.randomUUID().replaceAll('-','')+crypto.randomUUID().replaceAll('-','')])).rows[0].result.documentVersionId;
  const country=(await owner.query("SELECT id FROM countries c WHERE is_active AND NOT EXISTS(SELECT 1 FROM country_restrictions r WHERE r.country_id=c.id AND r.restriction_type IN ('shipment_destination','all') AND r.effective_from<=now() AND (r.effective_to IS NULL OR r.effective_to>now()) AND r.revoked_at IS NULL) ORDER BY id LIMIT 1")).rows[0];
  assert.ok(country,'unrestricted destination fixture required');
  const input={version:1,buyerName:'Synthetic replacement '+crypto.randomUUID(),buyerCountryId:country.id,amountCents:'12345',documentVersionId:invoice};
  const snapshot=async()=> (await owner.query("SELECT to_jsonb(i) incident,(SELECT count(*)::text FROM shipment_resolutions WHERE incident_id=i.id) resolutions,(SELECT balance_cents::text FROM ledger_balances WHERE account_id=$2) escrow FROM shipment_incident_reports i WHERE i.id=$1",[resale.json().id,f.escrow_id])).rows[0];
  const original=await snapshot();
  const preflight=await call('POST',resalePath,reviewer,input);
  assert.equal(preflight.statusCode,200,preflight.body);
  assert.equal(preflight.headers['cache-control'],'no-store');
  assert.deepEqual(preflight.json(),{incidentId:resale.json().id,version:1,amountCents:'12345',countryScreenPassed:true,saleEvidenceChecked:true,knownShareholderBuyer:false,ownerReviewRequired:false,marketPriceReviewRequired:false,buyerIdentityVerificationRequired:true,financialExecutionAuthorized:false});
  assert.equal((await call('POST',resalePath,investor,input)).statusCode,403);
  assert.equal((await call('POST',resalePath,reviewer,{...input,version:2})).statusCode,409);
  assert.equal((await call('POST',resalePath,reviewer,{...input,documentVersionId:proof})).statusCode,422);
  assert.equal((await call('POST',resalePath,reviewer,{...input,buyerCountryId:crypto.randomUUID()})).statusCode,422);
  assert.equal((await call('POST',resalePath,reviewer,{...input,buyerPartyId:crypto.randomUUID()})).statusCode,400);
  const {buyerName,...namedInput}=input;
  assert.equal((await call('POST',resalePath,reviewer,{...namedInput,buyerPartyId:crypto.randomUUID()})).statusCode,422);
  // Use actual pinned buyer identity, not a guessed counterparty name.
  const oldBuyer=(await owner.query("SELECT lp.party_id,coalesce(p.display_name,lp.counterparty_name) name FROM listings l JOIN listing_parties lp ON lp.listing_version_id=l.approved_version_id LEFT JOIN parties p ON p.id=lp.party_id WHERE l.id=$1 AND lp.role_code='buyer' ORDER BY lp.id LIMIT 1",[f.listing_id])).rows[0];
  assert.ok(oldBuyer?.name,'original buyer fixture required');
  assert.equal((await call('POST',resalePath,reviewer,{...input,buyerName:oldBuyer.name})).statusCode,422);
  const ownerActor=(await owner.query("SELECT u.id FROM users u WHERE public.common_is_owner(u.id) ORDER BY u.id LIMIT 1")).rows[0];
  assert.ok(ownerActor,'disposable owner fixture required');
  // Create an isolated eligible shareholder, leaving existing contributors untouched.
  const buyerUser=(await owner.query("INSERT INTO users(email,password_hash,account_type,status) VALUES($1,'test','customer','active') RETURNING id",[crypto.randomUUID()+'@example.invalid'])).rows[0].id;
  const buyer=(await owner.query("INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at) VALUES($1,left(uuidv7()::text,30),'Synthetic',$2,'1990-01-01',$3,$3,'active','approved',now()) RETURNING id",[buyerUser,'Resale shareholder '+crypto.randomUUID(),country.id])).rows[0].id;
  await owner.query("INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES($1,'investor','active',$2,now())",[buyer,ownerActor.id]);
  await owner.query("SELECT public.owner_set_shareholder($1,$2,0,true,'Synthetic resale classification')",[ownerActor.id,buyer]);
  const journalSnapshot=async()=> (await owner.query("SELECT coalesce(jsonb_agg(to_jsonb(j) ORDER BY j.id),'[]'::jsonb) journals FROM ledger_transactions j WHERE EXISTS(SELECT 1 FROM ledger_entries e WHERE e.transaction_id=j.id AND e.account_id=$1)",[f.escrow_id])).rows[0].journals;
  const journalsBefore=await journalSnapshot();
  const classified=await call('POST',resalePath,reviewer,{...namedInput,buyerPartyId:buyer});
  assert.equal(classified.statusCode,200,classified.body);
  assert.deepEqual(classified.json(),{...preflight.json(),knownShareholderBuyer:true,ownerReviewRequired:true,marketPriceReviewRequired:true});
  // Suspended shareholder status still requires related-party review: no silent ordinary resale.
  const designation=(await owner.query("SELECT version FROM party_roles WHERE party_id=$1 AND role_code='shareholder'",[buyer])).rows[0];
  await owner.query("SELECT public.owner_shareholder_save($1,$2,$3,'suspended','Synthetic suspension')",[ownerActor.id,buyer,designation.version]);
  const suspended=await call('POST',resalePath,reviewer,{...namedInput,buyerPartyId:buyer});
  assert.equal(suspended.statusCode,200,suspended.body);
  assert.deepEqual(suspended.json(),classified.json());
  // A financial incident cannot be resolved by the ordinary decision endpoint.
  const resaleDecision='/api/v1/staff/shipment-incidents/'+resale.json().id+'/decision';
  assert.equal((await call('POST',resaleDecision,reviewer,{version:1,action:'review',reason:'Self review'})).statusCode,403);
  assert.equal((await call('POST',resaleDecision,fin,{version:1,action:'resolve',reason:'No dedicated financial resolution'})).statusCode,422);
  const changedReplay=await call('POST',ip,reviewer,{kind:'rejected',proposedOutcome:'resale',reason:'Changed evidence intent',documentVersionId:proof},'amendment-http-resale');
  assert.equal(changedReplay.statusCode,409,changedReplay.body);
  assert.deepEqual(await snapshot(),original,'denied incident decisions must preserve historical source');
  // Restriction is synthetic and revoked immediately, even if the assertion fails.
  const restriction=(await owner.query("INSERT INTO country_restrictions(country_id,restriction_type,reason,effective_from,created_by) VALUES($1,'shipment_destination','Synthetic resale regression',now(),$2) RETURNING id",[country.id,ownerActor.id])).rows[0].id;
  try {
    assert.equal((await call('POST',resalePath,reviewer,input)).statusCode,422);
  } finally {
    await owner.query("UPDATE country_restrictions SET revoked_at=now(),revoked_by=$2,version=version+1 WHERE id=$1",[restriction,ownerActor.id]);
  }
  assert.deepEqual(await journalSnapshot(),journalsBefore,'resale screening must not create or alter escrow journals');
  assert.deepEqual(await snapshot(),original,'preflight must preserve incident, resolution and escrow state');
  const progress=await call('GET','/api/v1/listings/'+f.listing_id+'/progress',investor);
  assert.equal(progress.statusCode,200,progress.body);
  assert.ok(progress.json().schedule.revisedExpectedAt);
  assert.doesNotMatch(progress.body,/evidenceVersionId|before_snapshot|HTTP schedule revision/);
  assert.equal((await owner.query('SELECT balance_cents::text balance FROM ledger_balances WHERE account_id=$1',[f.escrow_id])).rows[0].balance,before);
  for(const table of ['shipment_plan_changes','shipment_amendment_requests','shipment_incident_reports','shipment_change_events','shipment_resolutions','shipment_steps','shipment_step_requirements']){
    const p=(await runtime.query("SELECT has_table_privilege(current_user,$1,'INSERT,UPDATE,DELETE,TRUNCATE') allowed",['public.'+table])).rows[0];
    assert.equal(p.allowed,false,table);
  }
 }finally{await app.close();await runtime.end();await owner.end();}
});
