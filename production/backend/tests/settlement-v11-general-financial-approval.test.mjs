import {test} from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';import {readFile} from 'node:fs/promises';import {randomUUID} from 'node:crypto';
import {capturePreparationEvidence,captureV11AllocationCandidate,reviewV11AllocationCandidate,reviewPreparationEvidence,decideV11GeneralSettlement} from '../dist/settlement-preparation-evidence.js';
import {validatePostedReturnsPage,validatePostedReturnsSummary} from '../dist/investor-read.js';
import {buildApp} from '../dist/app.js';
const db=process.env.DATABASE_URL,restricted=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const gate='finance.v11_general_settlement_approval_enabled';

async function assertSettlementHttpRecovery(owner,runtime,args,kind,expected,foreignActor){
 const [executor,diagnosticId,candidateHash,planHash]=args;
 const cfg={databaseUrl:restricted,issuer:'https://settlement-outcome-ci.invalid/',audience:'ci',jwksUrl:'https://settlement-outcome-ci.invalid/jwks',port:8080,swagger:false};
 const ids=[executor,foreignActor];assert.notEqual(executor,foreignActor);
 const original=(await owner.query('SELECT id,oidc_issuer,oidc_subject FROM public.users WHERE id=ANY($1::uuid[])',[ids])).rows;
 assert.equal(original.length,2);
 const tokens=new Map(ids.map(id=>[id,randomUUID()]));
 const app=await buildApp(cfg,runtime,async token=>({issuer:cfg.issuer,subject:token,emailVerified:true}));
 const endpoint='/api/v1/staff/financial-command-outcomes';
 const body={family:'settlement',key:diagnosticId,kind,targetId:diagnosticId,payload:{candidateHash,planHash}};
 const call=(id,b=body)=>app.inject({method:'POST',url:endpoint,headers:id?{authorization:'Bearer '+tokens.get(id)}:{},payload:b});
 const count=async()=>(await owner.query("SELECT (SELECT count(*) FROM public.ledger_transactions)::text journals,(SELECT count(*) FROM public.outbox_events)::text outbox,(SELECT count(*) FROM public.settlement_v11_execution_receipts)::text receipts")).rows[0];
 try{
  for(const id of ids)await owner.query('UPDATE public.users SET oidc_issuer=$1,oidc_subject=$2 WHERE id=$3',[cfg.issuer,tokens.get(id),id]);
  const gates=(await owner.query("SELECT key,value FROM public.system_settings WHERE key=ANY($1)",[['finance.v11_general_settlement_execution_enabled','finance.v11_shortfall_settlement_execution_enabled']])).rows;
  assert.equal(gates.length,2);assert.ok(gates.every(x=>x.value===false));
  const before=await count();
  const good=await call(executor);assert.equal(good.statusCode,200,good.body);assert.equal(good.headers['cache-control'],'no-store');
  const result=good.json();assert.equal(result.state,'recorded');assert.equal(result.executionAuthorized,false);assert.equal(result.commandId,diagnosticId);
  for(const key of ['settlementId','settlementVersionId','journalId','zeroDistribution','listingStatus','stage','status'])assert.deepEqual(result.outcome[key],expected[key],key);
  assert.equal(result.outcome.candidateHash,candidateHash);assert.equal(result.outcome.planHash,planHash);
  if(kind==='shortfall_execute')assert.equal(result.outcome.listingClosureAuthorized,false);
  const foreign=await call(foreignActor);assert.equal(foreign.statusCode,200,foreign.body);assert.deepEqual(foreign.json(),{state:'unresolved',commandId:null,outcome:null,executionAuthorized:false});
  const absent=await call(executor,{...body,key:randomUUID()});assert.equal(absent.statusCode,200,absent.body);assert.equal(absent.json().state,'unresolved');
  for(const invalid of [{...body,key:'invalid'},{...body,payload:{candidateHash:'bad',planHash}},{...body,payload:{candidateHash,planHash,extra:true}},{...body,kind:'unknown'}]){
   const r=await call(executor,invalid);assert.equal(r.statusCode,400,r.body);
  }
  for(const conflict of [{...body,targetId:randomUUID()},{...body,kind:kind==='execute'?'shortfall_execute':'execute'},{...body,payload:{candidateHash:(candidateHash[0]==='0'?'1':'0')+candidateHash.slice(1),planHash}},{...body,payload:{candidateHash,planHash:(planHash[0]==='0'?'1':'0')+planHash.slice(1)}}]){
   const r=await call(executor,conflict);assert.equal(r.statusCode,409,r.body);
  }
  assert.equal((await call(null)).statusCode,401);
  // Revoke only this disposable actor's currently effective Treasury memberships.
  // Restore the exact original active memberships even when an assertion fails.
  const memberships=(await owner.query("SELECT DISTINCT ur.role_id FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=$1 AND ur.revoked_at IS NULL AND pm.code='treasury.manage'",[executor])).rows.map(r=>r.role_id);
  assert.ok(memberships.length>0);
  const revocation=(await owner.query("SELECT clock_timestamp()::text t")).rows[0].t;
  try{
   const changed=await owner.query('UPDATE public.user_roles SET revoked_at=$3 WHERE user_id=$1 AND role_id=ANY($2::uuid[]) AND revoked_at IS NULL',[executor,memberships,revocation]);
   assert.equal(changed.rowCount,memberships.length);
   const denied=await call(executor);assert.equal(denied.statusCode,403,denied.body);
   assert.deepEqual(await count(),before);
  }finally{
   await owner.query('UPDATE public.user_roles SET revoked_at=NULL WHERE user_id=$1 AND role_id=ANY($2::uuid[]) AND revoked_at=$3',[executor,memberships,revocation]);
  }
  const restored=await call(executor);assert.equal(restored.statusCode,200,restored.body);assert.deepEqual(restored.json(),result);

  await assert.rejects(runtime.query('SELECT * FROM public.settlement_v11_execution_receipts LIMIT 1'),/permission denied/i);
  assert.deepEqual(await count(),before);
 }finally{
  await app.close();
  for(const row of original)await owner.query('UPDATE public.users SET oidc_issuer=$1,oidc_subject=$2 WHERE id=$3',[row.oidc_issuer,row.oidc_subject,row.id]);
 }
}

test('PostgreSQL typed independent general settlement approval over a fully collected disposable v1.1 listing',{skip:!db||!restricted},async()=>{
 const address=new URL(db);assert.ok(['localhost','127.0.0.1','[::1]'].includes(address.hostname));assert.ok(['/shehnat_ci','/adm006_validation'].includes(address.pathname));
 const owner=new Pool({connectionString:db}),runtime=new Pool({connectionString:restricted}),tx=await owner.connect();
 const decide='SELECT public.decide_v11_general_settlement($1,$2,$3,$4,$5) result';
 const reject=async(sql,args,pattern)=>{await tx.query('SAVEPOINT denied');try{await assert.rejects(tx.query(sql,args),pattern)}finally{await tx.query('ROLLBACK TO SAVEPOINT denied');await tx.query('RELEASE SAVEPOINT denied')}};
 const prepare=async(listing,maker,reviewer)=>{
  const prior=(await owner.query('SELECT coalesce(max(revision),0)::int n FROM public.settlement_diagnostic_revisions WHERE listing_id=$1',[listing])).rows[0].n;
  const p=await capturePreparationEvidence(owner,maker,listing,prior);
  await reviewPreparationEvidence(owner,reviewer,p.diagnosticId,p.evidenceHash,'examined','Disposable independent source review');
  const c=await captureV11AllocationCandidate(owner,maker,p.diagnosticId,p.evidenceHash,p.liabilityHash);
  await reviewV11AllocationCandidate(owner,reviewer,p.diagnosticId,c.candidateHash,'calculation_checked','Disposable independent arithmetic review');
  return {p,c};
 };
 try{
  const template=await readFile(new URL('../../../database/tests/sale_receipt_race_fixture.sql',import.meta.url),'utf8');
  const anchor=' SELECT balance_cents INTO before_balance FROM ledger_balances WHERE account_id=escrow_id;';
  assert.equal(template.split(anchor).length,2);
  const extra=`
 UPDATE system_settings SET value='true'::jsonb WHERE key='finance.sale_receipts_enabled';
 PERFORM sale_receipt_decide(finance_user,receipt_request,1,'confirm','Disposable first receipt');
 PERFORM sale_receipt_decide(finance_user,second_request,1,'reject','Disposable unused competing request');
 result:=sale_receipt_submit(manager_user,sale_id_v,25000,now(),account_ref,'ordinary-remainder','Synthetic buyer',receipt_doc,'ordinary-remainder');
 PERFORM sale_receipt_decide(finance_user,(result->>'id')::uuid,1,'confirm','Disposable final receipt');
 FOR n IN 2..5 LOOP
  SELECT id INTO step_id_v FROM shipment_steps WHERE shipment_id=shipment_id_v AND sequence_no=n;
  result:=shipment_execute(manager_user,shipment_id_v,step_id_v,(SELECT version FROM shipment_execution_runs WHERE shipment_id=shipment_id_v),'start','[]');
  result:=shipment_execute(manager_user,shipment_id_v,step_id_v,(result->>'version')::integer,'complete','[]');
  IF (SELECT verification_required FROM shipment_steps WHERE id=step_id_v) THEN PERFORM shipment_execute(staff_id,shipment_id_v,step_id_v,(result->>'version')::integer,'verify','[]'); END IF;
 END LOOP;
 PERFORM shipment_execute(staff_id,second_shipment,NULL,0,'activate','[]');
 result:=sale_evidence_upload(manager_user,second_shipment,'sale_invoice','second-invoice.pdf','application/pdf',10,repeat('c',64),replace(uuidv7()::text,'-','')||replace(uuidv7()::text,'-',''),'test');
 invoice_doc:=(result->>'documentVersionId')::uuid;
 result:=sale_evidence_upload(manager_user,second_shipment,'sale_receipt','second-receipt.pdf','application/pdf',10,repeat('d',64),replace(uuidv7()::text,'-','')||replace(uuidv7()::text,'-',''),'test');
 shortfall_doc:=(result->>'documentVersionId')::uuid;
 result:=sale_propose(manager_user,second_shipment,'ordinary-second-invoice',current_date,65000,invoice_doc);
 PERFORM sale_confirm(finance_user,(result->>'id')::uuid,1,'Disposable second invoice');
 result:=sale_receipt_submit(manager_user,(result->>'id')::uuid,65000,now(),account_ref,'ordinary-second','Synthetic buyer',shortfall_doc,'ordinary-second');
 PERFORM sale_receipt_decide(finance_user,(result->>'id')::uuid,1,'confirm','Disposable second shipment receipt');
 FOR n IN 1..5 LOOP
  SELECT id INTO step_id_v FROM shipment_steps WHERE shipment_id=second_shipment AND sequence_no=n;
  result:=shipment_execute(manager_user,second_shipment,step_id_v,(SELECT version FROM shipment_execution_runs WHERE shipment_id=second_shipment),'start','[]');
  result:=shipment_execute(manager_user,second_shipment,step_id_v,(result->>'version')::integer,'complete','[]');
  IF (SELECT verification_required FROM shipment_steps WHERE id=step_id_v) THEN PERFORM shipment_execute(staff_id,second_shipment,step_id_v,(result->>'version')::integer,'verify','[]'); END IF;
 END LOOP;
 IF (SELECT count(*) FROM shipment_progress WHERE shipment_id IN (shipment_id_v,second_shipment) AND derived_stage=5)<>2 THEN RAISE EXCEPTION 'disposable ordinary shipment closure incomplete'; END IF;
`;
  const fixture=template.replaceAll('ci_sale_race_fixture','ci_v11_approval_fixture')
   .replace("'Synthetic only','{}','test','approved'","'Synthetic v1.1 only','{\"policy\":\"SHEHNAT-FBR-001-v1.1\"}','SHEHNAT-FBR-001-v1.1','approved'")
   .replace(anchor,extra+anchor);
  assert.notEqual(fixture,template);await owner.query(fixture);
  const n=(await owner.query('SELECT f.*,r.activated_by maker FROM public.ci_v11_approval_fixture f JOIN public.shipment_execution_runs r ON r.shipment_id=f.shipment_id')).rows[0];assert.ok(n);
  // A04 consumer-only HTTP authorization parity on the real live listing.
  // A fresh eligible non-contributor must lose access to both public reads
  // under an existing residence restriction, while owned history remains readable.
  const readConfig={databaseUrl:db,issuer:'https://a04-listing-read-ci.invalid/',audience:'ci',jwksUrl:'https://a04-listing-read-ci.invalid/jwks',port:8080,swagger:false};
  const readApp=await buildApp(readConfig,runtime,async token=>({issuer:readConfig.issuer,subject:token,email:token+'@example.invalid',emailVerified:true}));
  let restrictionId;
  try{
   const token=randomUUID(),headers={authorization:'Bearer '+token};
   const registration=await readApp.inject({method:'POST',url:'/api/v1/auth/register',headers,payload:{firstName:'Synthetic',displayName:'A04 listing consumer'}});
   assert.equal(registration.statusCode,201,registration.body);
   const consumer=registration.json();
   const residence=(await owner.query('SELECT residence_country_id id FROM public.parties WHERE user_id=$1',[n.investor_id])).rows[0].id;
   assert.ok(residence);
   await owner.query("UPDATE public.parties SET residence_country_id=$2,nationality_id=$2,date_of_birth='1990-01-01',kyc_status='approved',kyc_verified_at=now() WHERE id=$1",[consumer.partyId,residence]);
   await owner.query("INSERT INTO public.party_roles(party_id,role_code,status,approved_by,approved_at) VALUES($1,'investor','active',$2,now())",[consumer.partyId,n.finance_id]);
   const path='/api/v1/listings/'+n.listing_id;
   const detail=await readApp.inject({url:path,headers});
   assert.equal(detail.statusCode,200,detail.body);assert.equal(detail.json().id,n.listing_id);assert.equal(detail.headers['cache-control'],'no-store');
   const progress=await readApp.inject({url:path+'/progress',headers});
   assert.equal(progress.statusCode,200,progress.body);
   const historical=await readApp.inject({url:path+'/progress?versionId='+detail.json().approved_version_id,headers});
   assert.equal(historical.statusCode,404,historical.body);
   restrictionId=(await owner.query("INSERT INTO public.country_restrictions(country_id,restriction_type,reason,effective_from,created_by) VALUES($1,'investment','Disposable A04 authorization parity',now()-interval '1 minute',$2) RETURNING id",[residence,n.finance_id])).rows[0].id;
   for(const url of [path,path+'/progress']){
    const denied=await readApp.inject({url,headers});
    assert.equal(denied.statusCode,404,denied.body);assert.equal(denied.json().code,'not_found');assert.equal(denied.headers['cache-control'],'no-store');
   }
   const owned=(await runtime.query('SELECT public.investor_holding_progress($1,$2,$3) result',[n.investor_id,n.listing_id,detail.json().approved_version_id])).rows[0].result;
   assert.equal(owned.listingId,n.listing_id);assert.equal(owned.listingVersionId,detail.json().approved_version_id);
   const current=(await runtime.query('SELECT public.investor_listing_progress($1,$2) result',[n.investor_id,n.listing_id])).rows[0].result;
   assert.equal(current.listingId,n.listing_id);
   await owner.query('UPDATE public.country_restrictions SET revoked_at=now(),revoked_by=$2 WHERE id=$1',[restrictionId,n.finance_id]);
   restrictionId=undefined;
   const restored=await readApp.inject({url:path,headers});assert.equal(restored.statusCode,200,restored.body);
  }finally{
   if(restrictionId)await owner.query('UPDATE public.country_restrictions SET revoked_at=now(),revoked_by=$2 WHERE id=$1',[restrictionId,n.finance_id]);
   await readApp.close();
  }
  const {p,c}=await prepare(n.listing_id,n.maker,n.finance_id);
  assert.deepEqual(p.blockers,[]);assert.equal(c.candidate.calculation.retained,'0');
  const count=async()=> (await owner.query("SELECT (SELECT count(*) FROM public.ledger_transactions)::text journals,(SELECT count(*) FROM public.settlements)::text settlements")).rows[0];
  const before=await count();
  const args=[n.finance_id,p.diagnosticId,c.candidateHash,'approve_settlement','Disposable exact financial approval'];
  await assert.rejects(decideV11GeneralSettlement(owner,...args),/general settlement approval disabled/);
  await assert.rejects(runtime.query(decide,args),/permission denied/i);
  await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[gate]);
  await reject(decide,[n.maker,...args.slice(1)],/independent financial approver/);
  await reject(decide,[n.finance_id,p.diagnosticId,'0'.repeat(64),args[3],args[4]],/candidate mismatch/);
  const decision=(await tx.query(decide,args)).rows[0].result;
  assert.equal(decision.financialApproval,true);assert.equal(decision.postingAuthorized,false);assert.equal(decision.settlementStateChanged,false);
  assert.deepEqual((await tx.query(decide,args)).rows[0].result,decision);
  await reject(decide,[...args.slice(0,4),'Changed reason'],/financial decision conflict/);
  await reject(decide,[...args.slice(0,3),'return_for_correction',args[4]],/financial decision conflict/);
  const plan=(await tx.query('SELECT plan FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=$1',[p.diagnosticId])).rows[0].plan;
  assert.equal(plan.distributableCents,c.candidate.calculation.distributable);
  assert.equal(plan.journalLines.reduce((s,x)=>s+BigInt(x.amount_cents),0n),0n);
  assert.equal(plan.distributions.reduce((s,x)=>s+BigInt(x.amountCents),0n).toString(),plan.distributableCents);
  await tx.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=$1",[gate]);await tx.query('COMMIT');
  assert.deepEqual(await count(),before);
  assert.equal((await owner.query('SELECT count(*)::text n FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=$1',[p.diagnosticId])).rows[0].n,'1');
  await assert.rejects(owner.query('DELETE FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=$1',[p.diagnosticId]));
  await assert.rejects(runtime.query('SELECT * FROM public.settlement_v11_financial_decisions'),/permission denied/i);
  // Zero distribution must not create an artificial journal.
  const wallet=(await owner.query("SELECT a.party_id FROM public.ledger_accounts a WHERE a.kind='wallet' ORDER BY id LIMIT 1")).rows[0];
  const calc=(await owner.query("SELECT public.calculate_settlement_v11_reference($1::jsonb,0,100,0,0,600000,NULL,NULL,NULL) result",[JSON.stringify([{id:randomUUID(),source:'investor',party_id:wallet.party_id,amount_cents:'100'}])])).rows[0].result;
  const zero=(await owner.query('SELECT public.v11_general_settlement_distribution_plan($1::jsonb,$2,$3) result',[JSON.stringify(calc),wallet.party_id,n.escrow_id])).rows[0].result;
  assert.deepEqual(zero.distributions,[]);assert.deepEqual(zero.journalLines,[]);assert.equal(zero.monetaryJournalRequired,false);
  // Independently construct a fully collected historical-rule listing. Do not
  // depend on another test's transient race fixture or repin an existing rule.
  const historicalFixture=template.replaceAll('ci_sale_race_fixture','ci_v11_historical_approval_fixture').replace(anchor,extra+anchor);
  assert.notEqual(historicalFixture,template);
  await owner.query(historicalFixture);
  const old=(await owner.query('SELECT f.*,r.activated_by maker FROM public.ci_v11_historical_approval_fixture f JOIN public.shipment_execution_runs r ON r.shipment_id=f.shipment_id')).rows[0];
  assert.ok(old);assert.notEqual(old.listing_id,n.listing_id);
  const pinned=(await owner.query('SELECT r.calculation_version,r.parameters FROM public.listings l JOIN public.listing_versions v ON v.id=l.approved_version_id JOIN public.financial_rule_versions r ON r.id=v.financial_rule_version_id WHERE l.id=$1',[old.listing_id])).rows[0];
  assert.equal(pinned.calculation_version,'test');assert.notEqual(pinned.parameters.policy,'SHEHNAT-FBR-001-v1.1');
  const historical=await prepare(old.listing_id,old.maker,old.finance_id);
  assert.equal(historical.c.candidate.calculation.distributable,c.candidate.calculation.distributable);
  const oldArgs=[old.finance_id,historical.p.diagnosticId,historical.c.candidateHash,'approve_settlement','Historical rule denial'];
  await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[gate]);
  await reject(decide,oldArgs,/approved pinned v1.1 rule required/);
  const returned=(await tx.query(decide,[...oldArgs.slice(0,3),'return_for_correction','Historical candidate returned'])).rows[0].result;
  assert.equal(returned.financialApproval,false);assert.equal(returned.postingAuthorized,false);await tx.query('ROLLBACK');
  // Exercise real ordinary execution using the exact independently approved
  // candidate. All gates are enabled only inside disposable transactions.
  const executionGate='finance.v11_general_settlement_execution_enabled';
  const executionSql='SELECT public.execute_v11_general_settlement($1,$2,$3,$4) result';
  const execArgs=[n.finance_id,p.diagnosticId,c.candidateHash,decision.planHash];
  assert.equal((await owner.query('SELECT public.v11_general_settlement_execution_enabled() enabled')).rows[0].enabled,false);
  await assert.rejects(owner.query(executionSql,execArgs),/settlement execution disabled/);
  await assert.rejects(runtime.query(executionSql,execArgs),/permission denied/i);
  await assert.rejects(runtime.query('SELECT * FROM public.settlement_v11_execution_receipts'),/permission denied/i);
  const enable=async()=>tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=ANY($1)",[[gate,executionGate,'finance.internal_funding_enabled']]);
  const close=async()=>tx.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=ANY($1)",[[gate,executionGate,'finance.internal_funding_enabled']]);

  // Per-listing writer exclusion: real competing sessions, no sleeps.
  const scopedGate='finance.v11_scoped_settlement_locking_enabled';
  assert.equal((await owner.query('SELECT public.v11_scoped_settlement_locking_enabled() enabled')).rows[0].enabled,false);
  // Verify installed row and truncate guards for every mapped source table.
  const writerTables=["contribution_refunds","contributions","expense_overrun_requests","expense_payments","external_incoming_payment_claims","funding_requests","ledger_entries","listing_cancellations","listing_expense_retention_commitments","listing_parties","listing_shareholder_approvals","listing_versions","listings","sale_external_payment_registry","sale_payment_exception_verifications","sale_payment_exceptions","sale_proceeds_utilizations","settlement_allocations","settlement_diagnostic_revisions","settlement_distributions","settlement_expense_liability_evidence","settlement_preparation_evidence","settlement_preparation_evidence_reviews","settlement_v11_allocation_candidates","settlement_v11_candidate_reviews","settlement_v11_correction_candidates","settlement_v11_correction_reviews","settlement_v11_execution_receipts","settlement_v11_financial_decisions","settlement_v11_late_recovery_approvals","settlement_v11_late_recovery_candidates","settlement_v11_late_recovery_executions","settlement_v11_recoverables","settlement_v11_recovery_receipt_identities","settlement_v11_recovery_receipt_requests","settlement_v11_recovery_receipts","settlement_v11_shortfall_source_reviews","settlement_v11_shortfall_sources","settlement_versions","settlements","shipment_amendment_requests","shipment_change_events","shipment_execution_runs","shipment_expenses","shipment_incident_reports","shipment_plan_changes","shipment_receipt_requests","shipment_resolutions","shipment_sale_evidence","shipment_sale_receipts","shipment_sale_shortfalls","shipment_sales","shipment_stage_history","shipment_step_requirements","shipment_steps","shipments"];
  const installed=(await owner.query("SELECT c.relname table_name,t.tgname,t.tgenabled FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid JOIN pg_namespace ns ON ns.oid=c.relnamespace WHERE ns.nspname='public' AND NOT t.tgisinternal AND t.tgname IN ('a_v11_listing_writer','a_v11_writer_truncate') ORDER BY c.relname,t.tgname")).rows;
  assert.deepEqual(installed,writerTables.flatMap(table_name=>['a_v11_listing_writer','a_v11_writer_truncate'].map(tgname=>({table_name,tgname,tgenabled:'O'}))));
  const blocker=await owner.connect(),competitor=await owner.connect();
  const scopedLock='SELECT public.lock_v11_listing_settlement_sources($1)';
  try {
   await blocker.query('BEGIN');await competitor.query('BEGIN');
   await blocker.query("SET LOCAL statement_timeout='3s'");await competitor.query("SET LOCAL statement_timeout='3s'");
   // Actual legacy listing DML holds a shared writer barrier until rollback.
   await blocker.query('UPDATE public.listings SET version=version+1 WHERE id=$1',[n.listing_id]);
   await competitor.query('SAVEPOINT same_listing');
   await assert.rejects(competitor.query(scopedLock,[n.listing_id]),e=>e.code==='55P03');
   await competitor.query('ROLLBACK TO SAVEPOINT same_listing');
   await competitor.query(scopedLock,[old.listing_id]); // unrelated listing can lock
   await competitor.query('ROLLBACK');await blocker.query('ROLLBACK');
   await blocker.query('BEGIN');await blocker.query(scopedLock,[n.listing_id]);
   await competitor.query('BEGIN');await competitor.query("SET LOCAL statement_timeout='3s'");
   await competitor.query('SAVEPOINT same_writer');
   await assert.rejects(competitor.query('UPDATE public.listings SET version=version+1 WHERE id=$1',[n.listing_id]),e=>e.code==='55P03');
   await competitor.query('ROLLBACK TO SAVEPOINT same_writer');
   await competitor.query('UPDATE public.listings SET version=version+1 WHERE id=$1',[old.listing_id]);
   // A generic escrow movement also has to enter the listing barrier.
   await competitor.query('SAVEPOINT escrow_writer');
   const ext=(await competitor.query("SELECT id FROM public.ledger_accounts WHERE code='external:clearing'")).rows[0].id;
   const legs=JSON.stringify([{account_id:ext,amount_cents:'-1'},{account_id:n.escrow_id,amount_cents:'1'}]);
   await assert.rejects(competitor.query("SELECT public.ledger_post('disposable_writer_probe',$1,$2::jsonb)",['writer-probe:'+randomUUID(),legs]),e=>e.code==='55P03');
   await competitor.query('ROLLBACK TO SAVEPOINT escrow_writer');
   // Existing polymorphic bank claims may have no shipment source row.
   // A synthetic non-escrow journal is not verified shipment evidence;
   // its unresolved claim must still conflict with scoped execution.
   const opaqueWallet=(await competitor.query("SELECT id FROM public.ledger_accounts WHERE kind='wallet' ORDER BY id LIMIT 1")).rows[0].id;
   const opaqueLegs=JSON.stringify([{account_id:ext,amount_cents:'-1'},{account_id:opaqueWallet,amount_cents:'1'}]);
   const opaqueJournal=(await competitor.query("SELECT public.ledger_post('synthetic_receipt',$1,$2::jsonb) id",['opaque-claim:'+randomUUID(),opaqueLegs])).rows[0].id;
   const opaqueArgs=['ci-opaque',randomUUID(),randomUUID(),opaqueJournal];
   const opaqueInsert="INSERT INTO public.external_incoming_payment_claims(account_namespace,normalized_reference,source_kind,source_id,journal_id) VALUES($1,$2,'shipment_receipt',$3,$4)";
   await competitor.query('SAVEPOINT opaque_claim');
   await assert.rejects(competitor.query(opaqueInsert,opaqueArgs),e=>e.code==='55P03');
   await competitor.query('ROLLBACK TO SAVEPOINT opaque_claim');
   await blocker.query('ROLLBACK');
   await competitor.query(opaqueInsert,opaqueArgs);
   // Reverse ordering: an unresolved claim writer excludes scoped settlement.
   await blocker.query('BEGIN');
   await assert.rejects(blocker.query(scopedLock,[n.listing_id]),e=>e.code==='55P03');
   await blocker.query('ROLLBACK');await competitor.query('ROLLBACK');
   assert.equal((await owner.query('SELECT count(*)::int n FROM public.external_incoming_payment_claims WHERE journal_id=$1',[opaqueJournal])).rows[0].n,0);
  } finally {await blocker.query('ROLLBACK').catch(()=>{});await competitor.query('ROLLBACK').catch(()=>{});blocker.release();competitor.release()}
  await assert.rejects(runtime.query(scopedLock,[n.listing_id]),/permission denied/i);
  await assert.rejects(runtime.query('SELECT public.v11_resolve_writer_listing($1,$2::jsonb)',['listings',JSON.stringify({id:n.listing_id})]),/permission denied/i);


  // Enumerate actual relation locks, rather than assuming equivalent
  // exclusion from migration text. Both modes must retain every shared
  // authority table, and the fallback must cover all mapped writers.
  const metadataTables=['approval_requests','approval_subjects','document_versions','documents','financial_rule_versions','ledger_accounts','permissions','role_permissions','roles','shipment_stages','system_settings','user_roles','users'];
  const relationLocks=async(client,mode)=>(await client.query("SELECT c.relname table_name FROM pg_locks l JOIN pg_class c ON c.oid=l.relation JOIN pg_namespace ns ON ns.oid=c.relnamespace WHERE l.pid=pg_backend_pid() AND l.granted AND l.mode=$1 AND ns.nspname='public' ORDER BY c.relname",[mode])).rows.map(x=>x.table_name);
  const lockAudit=await owner.connect(),metadataWriter=await owner.connect();
  try{
   await lockAudit.query('BEGIN');
   await lockAudit.query('SELECT public.lock_v11_general_settlement_sources()');
   assert.deepEqual(await relationLocks(lockAudit,'ShareRowExclusiveLock'),[...new Set([...writerTables,...metadataTables,'ledger_transactions'])].sort());
   await lockAudit.query('ROLLBACK');
   await lockAudit.query('BEGIN');await lockAudit.query(scopedLock,[n.listing_id]);
   assert.deepEqual(await relationLocks(lockAudit,'ShareLock'),metadataTables);
   assert.deepEqual(await relationLocks(lockAudit,'ShareRowExclusiveLock'),[]);
   // Every metadata relation is protected in both acquisition orders.
   // The actual PostgreSQL lock matrix is exercised, not a mocked writer.
   for(const table of metadataTables){
    await metadataWriter.query('BEGIN');
    await assert.rejects(metadataWriter.query('LOCK TABLE public.'+table+' IN ROW EXCLUSIVE MODE NOWAIT'),e=>e.code==='55P03');
    await metadataWriter.query('ROLLBACK');
   }
   await lockAudit.query('ROLLBACK');
   for(const table of metadataTables){
    await metadataWriter.query('BEGIN');
    await metadataWriter.query('LOCK TABLE public.'+table+' IN ROW EXCLUSIVE MODE NOWAIT');
    await lockAudit.query('BEGIN');
    await assert.rejects(lockAudit.query(scopedLock,[n.listing_id]),e=>e.code==='55P03');
    await lockAudit.query('ROLLBACK');
    await metadataWriter.query('ROLLBACK');
   }
   await lockAudit.query('BEGIN');await lockAudit.query(scopedLock,[n.listing_id]);await lockAudit.query('ROLLBACK');
  }finally{await lockAudit.query('ROLLBACK').catch(()=>{});await metadataWriter.query('ROLLBACK').catch(()=>{});lockAudit.release();metadataWriter.release()}
  // Each execution gate is independently necessary in both modes; no
  // disabled path can leave a partial posting or receipt.
  const gateCheckBefore=await count();
  for(const scoped of [false,true]){
   for(const disabled of [gate,executionGate,'finance.internal_funding_enabled']){
    await tx.query('BEGIN');await enable();
    await tx.query("UPDATE public.system_settings SET value=to_jsonb($2::boolean) WHERE key=$1",[scopedGate,scoped]);
    await tx.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=$1",[disabled]);
    await reject(executionSql,execArgs,e=>e.code==='55000'&&/settlement execution disabled/.test(e.message));
    assert.equal((await tx.query('SELECT count(*)::int n FROM public.settlement_v11_execution_receipts WHERE diagnostic_id=$1',[p.diagnosticId])).rows[0].n,0);
    await tx.query('ROLLBACK');
    assert.deepEqual(await count(),gateCheckBefore);
   }
  }

  // Exercise an actually changed source, not merely a wrong caller hash.
  // The approved listing version counter changes inside a disposable
  // transaction. Scoped execution must reject the old immutable approval
  // before creating any settlement or journal, then rollback restores it.
  const staleBefore=await count();
  await tx.query('BEGIN');await enable();
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[scopedGate]);
  await tx.query('UPDATE public.listings SET version=version+1 WHERE id=$1',[n.listing_id]);
  await reject(executionSql,execArgs,e=>e.code==='40001'&&/source changed|stale .*evidence|stale financial approval candidate/.test(e.message));
  await tx.query('ROLLBACK');assert.deepEqual(await count(),staleBefore);
  assert.equal((await owner.query('SELECT count(*)::int n FROM public.settlement_v11_execution_receipts WHERE diagnostic_id=$1',[p.diagnosticId])).rows[0].n,0);
  // A genuine additional escrow journal changes the approved cash source
  // without modifying the listing version or forged snapshot data. It must
  // invalidate the exact financial approval before any settlement write.
  const cashBefore=await count();
  const approvedCash=(await owner.query('SELECT balance_cents::text n FROM public.ledger_balances WHERE account_id=$1',[n.escrow_id])).rows[0].n;
  await tx.query('BEGIN');await enable();
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[scopedGate]);
  const external=(await tx.query("SELECT id FROM public.ledger_accounts WHERE code='external:clearing'")).rows[0].id;
  const cashLines=JSON.stringify([{account_id:external,amount_cents:'-1'},{account_id:n.escrow_id,amount_cents:'1'}]);
  const extraJournal=(await tx.query("SELECT public.ledger_post('disposable_writer_probe',$1,$2::jsonb) id",['stale-cash:'+randomUUID(),cashLines])).rows[0].id;
  assert.ok(extraJournal);
  assert.equal((await tx.query('SELECT balance_cents::text n FROM public.ledger_balances WHERE account_id=$1',[n.escrow_id])).rows[0].n,String(BigInt(approvedCash)+1n));
  await reject(executionSql,execArgs,e=>e.code==='40001'&&/source changed|stale .*evidence|stale financial approval candidate/.test(e.message));
  assert.equal((await tx.query('SELECT count(*)::int n FROM public.settlement_v11_execution_receipts WHERE diagnostic_id=$1',[p.diagnosticId])).rows[0].n,0);
  await tx.query('ROLLBACK');assert.deepEqual(await count(),cashBefore);
  assert.equal((await owner.query('SELECT balance_cents::text n FROM public.ledger_balances WHERE account_id=$1',[n.escrow_id])).rows[0].n,approvedCash);
  const executionBefore=await count();
  await tx.query('BEGIN');await enable();
  await reject(executionSql,[n.maker,...execArgs.slice(1)],/independent settlement executor/);
  await reject(executionSql,[...execArgs.slice(0,3),'0'.repeat(64)],/exact independent settlement approval required/);
  const rolledBack=(await tx.query(executionSql,execArgs)).rows[0].result;
  assert.ok(rolledBack.journalId);await tx.query('ROLLBACK');
  assert.deepEqual(await count(),executionBefore);
  assert.equal((await owner.query('SELECT count(*)::text n FROM public.settlement_v11_execution_receipts WHERE diagnostic_id=$1',[p.diagnosticId])).rows[0].n,'0');
  assert.equal((await owner.query('SELECT count(*)::text n FROM public.outbox_events WHERE dedupe_key=$1',['settlement-v11:'+p.diagnosticId])).rows[0].n,'0');
  assert.equal((await owner.query('SELECT status FROM public.listings WHERE id=$1',[n.listing_id])).rows[0].status,'live');
  await tx.query('BEGIN');await enable();
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[scopedGate]);
  const executed=(await tx.query(executionSql,execArgs)).rows[0].result;
  assert.equal(executed.status,'posted');assert.equal(executed.listingStatus,'completed');assert.equal(executed.stage,6);
  assert.equal(executed.zeroDistribution,false);assert.ok(executed.journalId);
  assert.deepEqual((await tx.query(executionSql,execArgs)).rows[0].result,executed);
  await reject(executionSql,[...execArgs.slice(0,3),'1'.repeat(64)],/settlement execution replay conflict/);
  const journal=(await tx.query("SELECT jsonb_agg(jsonb_build_object('account_id',account_id,'amount_cents',amount_cents::text) ORDER BY account_id) lines FROM public.ledger_entries WHERE transaction_id=$1",[executed.journalId])).rows[0].lines;
  assert.deepEqual(journal,plan.journalLines);
  const validation=(await tx.query('SELECT * FROM public.settlement_validation WHERE settlement_version_id=$1',[executed.settlementVersionId])).rows[0];
  assert.ok(validation.allocation_totals_match&&validation.distribution_total_matches&&validation.category_totals_match);
  assert.equal((await tx.query('SELECT balance_cents::text n FROM public.ledger_balances WHERE account_id=$1',[n.escrow_id])).rows[0].n,'0');
  assert.equal((await tx.query('SELECT derived_stage FROM public.listing_progress WHERE listing_id=$1',[n.listing_id])).rows[0].derived_stage,6);
  assert.equal((await tx.query('SELECT count(*)::text n FROM public.outbox_events WHERE dedupe_key=$1',['settlement-v11:'+p.diagnosticId])).rows[0].n,'1');
  // Force all deferred validation while the transaction is still disposable.
{
  const heldGlobal=(await tx.query("SELECT count(*)::int n FROM pg_locks WHERE pid=pg_backend_pid() AND locktype='relation' AND granted AND mode='ShareRowExclusiveLock' AND relation IN ('public.shipments'::regclass,'public.contributions'::regclass,'public.ledger_entries'::regclass)")).rows[0].n;
  assert.equal(heldGlobal,0);
}
  await tx.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=$1",[scopedGate]);
  await tx.query('SET CONSTRAINTS ALL IMMEDIATE');await close();await tx.query('COMMIT');
  assert.deepEqual((await owner.query(executionSql,execArgs)).rows[0].result,executed);
  // B01 migration 212 HTTP recovery is checked after both genuine executors exist.
  assert.equal((await owner.query('SELECT status FROM public.settlements WHERE id=$1',[executed.settlementId])).rows[0].status,'posted');
  await assert.rejects(owner.query('UPDATE public.settlements SET version=version+1 WHERE id=$1',[executed.settlementId]),/posted settlement immutable/);
  await assert.rejects(owner.query('UPDATE public.listings SET version=version+1 WHERE id=$1',[n.listing_id]),/completed listing immutable/);
  await assert.rejects(owner.query('DELETE FROM public.settlement_v11_execution_receipts WHERE diagnostic_id=$1',[p.diagnosticId]));
  // Consumer-only assertions over the real committed settlement; the runtime
  // function is the subject under test, owner SQL is only the independent oracle.
  const readOwnReturns=async(user,offset=0,limit=100)=>validatePostedReturnsPage((await runtime.query('SELECT public.investor_posted_returns_page($1,$2,$3) result',[user,offset,limit])).rows[0].result,limit);
  const assertOwnPosted=async(listingId,settlementVersionId)=>{
   const own=(await owner.query("SELECT DISTINCT p.user_id FROM public.contributions c JOIN public.parties p ON p.id=c.party_id WHERE c.listing_id=$1 AND c.source='investor'",[listingId])).rows;
   assert.ok(own.length>0);
   const all=[];
   for(const investor of own){
    const expected=(await owner.query(`SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.posted_at DESC,q.allocation_id DESC),'[]'::jsonb) items FROM (
      SELECT a.id allocation_id,c.listing_id,c.listing_version_id,c.id contribution_id,a.capital_cents::text,a.profit_loss_cents::text,a.payout_cents::text,s.posted_at
      FROM public.settlement_allocations a JOIN public.contributions c ON c.id=a.contribution_id
      JOIN public.settlements s ON s.approved_version_id=a.settlement_version_id
      JOIN public.parties p ON p.id=c.party_id
      WHERE a.settlement_version_id=$1 AND c.listing_id=$2 AND p.user_id=$3 AND c.source='investor' AND s.status='posted') q`,[settlementVersionId,listingId,investor.user_id])).rows[0].items;
    assert.ok(expected.length>0);
    const page=await readOwnReturns(investor.user_id);
    assert.equal(page.hasMore,false);
    assert.deepEqual(page.items.filter(x=>x.listing_id===listingId),expected);
    const gathered=[];
    for(let offset=0;offset<=page.items.length;offset++){
     const single=await readOwnReturns(investor.user_id,offset,1);
     assert.equal(single.snapshot,page.snapshot);
     assert.equal(single.hasMore,offset+1<page.items.length);
     gathered.push(...single.items);
    }
    // IBD-12 totals cover exactly the paged own set and share its snapshot.
    const summary=validatePostedReturnsSummary((await runtime.query('SELECT public.investor_posted_returns_summary($1) result',[investor.user_id])).rows[0].result);
    const total=k=>page.items.reduce((n,x)=>n+BigInt(x[k]),0n).toString();
    assert.deepEqual(summary,{allocationCount:String(page.items.length),capitalCents:total('capital_cents'),
     profitLossCents:total('profit_loss_cents'),payoutCents:total('payout_cents'),snapshot:page.snapshot});
    assert.deepEqual(gathered,page.items);
    all.push(...expected);
   }
   return all;
  };
  const ordinaryOwn=await assertOwnPosted(n.listing_id,executed.settlementVersionId);
  assert.ok(ordinaryOwn.some(x=>BigInt(x.payout_cents)>0n));
  assert.ok(ordinaryOwn.some(x=>BigInt(x.profit_loss_cents)>0n),'ordinary fixture must prove a positive realized allocation');
  await assert.rejects(runtime.query('SELECT public.investor_posted_returns_page($1,0,100)',[n.finance_id]),e=>e.code==='42501');
  await assert.rejects(runtime.query('SELECT public.investor_posted_returns_page($1,0,101)',[n.investor_id]),e=>e.code==='22023');
  await assert.rejects(runtime.query('SELECT public.investor_posted_returns_summary($1)',[n.finance_id]),e=>e.code==='42501');

  // Actual posted correction source, not a fabricated journal. The existing
  // listing row lock must serialize concurrent same-listing capture attempts.
  // All evidence and review writes below are rolled back; no recognition,
  // correction posting, or financial gate is enabled.
  const beneficiary=(await owner.query("SELECT beneficiary_party_id party FROM public.settlement_distributions WHERE settlement_version_id=$1 AND beneficiary_party_id IS NOT NULL AND amount_cents>0 ORDER BY id LIMIT 1",[executed.settlementVersionId])).rows[0]?.party;
  assert.ok(beneficiary);
  const original=(await owner.query('SELECT public.settlement_correction_v11_source($1,$2) result',[executed.settlementId,beneficiary])).rows[0].result;
  assert.equal(original.journalId,executed.journalId);
  const corrected=String(BigInt(original.originalCents)-1n);
  const adjustment=randomUUID(),captureSql='SELECT public.capture_settlement_v11_correction($1,$2,$3,$4,$5,$6,$7) result';
  const captureArgs=[n.maker,adjustment,executed.settlementId,beneficiary,corrected,'a'.repeat(64),'Disposable correction contention'];
  const reviewSql='SELECT public.review_settlement_v11_correction($1,$2,$3,$4,$5) result';
  const correctionCounts=async()=>(await owner.query("SELECT (SELECT count(*) FROM public.settlement_v11_correction_candidates)::text candidates,(SELECT count(*) FROM public.settlement_v11_correction_reviews)::text reviews,(SELECT count(*) FROM public.settlement_v11_recoverables)::text recoverables,(SELECT count(*) FROM public.ledger_transactions)::text journals,(SELECT count(*) FROM public.audit_logs)::text audit,(SELECT count(*) FROM public.outbox_events)::text outbox")).rows[0];
  const correctionBefore=await correctionCounts(),contender=await owner.connect();
  try{
   await tx.query('BEGIN');
   const first=(await tx.query(captureSql,captureArgs)).rows[0].result;
   assert.equal(first.candidate.amounts.proposedRecoverableCents,'1');
   assert.equal(first.candidate.postingAuthorized,false);
   await contender.query('BEGIN');await contender.query("SET LOCAL lock_timeout='250ms'");await contender.query("SET LOCAL statement_timeout='3s'");
   await assert.rejects(contender.query(captureSql,captureArgs),e=>e.code==='55P03');
   await contender.query('ROLLBACK');
   assert.deepEqual(await correctionCounts(),correctionBefore);
   await tx.query('ROLLBACK');
   await tx.query('BEGIN');
   const retry=(await tx.query(captureSql,captureArgs)).rows[0].result;
   assert.equal(retry.candidateHash,first.candidateHash);
   assert.deepEqual((await tx.query(captureSql,captureArgs)).rows[0].result,retry);
   await reject(captureSql,[...captureArgs.slice(0,4),String(BigInt(corrected)+2n),...captureArgs.slice(5)],/correction identity conflict/);
   const reviewArgs=[n.finance_id,adjustment,retry.candidateHash,'evidence_examined','Disposable independent correction review'];
   await reject(reviewSql,[n.maker,...reviewArgs.slice(1)],/independent reviewer required/);
   await reject(reviewSql,[n.finance_id,adjustment,'0'.repeat(64),...reviewArgs.slice(3)],/correction source or candidate changed/);
   const review=(await tx.query(reviewSql,reviewArgs)).rows[0].result;
   assert.equal(review.financialApproval,false);assert.equal(review.receivableRecognized,false);assert.equal(review.postingAuthorized,false);
   assert.deepEqual((await tx.query(reviewSql,reviewArgs)).rows[0].result,review);
   await reject(reviewSql,[...reviewArgs.slice(0,4),'Changed review reason'],/correction already reviewed/);
   await tx.query('ROLLBACK');
   assert.deepEqual(await correctionCounts(),correctionBefore);
  }finally{await tx.query('ROLLBACK').catch(()=>{});await contender.query('ROLLBACK').catch(()=>{});contender.release()}

  // A durable nonfinancial candidate lets a second connection read the
  // exact identity before competing for the listing row lock. Recognition
  // itself remains transaction-local and is rolled back, including its gate.
  const evidence=(await owner.query("SELECT dv.id,dv.sha256::text sha FROM public.shipment_sale_evidence e JOIN public.shipments sh ON sh.id=e.shipment_id JOIN public.document_versions dv ON dv.id=e.document_version_id JOIN public.documents d ON d.id=dv.document_id WHERE sh.listing_version_id=$1 AND dv.scan_status='clean' AND d.status='active' ORDER BY dv.id LIMIT 1",[original.listingVersionId])).rows[0];
  assert.ok(evidence);assert.match(evidence.sha,/^[0-9a-f]{64}$/);
  const durableArgs=[n.maker,randomUUID(),executed.settlementId,beneficiary,corrected,evidence.sha,'Disposable listing-bound correction'];
  // Hold only the scoped advisory key, not a listing row or global
  // metadata lock, so the failure proves the new writer barrier.
  const exclusiveWriter='SELECT pg_advisory_xact_lock(public.v11_listing_writer_key($1))';
  const correctionBarrier=await owner.connect();
  try{
   await correctionBarrier.query('BEGIN');await correctionBarrier.query(exclusiveWriter,[n.listing_id]);
   await assert.rejects(owner.query(captureSql,durableArgs),e=>e.code==='55P03'&&/listing financial writer busy/.test(e.message));
  }finally{await correctionBarrier.query('ROLLBACK').catch(()=>{});correctionBarrier.release()}
  const durable=(await owner.query(captureSql,durableArgs)).rows[0].result;
  const durableReview=[n.finance_id,durable.adjustmentId,durable.candidateHash,'evidence_examined','Disposable recognition examination'];
  const recognizeSql='SELECT public.approve_settlement_v11_recoverable($1,$2,$3,$4,$5) result';
  const recognizeArgs=[n.finance_id,durable.adjustmentId,durable.candidateHash,evidence.id,'Disposable exact recognition'];
  const recognitionGate='finance.v11_correction_recoverable_recognition_enabled';
  const second=await owner.connect();
  try{
   const beforeReview=await correctionCounts();
   await tx.query('BEGIN');
   await second.query('BEGIN');await second.query(exclusiveWriter,[n.listing_id]);
   await reject(reviewSql,durableReview,e=>e.code==='55P03'&&/listing financial writer busy/.test(e.message));
   await second.query('ROLLBACK');
   const examined=(await tx.query(reviewSql,durableReview)).rows[0].result;
   await second.query('BEGIN');await second.query("SET LOCAL lock_timeout='250ms'");
   await assert.rejects(second.query(reviewSql,durableReview),e=>e.code==='55P03');
   await second.query('ROLLBACK');
   assert.deepEqual(await correctionCounts(),beforeReview);
   await tx.query('COMMIT');
   assert.deepEqual((await owner.query(reviewSql,durableReview)).rows[0].result,examined);
   const beforeRecognition=await correctionCounts();
   await assert.rejects(owner.query(recognizeSql,recognizeArgs),/correction recoverable recognition disabled/);
   // An existing review and a competing listing lock must not permit
   // recognition to bypass serialization, even with the disposable gate on.
   await second.query('BEGIN');await second.query('SELECT id FROM public.listings WHERE id=$1 FOR UPDATE',[n.listing_id]);
   await tx.query('BEGIN');await tx.query("SET LOCAL lock_timeout='250ms'");
   await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[recognitionGate]);
   await reject(recognizeSql,recognizeArgs,e=>e.code==='55P03');
   await tx.query('ROLLBACK');await second.query('ROLLBACK');
   assert.deepEqual(await correctionCounts(),beforeRecognition);
   await tx.query('BEGIN');
   await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[recognitionGate]);
   await reject(recognizeSql,[n.maker,...recognizeArgs.slice(1)],/independent financial approver required/);
   await reject(recognizeSql,[...recognizeArgs.slice(0,3),randomUUID(),recognizeArgs[4]],/clean listing-bound correction evidence required/);
   await second.query('BEGIN');await second.query(exclusiveWriter,[n.listing_id]);
   await reject(recognizeSql,recognizeArgs,e=>e.code==='55P03'&&/listing financial writer busy/.test(e.message));
   await second.query('ROLLBACK');
   const recognized=(await tx.query(recognizeSql,recognizeArgs)).rows[0].result;
   assert.equal(recognized.recognizedCents,'1');assert.equal(recognized.receivableRecognized,true);
   assert.equal(recognized.generalLedgerPosted,false);assert.equal(recognized.collectionAuthorized,false);assert.equal(recognized.postingAuthorized,false);assert.equal(recognized.offsetApplied,false);
   assert.deepEqual((await tx.query(recognizeSql,recognizeArgs)).rows[0].result,recognized);
   await reject(recognizeSql,[...recognizeArgs.slice(0,4),'Different recognition reason'],/recoverable approval conflict/);
   const read=(await tx.query('SELECT public.read_settlement_v11_recoverable($1,$2) result',[n.finance_id,durable.adjustmentId])).rows[0].result;
   assert.equal(read.recordedRecoveryCents,'0');assert.equal(read.recordedOutstandingCents,'1');
   await tx.query('ROLLBACK');
   assert.deepEqual(await correctionCounts(),beforeRecognition);
   assert.equal((await owner.query('SELECT public.settlement_v11_recoverable_enabled() enabled')).rows[0].enabled,false);
  }finally{await tx.query('ROLLBACK').catch(()=>{});await second.query('ROLLBACK').catch(()=>{});second.release()}
  // Exercise zero completion through actual independently approved and paid
  // goods expenses, with verified proceeds from the opposite shipment.
  // Original capital 100001 + receipts 130000 - paid costs 230001 = zero.
  const zeroCosts=`
 UPDATE system_settings SET value='true'::jsonb WHERE key IN ('finance.sale_proceeds_enabled','finance.treasury_overrun_enabled','finance.treasury_funding_enabled');
 DECLARE
  target_shipment uuid; source_shipment uuid; expense_doc uuid; proceeds_doc uuid; target_expense uuid; overrun_id uuid;
  source_receipt record; cost bigint; allocated bigint; expense_category uuid; doc_id uuid;
 BEGIN
  SELECT id INTO STRICT expense_category FROM expense_categories WHERE id=category;
  FOR n IN 1..2 LOOP
   target_shipment:=CASE WHEN n=1 THEN shipment_id_v ELSE second_shipment END;
   source_shipment:=CASE WHEN n=1 THEN second_shipment ELSE shipment_id_v END;
   cost:=CASE WHEN n=1 THEN 114001 ELSE 115000 END;
   INSERT INTO documents(owner_party_id,document_type,created_by) VALUES(manager_party,'expense_evidence',manager_user) RETURNING id INTO doc_id;
   INSERT INTO document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by)
   VALUES(doc_id,1,'zero-cost.pdf','application/pdf',10,repeat('e',64),uuidv7()::text,'test','clean',manager_user) RETURNING id INTO expense_doc;
   result:=sale_evidence_upload(manager_user,target_shipment,'proceeds_evidence','zero-proceeds.pdf','application/pdf',10,repeat('f',64),replace(uuidv7()::text,'-','')||replace(uuidv7()::text,'-',''),'test');
   proceeds_doc:=(result->>'documentVersionId')::uuid;
   result:=expense_propose(manager_user,target_shipment,NULL,expense_category,'goods','Disposable zero distribution cost',cost,expense_doc,'zero-cost-'||n);
   target_expense:=(result->>'id')::uuid;
   allocated:=0;
   FOR source_receipt IN SELECT id,amount_cents FROM shipment_sale_receipts WHERE shipment_id=source_shipment ORDER BY id LOOP
    result:=proceeds_propose(manager_user,source_receipt.id,target_expense,source_receipt.amount_cents,'Verified cross-shipment proceeds',proceeds_doc,'zero-proceeds-'||source_receipt.id);
    PERFORM proceeds_decide(finance_user,(result->>'id')::uuid,1,'approve','Disposable independent proceeds approval');
    allocated:=allocated+source_receipt.amount_cents;
   END LOOP;
   IF allocated<>65000 THEN RAISE EXCEPTION 'zero fixture receipt allocation mismatch'; END IF;
   result:=overrun_propose(staff_id,target_expense,1,'Documented goods cost overrun',proceeds_doc,'zero-overrun-'||n);
   overrun_id:=(result->>'id')::uuid;
   PERFORM overrun_decide(finance_user,overrun_id,1,'approve','Disposable independent overrun approval');
   result:=overrun_decide(finance_user,overrun_id,2,'execute','Authorize exact cost without extra contribution');
   IF result->>'shortfallCents' IS DISTINCT FROM '0' OR result->>'contributionId' IS NOT NULL THEN RAISE EXCEPTION 'zero fixture unexpectedly creates additional capital'; END IF;
   PERFORM expense_decide(finance_user,target_expense,2,'pay','Disposable approved goods payment','zero-payment-'||n);
  END LOOP;
 END;
 IF (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id)<>0 THEN RAISE EXCEPTION 'zero fixture escrow not exhausted by paid costs'; END IF;
 UPDATE system_settings SET value='false'::jsonb WHERE key IN ('finance.sale_proceeds_enabled','finance.treasury_overrun_enabled','finance.treasury_funding_enabled');
`;
  const zeroFixture=fixture.replaceAll('ci_v11_approval_fixture','ci_v11_zero_approval_fixture').replace(anchor,zeroCosts+anchor);
  assert.notEqual(zeroFixture,fixture);
  await owner.query(zeroFixture);
  const z=(await owner.query('SELECT f.*,r.activated_by maker FROM public.ci_v11_zero_approval_fixture f JOIN public.shipment_execution_runs r ON r.shipment_id=f.shipment_id')).rows[0];
  assert.ok(z);
  const zp=await prepare(z.listing_id,z.maker,z.finance_id);
  assert.deepEqual(zp.p.blockers,[]);
  const zcalc=zp.c.candidate.calculation;
  assert.equal(zcalc.capital,'100001');assert.equal(zcalc.gross,'-100001');assert.equal(zcalc.distributable,'0');
  assert.equal(zcalc.zeroDistribution,true);assert.equal(zcalc.monetaryJournalRequired,false);
  await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[gate]);
  const zd=(await tx.query(decide,[z.finance_id,zp.p.diagnosticId,zp.c.candidateHash,'approve_settlement','Disposable exact zero approval'])).rows[0].result;
  assert.equal(zd.financialApproval,true);
  await tx.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=$1",[gate]);await tx.query('COMMIT');
  // A zero payout posts without a journal but must still appear in the investor's own returns.
  const zeroInvestors=(await owner.query("SELECT p.user_id,count(*)::int n FROM public.contributions c JOIN public.parties p ON p.id=c.party_id WHERE c.listing_id=$1 AND c.source='investor' GROUP BY p.user_id",[z.listing_id])).rows;
  assert.ok(zeroInvestors.length>0);
  const zeroReturns=async(user,offset=0,limit=100)=>(await runtime.query('SELECT public.investor_posted_returns_page($1,$2,$3) result',[user,offset,limit])).rows[0].result;
  const notPosted=[];
  for(const i of zeroInvestors){const page=await zeroReturns(i.user_id);assert.ok(!page.items.some(x=>x.listing_id===z.listing_id));notPosted.push(page)}
  const zeroBefore=await count();
  const zargs=[z.finance_id,zp.p.diagnosticId,zp.c.candidateHash,zd.planHash];
  await tx.query('BEGIN');await enable();
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[scopedGate]);
  const ze=(await tx.query(executionSql,zargs)).rows[0].result;
  assert.equal(ze.zeroDistribution,true);assert.equal(ze.journalId,null);assert.equal(ze.status,'posted');assert.equal(ze.stage,6);
  assert.deepEqual((await tx.query(executionSql,zargs)).rows[0].result,ze);
  const za=(await tx.query('SELECT capital_cents::text,profit_loss_cents::text,payout_cents::text FROM public.settlement_allocations WHERE settlement_version_id=$1',[ze.settlementVersionId])).rows;
  assert.equal(za.length,3);assert.ok(za.every(a=>a.payout_cents==='0'&&BigInt(a.profit_loss_cents)===-BigInt(a.capital_cents)));
  assert.equal((await tx.query('SELECT count(*)::text n FROM public.settlement_distributions WHERE settlement_version_id=$1',[ze.settlementVersionId])).rows[0].n,'0');
  assert.equal((await tx.query('SELECT ledger_transaction_id FROM public.settlements WHERE id=$1',[ze.settlementId])).rows[0].ledger_transaction_id,null);
  assert.equal((await tx.query('SELECT count(*)::text n FROM public.outbox_events WHERE dedupe_key=$1',['settlement-v11:'+zp.p.diagnosticId])).rows[0].n,'1');
{
  const heldGlobal=(await tx.query("SELECT count(*)::int n FROM pg_locks WHERE pid=pg_backend_pid() AND locktype='relation' AND granted AND mode='ShareRowExclusiveLock' AND relation IN ('public.shipments'::regclass,'public.contributions'::regclass,'public.ledger_entries'::regclass)")).rows[0].n;
  assert.equal(heldGlobal,0);
}
  await tx.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=$1",[scopedGate]);
  await tx.query('SET CONSTRAINTS ALL IMMEDIATE');await close();await tx.query('COMMIT');
  const zeroAfter=await count();assert.equal(zeroAfter.journals,zeroBefore.journals);assert.equal(BigInt(zeroAfter.settlements),BigInt(zeroBefore.settlements)+1n);
  assert.deepEqual((await owner.query(executionSql,zargs)).rows[0].result,ze);
  assert.equal((await owner.query('SELECT derived_stage FROM public.listing_progress WHERE listing_id=$1',[z.listing_id])).rows[0].derived_stage,6);
  for(const [k,i] of zeroInvestors.entries()){
   const page=await zeroReturns(i.user_id),mine=page.items.filter(x=>x.listing_id===z.listing_id);
   assert.equal(mine.length,i.n);
   assert.ok(mine.every(x=>x.payout_cents==='0'&&BigInt(x.profit_loss_cents)===-BigInt(x.capital_cents)&&x.posted_at));
   assert.equal(page.items.length,notPosted[k].items.length+i.n);
   assert.notEqual(page.snapshot,notPosted[k].snapshot);
   assert.deepEqual((await zeroReturns(i.user_id,0,1)).items,page.items.slice(0,1));
  }
  const zeroOwn=await assertOwnPosted(z.listing_id,ze.settlementVersionId);
  assert.ok(zeroOwn.every(x=>x.payout_cents==='0'&&BigInt(x.profit_loss_cents)===-BigInt(x.capital_cents)));
  const outsider=(await owner.query("SELECT u.id FROM public.users u JOIN public.parties p ON p.user_id=u.id WHERE u.account_type='customer' AND u.status='active' AND NOT EXISTS(SELECT 1 FROM public.contributions c WHERE c.party_id=p.id AND c.listing_id=$1) LIMIT 1",[z.listing_id])).rows[0];
  assert.ok(outsider);
  assert.ok(!(await zeroReturns(outsider.id)).items.some(x=>x.listing_id===z.listing_id));

  // Full execution overlap on two new, independently approved real
  // listings: one monetary and one zero-distribution. The latter has no
  // shared destination account locks with the monetary listing.

  // Reuse the real overdue Treasury approval flow from the existing
  // disposable race fixture. Replace only the last investor contribution
  // in the two monetary fixture copies; keep the zero fixture unchanged.
  const treasuryTemplate=await readFile(new URL('../../../database/tests/treasury_race_fixture.sql',import.meta.url),'utf8');
  const treasuryStart=' -- Disposable test fixture: simulate elapsed time without changing production guards.';
  const treasuryEnd=' SELECT coalesce((SELECT balance_cents FROM ledger_balances WHERE account_id=treasury_id),0) INTO before_balance;';
  assert.equal(treasuryTemplate.split(treasuryStart).length,2);
  assert.equal(treasuryTemplate.split(treasuryEnd).length,2);
  const treasurySetup=treasuryStart+treasuryTemplate.split(treasuryStart)[1].split(treasuryEnd)[0];
  const finalInvestor=" PERFORM fund_listing(listing_id_v,other_user,'investor',5000,'exact-remainder');";
  const walletCheck="other_wallet) IS DISTINCT FROM 85000::numeric";
  assert.equal(fixture.split(finalInvestor).length,2);assert.equal(fixture.split(walletCheck).length,2);
  const treasuryFixture=fixture.replace(finalInvestor,`
 DECLARE
  checker_id uuid; treasury_id uuid; fr_id uuid; ar_id uuid;
  previous_days jsonb; previous_gate jsonb;
 BEGIN
  SELECT value INTO STRICT previous_days FROM system_settings WHERE key='funding.overdue_days';
  SELECT value INTO STRICT previous_gate FROM system_settings WHERE key='finance.treasury_funding_enabled';
  INSERT INTO users(email,password_hash,account_type,status) VALUES('settlement-treasury-checker-'||uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO checker_id;
  INSERT INTO user_roles(user_id,role_id) SELECT checker_id,id FROM roles WHERE code='owner';
 ${treasurySetup}
  PERFORM ledger_post('synthetic_test_credit','test:'||uuidv7(),jsonb_build_array(jsonb_build_object('account_id',external_id,'amount_cents','-5000'),jsonb_build_object('account_id',treasury_id,'amount_cents','5000')));
  PERFORM execute_overdue_treasury(fr_id,checker_id);
  IF NOT EXISTS(SELECT 1 FROM contributions WHERE listing_id=listing_id_v AND source='treasury' AND funding_request_id=fr_id AND amount_cents=5000)
  THEN RAISE EXCEPTION 'missing actual Treasury contribution'; END IF;
  UPDATE system_settings SET value=previous_days WHERE key='funding.overdue_days';
  UPDATE system_settings SET value=previous_gate WHERE key='finance.treasury_funding_enabled';
 END;
 `).replace(walletCheck,"other_wallet) IS DISTINCT FROM 90000::numeric");
  const concurrentFixture=treasuryFixture.replaceAll('ci_v11_approval_fixture','ci_v11_parallel_money_fixture');
  const concurrentZeroFixture=zeroFixture.replaceAll('ci_v11_zero_approval_fixture','ci_v11_parallel_zero_fixture');
  await owner.query(concurrentFixture);await owner.query(concurrentZeroFixture);
  const sharedFixture=treasuryFixture.replaceAll('ci_v11_approval_fixture','ci_v11_shared_money_fixture');
  await owner.query(sharedFixture);
  const moneyParallel=(await owner.query('SELECT f.*,r.activated_by maker FROM public.ci_v11_parallel_money_fixture f JOIN public.shipment_execution_runs r ON r.shipment_id=f.shipment_id')).rows[0];
  const zeroParallel=(await owner.query('SELECT f.*,r.activated_by maker FROM public.ci_v11_parallel_zero_fixture f JOIN public.shipment_execution_runs r ON r.shipment_id=f.shipment_id')).rows[0];
  assert.ok(moneyParallel&&zeroParallel);assert.notEqual(moneyParallel.listing_id,zeroParallel.listing_id);
  const sharedMoney=(await owner.query('SELECT f.*,r.activated_by maker FROM public.ci_v11_shared_money_fixture f JOIN public.shipment_execution_runs r ON r.shipment_id=f.shipment_id')).rows[0];
  assert.ok(sharedMoney);assert.notEqual(sharedMoney.listing_id,moneyParallel.listing_id);
  // Three more independent, genuinely paid zero-distribution listings.
  const scaleZeroNames=['ci_v11_scale_zero_a','ci_v11_scale_zero_b','ci_v11_scale_zero_c'];
  const scaleZeroFixtures=[];
  for(const name of scaleZeroNames){
   await owner.query(zeroFixture.replaceAll('ci_v11_zero_approval_fixture',name));
   const f=(await owner.query('SELECT f.*,r.activated_by maker FROM public.'+name+' f JOIN public.shipment_execution_runs r ON r.shipment_id=f.shipment_id')).rows[0];
   assert.ok(f);scaleZeroFixtures.push(f);
  }
  const preparedParallel=[];
  for(const f of [moneyParallel,zeroParallel,sharedMoney,...scaleZeroFixtures]){
   const prep=await prepare(f.listing_id,f.maker,f.finance_id);
   assert.deepEqual(prep.p.blockers,[]);
   await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
   await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[gate]);
   const approval=(await tx.query(decide,[f.finance_id,prep.p.diagnosticId,prep.c.candidateHash,'approve_settlement','Disposable overlap approval'])).rows[0].result;
   assert.equal(approval.financialApproval,true);
   await tx.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=$1",[gate]);await tx.query('COMMIT');
   preparedParallel.push({f,prep,args:[f.finance_id,prep.p.diagnosticId,prep.c.candidateHash,approval.planHash]});
  }
  const [moneyJob,zeroJob,sharedJob,...scaleZeroJobs]=preparedParallel;
  assert.equal(new Set(preparedParallel.map(j=>j.f.listing_id)).size,6);
  assert.equal(scaleZeroJobs.length,3);
  for(const job of scaleZeroJobs)assert.equal(job.prep.c.candidate.calculation.zeroDistribution,true);
  assert.equal(moneyJob.prep.c.candidate.calculation.zeroDistribution,false);
  assert.equal(zeroJob.prep.c.candidate.calculation.zeroDistribution,true);
  const approvedPlans=(await owner.query("SELECT diagnostic_id,plan FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=ANY($1)",[[moneyJob.prep.p.diagnosticId,sharedJob.prep.p.diagnosticId]])).rows;
  assert.equal(approvedPlans.length,2);
  const planFor=job=>approvedPlans.find(x=>x.diagnostic_id===job.prep.p.diagnosticId).plan;
  const common=planFor(moneyJob).journalLines.filter(x=>BigInt(x.amount_cents)>0n&&planFor(sharedJob).journalLines.some(y=>y.account_id===x.account_id&&BigInt(y.amount_cents)>0n));
  assert.ok(common.length>0,'monetary fixtures must share an actual credit destination');
  const sharedKinds=(await owner.query('SELECT kind FROM public.ledger_accounts WHERE id=ANY($1)',[common.map(x=>x.account_id)])).rows.map(x=>x.kind).sort();
  assert.deepEqual(sharedKinds,['revenue','treasury']);
  for(const job of [moneyJob,sharedJob]){
   const allocation=job.prep.c.candidate.calculation.allocations.filter(x=>x.source==='treasury');
   assert.equal(allocation.length,1);assert.equal(allocation[0].capital,'5000');assert.ok(BigInt(allocation[0].payout)>0n);
  }
  const commonIds=common.map(x=>x.account_id);
  const commonBalances=async()=>Object.fromEntries((await owner.query('SELECT account_id,balance_cents::text n FROM public.ledger_balances WHERE account_id=ANY($1)',[commonIds])).rows.map(x=>[x.account_id,x.n]));
  const commonBefore=await commonBalances();
  const overlapGates=[gate,executionGate,'finance.internal_funding_enabled',scopedGate];
  const settingsBefore=(await owner.query('SELECT key,value FROM public.system_settings WHERE key=ANY($1) ORDER BY key',[overlapGates])).rows;
  assert.equal(settingsBefore.length,4);assert.ok(settingsBefore.every(x=>x.value===false));
  const parallelBefore=await count(),parallel=await owner.connect(),scaleWorkers=[];
  const started=performance.now();
  try{
   // The test is guarded to loopback disposable CI databases above and
   // node tests run with concurrency=1. Both sessions must see the same
   // committed settings; changing them inside either transaction would
   // itself introduce a global metadata lock. Restore in finally.
   await owner.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=ANY($1)",[overlapGates]);
   await tx.query('BEGIN');await tx.query("SET LOCAL statement_timeout='10s'");
   const moneyResult=(await tx.query(executionSql,moneyJob.args)).rows[0].result;
   assert.equal(moneyResult.status,'posted');assert.equal(moneyResult.zeroDistribution,false);assert.ok(moneyResult.journalId);
   await parallel.query('BEGIN');await parallel.query("SET LOCAL statement_timeout='10s'");
   await parallel.query('SAVEPOINT duplicate_execution');
   await assert.rejects(parallel.query(executionSql,moneyJob.args),e=>e.code==='55P03');
   await parallel.query('ROLLBACK TO SAVEPOINT duplicate_execution');await parallel.query('RELEASE SAVEPOINT duplicate_execution');
   // Distinct listing, shared credit destination: NOWAIT account locking
   // must fail closed, without producing a receipt or other partial writes.
   await parallel.query('SAVEPOINT shared_destination');
   await assert.rejects(parallel.query(executionSql,sharedJob.args),e=>e.code==='55P03');
   await parallel.query('ROLLBACK TO SAVEPOINT shared_destination');await parallel.query('RELEASE SAVEPOINT shared_destination');
   assert.equal((await parallel.query('SELECT count(*)::int n FROM public.settlement_v11_execution_receipts WHERE diagnostic_id=$1',[sharedJob.prep.p.diagnosticId])).rows[0].n,0);
   assert.deepEqual(await commonBalances(),commonBefore);
   const zeroResult=(await parallel.query(executionSql,zeroJob.args)).rows[0].result;
   assert.equal(zeroResult.status,'posted');assert.equal(zeroResult.zeroDistribution,true);assert.equal(zeroResult.journalId,null);
   // All five independent executions must finish before any commit. Run
   // the additional three actual zero commands concurrently while the
   // first monetary and zero transactions remain open.
   for(const job of scaleZeroJobs)scaleWorkers.push({job,client:await owner.connect()});
   const scaleResults=await Promise.allSettled(scaleWorkers.map(async worker=>{
    await worker.client.query('BEGIN');await worker.client.query("SET LOCAL statement_timeout='10s'");
    worker.result=(await worker.client.query(executionSql,worker.job.args)).rows[0].result;
    assert.equal(worker.result.status,'posted');assert.equal(worker.result.zeroDistribution,true);assert.equal(worker.result.journalId,null);
   }));
   assert.ok(scaleResults.every(x=>x.status==='fulfilled'),scaleResults.map(x=>x.status==='rejected'?String(x.reason):x.status).join('; '));
   // No result may be visible outside the uncommitted transactions.
   assert.deepEqual(await count(),parallelBefore);
   for(const [client,job,result] of [[tx,moneyJob,moneyResult],[parallel,zeroJob,zeroResult],...scaleWorkers.map(x=>[x.client,x.job,x.result])]){
    assert.equal(result.stage,6);assert.equal(result.listingStatus,'completed');
    assert.equal((await client.query('SELECT balance_cents::text n FROM public.ledger_balances WHERE account_id=$1',[job.f.escrow_id])).rows[0].n,'0');
    assert.equal((await client.query('SELECT count(*)::int n FROM public.outbox_events WHERE dedupe_key=$1',['settlement-v11:'+job.prep.p.diagnosticId])).rows[0].n,1);
    await client.query('SET CONSTRAINTS ALL IMMEDIATE');
   }
   for(const worker of scaleWorkers)await worker.client.query('COMMIT');
   await parallel.query('COMMIT');await tx.query('COMMIT');
   const parallelAfter=await count();
   assert.equal(BigInt(parallelAfter.journals),BigInt(parallelBefore.journals)+1n);
   assert.equal(BigInt(parallelAfter.settlements),BigInt(parallelBefore.settlements)+5n);
   assert.deepEqual((await owner.query(executionSql,moneyJob.args)).rows[0].result,moneyResult);
   assert.deepEqual((await owner.query(executionSql,zeroJob.args)).rows[0].result,zeroResult);
   for(const worker of scaleWorkers)assert.deepEqual((await owner.query(executionSql,worker.job.args)).rows[0].result,worker.result);
   // After releasing the shared destination, the exact request must work
   // and the aggregate credit must equal both independently approved plans.
   const retryShared=(await owner.query(executionSql,sharedJob.args)).rows[0].result;
   assert.equal(retryShared.status,'posted');assert.ok(retryShared.journalId);
   assert.deepEqual((await owner.query(executionSql,sharedJob.args)).rows[0].result,retryShared);
   const finalCounts=await count();
   assert.equal(BigInt(finalCounts.journals),BigInt(parallelBefore.journals)+2n);
   assert.equal(BigInt(finalCounts.settlements),BigInt(parallelBefore.settlements)+6n);
   const afterShared=await commonBalances();
   for(const x of common){
    const secondLine=planFor(sharedJob).journalLines.find(y=>y.account_id===x.account_id);
    assert.equal(afterShared[x.account_id],String(BigInt(commonBefore[x.account_id])+BigInt(x.amount_cents)+BigInt(secondLine.amount_cents)));
   }
   console.log('Scoped full execution overlap: one monetary and four zero settlements, five overlapping transactions, shared monetary retry, elapsed ms='+Math.round(performance.now()-started));
  }finally{
   await Promise.all(scaleWorkers.map(x=>x.client.query('ROLLBACK').catch(()=>{})));for(const worker of scaleWorkers)worker.client.release();
   await tx.query('ROLLBACK').catch(()=>{});await parallel.query('ROLLBACK').catch(()=>{});parallel.release();
   await owner.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=ANY($1)",[overlapGates]);
  }
  assert.deepEqual((await owner.query('SELECT key,value FROM public.system_settings WHERE key=ANY($1) ORDER BY key',[overlapGates])).rows,settingsBefore);

  // Begin the specialized path with genuine shortfall approval and trusted
  // receipt evidence. Keep the ordinary approval/posting boundary intact.
  const remainder=" result:=sale_receipt_submit(manager_user,sale_id_v,25000,now(),account_ref,'ordinary-remainder','Synthetic buyer',receipt_doc,'ordinary-remainder');\n PERFORM sale_receipt_decide(finance_user,(result->>'id')::uuid,1,'confirm','Disposable final receipt');";
  assert.equal(fixture.split(remainder).length,2);
  const sfFixture=fixture.replaceAll('ci_v11_approval_fixture','ci_v11_shortfall_fixture').replace(remainder, `
 result:=sale_evidence_upload(staff_id,shipment_id_v,'sale_shortfall','shortfall.pdf','application/pdf',10,repeat('c',64),replace(uuidv7()::text,'-','')||replace(uuidv7()::text,'-',''),'test');
 shortfall_doc:=(result->>'documentVersionId')::uuid;
 result:=sale_shortfall_propose(staff_id,sale_id_v,(SELECT version FROM shipment_sales WHERE id=sale_id_v),'Disposable approved original shortfall',shortfall_doc);
 shortfall_id:=(result->>'id')::uuid;
 IF result->>'amountCents' IS DISTINCT FROM '25000' THEN RAISE EXCEPTION 'shortfall fixture mismatch'; END IF;
 PERFORM sale_shortfall_decide(finance_user,shortfall_id,'approve','Disposable independent shortfall approval');
 `);
  await owner.query(sfFixture);
  const sf=(await owner.query('SELECT f.*,r.activated_by maker,q.id shortfall_id FROM public.ci_v11_shortfall_fixture f JOIN public.shipment_execution_runs r ON r.shipment_id=f.shipment_id JOIN public.shipment_sale_shortfalls q ON q.sale_id=f.sale_id AND q.status=\'approved\'')).rows[0];
  assert.ok(sf);
  const shortfallSql='SELECT public.v11_approved_shortfall_source($1,$2,$3) result';
  const shortfallArgs=[sf.finance_id,sf.listing_id,sf.shortfall_id];
  const sfBefore=await count();
  await assert.rejects(runtime.query(shortfallSql,shortfallArgs),/permission denied/i);
  await assert.rejects(owner.query(shortfallSql,shortfallArgs),/consistent shortfall source transaction required/);
  await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
  const verified=(await tx.query(shortfallSql,shortfallArgs)).rows[0].result;
  assert.equal(verified.source.invoiceCents,'65000');assert.equal(verified.source.receivedCents,'40000');assert.equal(verified.source.shortfallCents,'25000');
  assert.equal(verified.source.receipts.length,1);assert.equal(verified.source.financialApproval,false);assert.equal(verified.source.postingAuthorized,false);assert.match(verified.sourceHash,/^[0-9a-f]{64}$/);
  assert.deepEqual((await tx.query(shortfallSql,shortfallArgs)).rows[0].result,verified);
  await reject(shortfallSql,[sf.finance_id,n.listing_id,sf.shortfall_id],/approved original shortfall source required/);
  await tx.query('ROLLBACK');

  const captureShortfall='SELECT public.capture_v11_shortfall_source($1,$2,$3,$4) result';
  const reviewShortfall='SELECT public.review_v11_shortfall_source($1,$2,$3,$4,$5) result';
  const captureArgsSf=[sf.maker,sf.listing_id,sf.shortfall_id,verified.sourceHash];
  const reviewArgsSf=[sf.finance_id,sf.shortfall_id,verified.sourceHash,'evidence_examined','Disposable independent shortfall source examination'];
  const sourceCounts=async()=>(await owner.query("SELECT (SELECT count(*) FROM public.settlement_v11_shortfall_sources)::text sources,(SELECT count(*) FROM public.settlement_v11_shortfall_source_reviews)::text reviews,(SELECT count(*) FROM public.audit_logs)::text audit")).rows[0];
  const evidenceBefore=await sourceCounts();
  await assert.rejects(runtime.query(captureShortfall,captureArgsSf),/permission denied/i);
  await assert.rejects(runtime.query(reviewShortfall,reviewArgsSf),/permission denied/i);
  const sfContender=await owner.connect();
  try{
   await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
   await reject(captureShortfall,[...captureArgsSf.slice(0,3),'0'.repeat(64)],/shortfall source changed/);
   const captured=(await tx.query(captureShortfall,captureArgsSf)).rows[0].result;
   assert.equal(captured.financialApproval,false);assert.equal(captured.postingAuthorized,false);assert.equal(captured.sourceFrozen,false);
   assert.deepEqual((await tx.query(captureShortfall,captureArgsSf)).rows[0].result,captured);
   await sfContender.query('BEGIN ISOLATION LEVEL REPEATABLE READ');await sfContender.query("SET LOCAL lock_timeout='250ms'");
   await assert.rejects(sfContender.query(captureShortfall,captureArgsSf),e=>e.code==='55P03');
   await sfContender.query('ROLLBACK');
   await reject(captureShortfall,[sf.finance_id,...captureArgsSf.slice(1)],/shortfall capture conflict/);
   await reject(reviewShortfall,[sf.maker,...reviewArgsSf.slice(1)],/independent shortfall reviewer required/);
   const reviewed=(await tx.query(reviewShortfall,reviewArgsSf)).rows[0].result;
   assert.equal(reviewed.financialApproval,false);assert.equal(reviewed.postingAuthorized,false);assert.equal(reviewed.disposition,'evidence_examined');
   assert.deepEqual((await tx.query(reviewShortfall,reviewArgsSf)).rows[0].result,reviewed);
   await reject(reviewShortfall,[...reviewArgsSf.slice(0,4),'Different examination reason'],/shortfall review conflict/);
   await tx.query("SELECT public.sale_shortfall_decide($1,$2,'reopen','Disposable source changed after review')",[sf.finance_id,sf.shortfall_id]);
   await reject(reviewShortfall,reviewArgsSf,/approved original shortfall source required/);
   await tx.query('ROLLBACK');
   assert.deepEqual(await sourceCounts(),evidenceBefore);assert.deepEqual(await count(),sfBefore);
  }finally{await tx.query('ROLLBACK').catch(()=>{});await sfContender.query('ROLLBACK').catch(()=>{});sfContender.release()}
  const sfPrep=await prepare(sf.listing_id,sf.maker,sf.finance_id);
  assert.ok(sfPrep.p.blockers.includes('outstanding_obligations'));
  await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[gate]);
  await reject(decide,[sf.finance_id,sfPrep.p.diagnosticId,sfPrep.c.candidateHash,'approve_settlement','Ordinary shortfall denial'],/specialized case pending/);
  await tx.query('ROLLBACK');
  await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
  await tx.query("SELECT public.sale_shortfall_decide($1,$2,'reopen','Disposable stale source regression')",[sf.finance_id,sf.shortfall_id]);
  await reject(shortfallSql,shortfallArgs,/approved original shortfall source required/);
  await tx.query('ROLLBACK');
  assert.deepEqual(await count(),sfBefore);

  // Prove the review race against an already committed source, not merely
  // capture and review within the same transaction. A genuine reopen writer
  // must also be excluded while the independent reviewer holds the listing.
  const durableSfBefore=await sourceCounts();
  const reviewRace=await owner.connect();
  let durableSfCapture,durableSfReview;
  try{
   await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
   await reviewRace.query('BEGIN');await reviewRace.query(exclusiveWriter,[sf.listing_id]);
   await reject(captureShortfall,captureArgsSf,e=>e.code==='55P03'&&/listing financial writer busy/.test(e.message));
   await reviewRace.query('ROLLBACK');
   durableSfCapture=(await tx.query(captureShortfall,captureArgsSf)).rows[0].result;
   await tx.query('COMMIT');
   await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
   await reviewRace.query('BEGIN');await reviewRace.query(exclusiveWriter,[sf.listing_id]);
   await reject(reviewShortfall,reviewArgsSf,e=>e.code==='55P03'&&/listing financial writer busy/.test(e.message));
   await reviewRace.query('ROLLBACK');
   durableSfReview=(await tx.query(reviewShortfall,reviewArgsSf)).rows[0].result;
   await reviewRace.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
   await reviewRace.query("SET LOCAL lock_timeout='250ms'");
   await assert.rejects(reviewRace.query(reviewShortfall,reviewArgsSf),e=>e.code==='55P03');
   await reviewRace.query('ROLLBACK');
   await reviewRace.query('BEGIN');
   await reviewRace.query("SET LOCAL lock_timeout='250ms'");
   await assert.rejects(reviewRace.query("SELECT public.sale_shortfall_decide($1,$2,'reopen','Disposable conflicting reopen')",[sf.finance_id,sf.shortfall_id]),e=>e.code==='55P03');
   await reviewRace.query('ROLLBACK');
   await tx.query('COMMIT');
   const durableSfAfter=await sourceCounts();
   assert.equal(BigInt(durableSfAfter.sources),BigInt(durableSfBefore.sources)+1n);
   assert.equal(BigInt(durableSfAfter.reviews),BigInt(durableSfBefore.reviews)+1n);
   assert.equal(BigInt(durableSfAfter.audit),BigInt(durableSfBefore.audit)+2n);
   await reviewRace.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
   assert.deepEqual((await reviewRace.query(captureShortfall,captureArgsSf)).rows[0].result,durableSfCapture);
   assert.deepEqual((await reviewRace.query(reviewShortfall,reviewArgsSf)).rows[0].result,durableSfReview);
   await reviewRace.query('COMMIT');
   assert.deepEqual(await sourceCounts(),durableSfAfter);
   await tx.query('BEGIN');
   await tx.query("SELECT public.sale_shortfall_decide($1,$2,'reopen','Disposable reopen after review commit')",[sf.finance_id,sf.shortfall_id]);
   await tx.query('ROLLBACK');
   assert.deepEqual(await sourceCounts(),durableSfAfter);
   await assert.rejects(owner.query('UPDATE public.settlement_v11_shortfall_sources SET source_hash=source_hash WHERE shortfall_id=$1',[sf.shortfall_id]),/immutable|mutation/i);
   await assert.rejects(owner.query('DELETE FROM public.settlement_v11_shortfall_source_reviews WHERE shortfall_id=$1',[sf.shortfall_id]),/immutable|mutation/i);
   await assert.rejects(runtime.query('SELECT * FROM public.settlement_v11_shortfall_sources'),/permission denied/i);
   await assert.rejects(runtime.query('SELECT * FROM public.settlement_v11_shortfall_source_reviews'),/permission denied/i);
  }finally{await tx.query('ROLLBACK').catch(()=>{});await reviewRace.query('ROLLBACK').catch(()=>{});reviewRace.release()}
  assert.deepEqual(await count(),sfBefore);


  // Exact nonposting preview over the already committed reviewed shortfall
  // and independently examined v1.1 candidate. Never bypass its blockers.
  const previewSql='SELECT public.preview_v11_shortfall_settlement($1,$2,$3,$4,$5) result';
  const previewArgs=[sf.finance_id,sfPrep.p.diagnosticId,sfPrep.c.candidateHash,sf.shortfall_id,verified.sourceHash];
  const previewBefore=await sourceCounts();
  await assert.rejects(runtime.query(previewSql,previewArgs),/permission denied/i);
  await assert.rejects(owner.query(previewSql,previewArgs),/consistent shortfall preview transaction required/);
  await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
  await reject(previewSql,[sf.maker,...previewArgs.slice(1)],/independent shortfall preview reviewer required/);
  await reject(previewSql,[...previewArgs.slice(0,2),'0'.repeat(64),...previewArgs.slice(3)],/shortfall preview candidate mismatch/);
  await reject(previewSql,[...previewArgs.slice(0,4),'0'.repeat(64)],/shortfall preview source mismatch/);
  const shortfallPreview=(await tx.query(previewSql,previewArgs)).rows[0].result;
  assert.match(shortfallPreview.previewHash,/^[0-9a-f]{64}$/);
  const sp=shortfallPreview.preview;
  assert.deepEqual(sp.calculation,sfPrep.c.candidate.calculation);
  assert.equal(sp.shortfallSource.shortfallCents,'25000');
  assert.equal(sp.shortfallSource.reconciliation.receivedCents,'105000');
  assert.equal(sp.policyDecisionRequired,true);
  for(const key of ['financialApproval','postingAuthorized','executionEnabled','sourceFrozen','receivableRecognized','settlementStateChanged'])assert.equal(sp[key],false);
  assert.equal(sp.referenceDistribution.postingAuthorized,false);
  assert.ok(sp.blockers.includes('specialized_shortfall_posting_policy_required'));
  for(const item of sfPrep.c.candidate.blockers)assert.ok(sp.blockers.includes(item));
  assert.equal(sp.referenceDistribution.distributableCents,sp.calculation.distributable);
  assert.equal(sp.referenceDistribution.journalLines.reduce((sum,line)=>sum+BigInt(line.amount_cents),0n),0n);
  assert.deepEqual((await tx.query(previewSql,previewArgs)).rows[0].result,shortfallPreview);
  await tx.query("SELECT public.sale_shortfall_decide($1,$2,'reopen','Disposable stale preview source')",[sf.finance_id,sf.shortfall_id]);
  await reject(previewSql,previewArgs,/approved original shortfall source required/);
  await tx.query('ROLLBACK');
  assert.deepEqual(await sourceCounts(),previewBefore);
  assert.deepEqual(await count(),sfBefore);


  // Separate independently authorized financial decision, still no posting.
  const sfApprovalGate='finance.v11_shortfall_settlement_approval_enabled';
  const sfApprove='SELECT public.approve_v11_shortfall_settlement($1,$2,$3,$4,$5,$6,$7) result';
  const sfApprovalArgs=[...previewArgs,shortfallPreview.previewHash,'Disposable exact shortfall financial approval'];
  const approvalCount=async()=>(await owner.query("SELECT count(*)::text n FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=$1",[sfPrep.p.diagnosticId])).rows[0].n;
  assert.equal(await approvalCount(),'0');
  assert.equal((await owner.query('SELECT public.v11_shortfall_settlement_approval_enabled() enabled')).rows[0].enabled,false);
  await assert.rejects(runtime.query(sfApprove,sfApprovalArgs),/permission denied/i);
  await assert.rejects(owner.query(sfApprove,sfApprovalArgs),/shortfall settlement approval disabled/);
  await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[sfApprovalGate]);
  await reject(sfApprove,[sf.maker,...sfApprovalArgs.slice(1)],/independent shortfall preview reviewer required/);
  await reject(sfApprove,[...sfApprovalArgs.slice(0,5),'0'.repeat(64),sfApprovalArgs[6]],/shortfall financial preview changed/);
  const shortfallApproval=(await tx.query(sfApprove,sfApprovalArgs)).rows[0].result;
  assert.equal(shortfallApproval.financialApproval,true);
  assert.equal(shortfallApproval.postingAuthorized,false);assert.equal(shortfallApproval.listingClosureAuthorized,false);
  assert.match(shortfallApproval.planHash,/^[0-9a-f]{64}$/);
  assert.deepEqual((await tx.query(sfApprove,sfApprovalArgs)).rows[0].result,shortfallApproval);
  await reject(sfApprove,[...sfApprovalArgs.slice(0,6),'Conflicting decision reason'],/shortfall financial decision conflict/);
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[gate]);
  await reject(decide,[sf.finance_id,sfPrep.p.diagnosticId,sfPrep.c.candidateHash,'approve_settlement',sfApprovalArgs[6]],/specialized financial decision requires dedicated command/);
  await tx.query('ROLLBACK');
  assert.equal(await approvalCount(),'0');
  assert.deepEqual(await count(),sfBefore);
  assert.equal((await owner.query('SELECT public.v11_shortfall_settlement_approval_enabled() enabled')).rows[0].enabled,false);

  // Dedicated posting against a genuine approved shortfall. First persist
  // the approval in a disposable CI transaction, leaving its gate disabled.
  await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[sfApprovalGate]);
  const committedSfApproval=(await tx.query(sfApprove,sfApprovalArgs)).rows[0].result;
  await tx.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=$1",[sfApprovalGate]);
  await tx.query('COMMIT');
  assert.equal(await approvalCount(),'1');
  const sfExecute='SELECT public.execute_v11_shortfall_settlement($1,$2,$3,$4) result';
  const sfExecGate='finance.v11_shortfall_settlement_execution_enabled';
  const sfExecArgs=[sf.finance_id,sfPrep.p.diagnosticId,sfPrep.c.candidateHash,committedSfApproval.planHash];
  const sfExecutionBefore=await count();
  await assert.rejects(runtime.query(sfExecute,sfExecArgs),/permission denied/i);
  await assert.rejects(owner.query(sfExecute,sfExecArgs),/settlement execution disabled/);
  for(const mode of [false,true]){
   await tx.query('BEGIN');
   await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=ANY($1)",[[sfApprovalGate,sfExecGate,'finance.internal_funding_enabled']]);
   await tx.query("UPDATE public.system_settings SET value=to_jsonb($2::boolean) WHERE key=$1",[scopedGate,mode]);
   await reject(sfExecute,[sf.maker,...sfExecArgs.slice(1)],/independent settlement executor required/);
   await reject(sfExecute,[...sfExecArgs.slice(0,3),'0'.repeat(64)],/exact independent settlement approval required/);
   const originalShortfall=(await tx.query('SELECT to_jsonb(f) source FROM public.shipment_sale_shortfalls f WHERE id=$1',[sf.shortfall_id])).rows[0].source;
   const sfPosted=(await tx.query(sfExecute,sfExecArgs)).rows[0].result;
   assert.equal(sfPosted.status,'posted');assert.equal(sfPosted.listingStatus,'live');assert.equal(sfPosted.stage,5);
   assert.equal(sfPosted.listingClosureAuthorized,false);assert.ok(sfPosted.journalId);
   assert.deepEqual((await tx.query(sfExecute,sfExecArgs)).rows[0].result,sfPosted);
   assert.equal((await tx.query('SELECT status FROM public.listings WHERE id=$1',[sf.listing_id])).rows[0].status,'live');
   assert.deepEqual((await tx.query('SELECT to_jsonb(f) source FROM public.shipment_sale_shortfalls f WHERE id=$1',[sf.shortfall_id])).rows[0].source,originalShortfall);
   assert.equal((await tx.query('SELECT balance_cents::text cents FROM public.ledger_balances WHERE account_id=$1',[sf.escrow_id])).rows[0].cents,'0');
   assert.equal((await tx.query("SELECT count(*)::int n FROM public.outbox_events WHERE aggregate_id=$1 AND event_type='settlement.shortfall_posted'",[sfPosted.settlementId])).rows[0].n,1);
   await reject('UPDATE public.listings SET version=version+1 WHERE id=$1',[sf.listing_id],/specialized settled listing requires dedicated lifecycle command/);
   await reject(executionSql,sfExecArgs,/specialized settlement execution requires dedicated adapter/);
   await tx.query('SET CONSTRAINTS ALL IMMEDIATE');
   await tx.query('ROLLBACK');
   assert.deepEqual(await count(),sfExecutionBefore);
  }
  assert.equal((await owner.query('SELECT public.v11_shortfall_settlement_execution_enabled() enabled')).rows[0].enabled,false);
  assert.equal((await owner.query('SELECT public.v11_shortfall_settlement_approval_enabled() enabled')).rows[0].enabled,false);

  // No positive specialized posting exists yet. Use actual ordinary and
  // zero posted originals and a genuine independently approved shortfall
  // belonging to a DIFFERENT listing. Reject rather than invent a source.
  const receiptGateKeys=['finance.v11_post_settlement_receipt_enabled','finance.sale_receipts_enabled','finance.internal_funding_enabled'];
  const readReceiptGates=async()=>(await owner.query('SELECT key,value FROM public.system_settings WHERE key=ANY($1) ORDER BY key',[receiptGateKeys])).rows;
  const savedReceiptGates=await readReceiptGates();
  assert.equal(savedReceiptGates.length,3);assert.ok(savedReceiptGates.every(x=>x.value===false));
  const recoveryCounts=async()=>(await owner.query("SELECT (SELECT count(*) FROM public.settlement_v11_recovery_receipt_requests)::text requests,(SELECT count(*) FROM public.settlement_v11_recovery_receipts)::text receipts,(SELECT count(*) FROM public.external_incoming_payment_claims)::text claims,(SELECT count(*) FROM public.ledger_transactions)::text journals,(SELECT count(*) FROM public.audit_logs)::text audit")).rows[0];
  const recoveryBefore=await recoveryCounts();
  const submitRecovery='SELECT public.submit_v11_recovery_receipt($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) result';
  const later=(await owner.query('SELECT clock_timestamp()::text t')).rows[0].t;
  const badRecovery=[n.maker,randomUUID(),executed.settlementId,sf.shortfall_id,'1',later,n.account_ref,'cross-listing-recovery',n.evidence_id,'Disposable unrelated shortfall denial'];
  await assert.rejects(runtime.query(submitRecovery,badRecovery),/permission denied/i);
  await tx.query('BEGIN');
  await reject(submitRecovery,badRecovery,/post-settlement receipt disabled/);
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=ANY($1)",[receiptGateKeys]);
  await reject(submitRecovery,badRecovery,/approved original shortfall recovery source required/);
  await reject(submitRecovery,[...badRecovery.slice(0,2),ze.settlementId,...badRecovery.slice(3)],/original settlement journal validation unavailable/);
  const preSettlementTime=(await tx.query("SELECT (posted_at-interval '1 second')::text t FROM public.settlements WHERE id=$1",[executed.settlementId])).rows[0].t;
  await reject(submitRecovery,[...badRecovery.slice(0,5),preSettlementTime,...badRecovery.slice(6)],/original posted settlement and later receipt required/);
  await tx.query('ROLLBACK');
  assert.deepEqual(await recoveryCounts(),recoveryBefore);
  assert.deepEqual(await readReceiptGates(),savedReceiptGates);
  assert.deepEqual(await count(),sfExecutionBefore);

  // Commit the genuine specialized settlement before testing independent
  // post-settlement receipt transactions. No fabricated posted original.
  await tx.query('BEGIN');
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=ANY($1)",[[sfApprovalGate,sfExecGate,'finance.internal_funding_enabled',scopedGate]]);
  const durableShortfall=(await tx.query(sfExecute,sfExecArgs)).rows[0].result;
  await tx.query('SET CONSTRAINTS ALL IMMEDIATE');
  await tx.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=ANY($1)",[[sfApprovalGate,sfExecGate,'finance.internal_funding_enabled',scopedGate]]);
  await tx.query('COMMIT');
  const postedCounts=await count();
  assert.equal(BigInt(postedCounts.journals),BigInt(sfExecutionBefore.journals)+1n);
  assert.equal(BigInt(postedCounts.settlements),BigInt(sfExecutionBefore.settlements)+1n);
  assert.deepEqual((await owner.query(sfExecute,sfExecArgs)).rows[0].result,durableShortfall);
  // Both actors are genuine Treasury executors on different original settlements.
  await assertSettlementHttpRecovery(owner,runtime,execArgs,'execute',executed,sfExecArgs[0]);
  await assertSettlementHttpRecovery(owner,runtime,sfExecArgs,'shortfall_execute',durableShortfall,execArgs[0]);
  const freshDoc=(await owner.query("SELECT public.sale_evidence_upload($1,$2,'sale_receipt','synthetic-recovery.pdf','application/pdf',10,$3,$4,'test') result",[sf.maker,sf.shipment_id,'e'.repeat(64),randomUUID().replaceAll('-','')+randomUUID().replaceAll('-','')])).rows[0].result.documentVersionId;
  const receiptId=randomUUID(),bankRef='ci-recovery-'+receiptId;
  const received=(await owner.query('SELECT clock_timestamp()::text t')).rows[0].t;
  const goodRecovery=[sf.maker,receiptId,durableShortfall.settlementId,sf.shortfall_id,'1000',received,sf.account_ref,bankRef,freshDoc,'Disposable verified late bank credit'];
  const confirmRecovery='SELECT public.confirm_v11_recovery_receipt($1,$2,$3) result';
  const confirmArgs=[sf.finance_id,receiptId,'Independent disposable bank verification'];
  // LRC-15: a second genuinely prepared/reviewed/posted original, not a
  // fabricated settlement. The shared external clearing row intentionally
  // serializes actual new submissions even across independent listing scopes.
  await owner.query(sfFixture.replaceAll('ci_v11_shortfall_fixture','ci_v11_shortfall_fixture_b'));
  const sfB=(await owner.query("SELECT f.*,r.activated_by maker,q.id shortfall_id FROM public.ci_v11_shortfall_fixture_b f JOIN public.shipment_execution_runs r ON r.shipment_id=f.shipment_id JOIN public.shipment_sale_shortfalls q ON q.sale_id=f.sale_id AND q.status='approved'")).rows[0];
  assert.ok(sfB);assert.notEqual(sfB.listing_id,sf.listing_id);assert.notEqual(sfB.account_ref,sf.account_ref);
  await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
  const verifiedB=(await tx.query(shortfallSql,[sfB.finance_id,sfB.listing_id,sfB.shortfall_id])).rows[0].result;
  await tx.query(captureShortfall,[sfB.maker,sfB.listing_id,sfB.shortfall_id,verifiedB.sourceHash]);
  await tx.query(reviewShortfall,[sfB.finance_id,sfB.shortfall_id,verifiedB.sourceHash,'evidence_examined','Disposable second source examination']);
  await tx.query('COMMIT');
  const prepB=await prepare(sfB.listing_id,sfB.maker,sfB.finance_id);
  const previewArgsB=[sfB.finance_id,prepB.p.diagnosticId,prepB.c.candidateHash,sfB.shortfall_id,verifiedB.sourceHash];
  await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
  const previewB=(await tx.query(previewSql,previewArgsB)).rows[0].result;
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[sfApprovalGate]);
  const approvalB=(await tx.query(sfApprove,[...previewArgsB,previewB.previewHash,'Disposable second financial approval'])).rows[0].result;
  await tx.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=$1",[sfApprovalGate]);
  await tx.query('COMMIT');
  await tx.query('BEGIN');
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=ANY($1)",[[sfApprovalGate,sfExecGate,'finance.internal_funding_enabled',scopedGate]]);
  const postedB=(await tx.query(sfExecute,[sfB.finance_id,prepB.p.diagnosticId,prepB.c.candidateHash,approvalB.planHash])).rows[0].result;
  await tx.query('SET CONSTRAINTS ALL IMMEDIATE');
  await tx.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=ANY($1)",[[sfApprovalGate,sfExecGate,'finance.internal_funding_enabled',scopedGate]]);
  await tx.query('COMMIT');
  const uploadRecovery=async(f,hash)=>(await owner.query("SELECT public.sale_evidence_upload($1,$2,'sale_receipt','synthetic-recovery-extra.pdf','application/pdf',10,$3,$4,'test') result",[f.maker,f.shipment_id,hash.repeat(64),randomUUID().replaceAll('-','')+randomUUID().replaceAll('-','')])).rows[0].result.documentVersionId;
  const extraDoc=await uploadRecovery(sf,'a');
  const docB=await uploadRecovery(sfB,'b');
  const timeB=(await owner.query('SELECT clock_timestamp()::text t')).rows[0].t;
  const recoveryB=[sfB.maker,randomUUID(),postedB.settlementId,sfB.shortfall_id,'1000',timeB,sfB.account_ref,bankRef,docB,'Disposable independent listing receipt'];
  const positiveBefore=await recoveryCounts();
  const race=await owner.connect();
  try{
   // Gates temporarily enabled ONLY in the isolated disposable database.
   await owner.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=ANY($1)",[receiptGateKeys]);
   // LRC-01..05: genuine posted typed source; reject invalid receipt
   // amounts, unrelated/reused evidence, invalid bank and dirty escrow.
   const assertOriginal='SELECT public.assert_v11_recovery_original_source($1,$2)';
   await owner.query(assertOriginal,[durableShortfall.settlementId,sf.shortfall_id]);
   await assert.rejects(runtime.query(assertOriginal,[durableShortfall.settlementId,sf.shortfall_id]),/permission denied/i);
   await assert.rejects(owner.query(assertOriginal,[executed.settlementId,sf.shortfall_id]),/original shortfall decision mismatch/);
   await assert.rejects(owner.query(assertOriginal,[durableShortfall.settlementId,randomUUID()]),/original shortfall decision mismatch/);
   const baselineSource=await recoveryCounts();
   await tx.query('BEGIN');
   const modified=(i,value)=>goodRecovery.map((x,j)=>j===i?value:x);
   for(const amount of ['0','-1','100000000001']) await reject(submitRecovery,modified(4,amount),e=>e.code==='22023');
   await reject(submitRecovery,modified(4,'25001'),/approved original shortfall recovery source required/);
   await reject(submitRecovery,modified(5,'2099-01-01T00:00:00Z'),e=>e.code==='22023');
   await reject(submitRecovery,modified(5,(await tx.query("SELECT (posted_at-interval '1 second')::text t FROM public.settlements WHERE id=$1",[durableShortfall.settlementId])).rows[0].t),/original posted settlement and later receipt required/);
   await reject(submitRecovery,modified(6,'ci-missing-'+randomUUID()),/receiving account not approved/);
   await reject(submitRecovery,modified(8,n.evidence_id),/clean scoped evidence required/);
   await reject(submitRecovery,modified(8,sf.evidence_id),/receipt evidence already used for original collection/);
   await tx.query('SAVEPOINT dirty_escrow');
   const dirtyLines=JSON.stringify([{account_id:external,amount_cents:'-1'},{account_id:sf.escrow_id,amount_cents:'1'}]);
   await tx.query("SELECT public.ledger_post('disposable_writer_probe',$1,$2::jsonb)",['recovery-dirty:'+randomUUID(),dirtyLines]);
   await reject(submitRecovery,goodRecovery,/original escrow not isolated for first recovery/);
   await tx.query('ROLLBACK TO SAVEPOINT dirty_escrow');await tx.query('RELEASE SAVEPOINT dirty_escrow');
   await tx.query('ROLLBACK');
   assert.deepEqual(await recoveryCounts(),baselineSource);
   assert.equal((await owner.query('SELECT balance_cents::text n FROM public.ledger_balances WHERE account_id=$1',[sf.escrow_id])).rows[0].n,'0');
   // LRC-06..10: real lock contention without durable financial effects.
   const receiptLockBefore=await recoveryCounts();
   const busy=e=>e.code==='55P03';
   const assertRecoveryBusy=async(blockSql,args,command,commandArgs,baseline)=>{
    await race.query('BEGIN');await tx.query('BEGIN');
    try{await race.query(blockSql,args);await reject(command,commandArgs,busy)}
    finally{await tx.query('ROLLBACK');await race.query('ROLLBACK')}
    assert.deepEqual(await recoveryCounts(),baseline);
   };
   await assert.rejects(runtime.query('SELECT public.lock_v11_recovery_receipt_sources($1)',[durableShortfall.settlementId]),/permission denied/i);
   await assert.rejects(runtime.query('SELECT public.lock_v11_recovery_receipt_accounts($1)',[durableShortfall.settlementId]),/permission denied/i);
   const commonBlockers=[
    ['SELECT pg_advisory_xact_lock_shared(public.v11_listing_writer_key($1))',[sf.listing_id]],
    ["SELECT pg_advisory_xact_lock(hashtextextended('shehnat:v11:writer-truncate',169))",[]],
    ['SELECT id FROM public.listings WHERE id=$1 FOR UPDATE',[sf.listing_id]],
    ['LOCK TABLE public.document_versions IN ROW EXCLUSIVE MODE',[]],
    ['SELECT account_ref FROM public.sale_receiving_accounts WHERE account_ref=$1 FOR SHARE',[sf.account_ref]],
    ['SELECT id FROM public.ledger_accounts WHERE id=$1 FOR UPDATE',[sf.escrow_id]],
    ['SELECT id FROM public.ledger_accounts WHERE id=$1 FOR UPDATE',[external]]
   ];
   for(const [block,args] of commonBlockers) await assertRecoveryBusy(block,args,submitRecovery,goodRecovery,receiptLockBefore);
   await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
   await reject(submitRecovery,goodRecovery,e=>e.code==='25001');
   await tx.query('ROLLBACK');
   assert.deepEqual(await recoveryCounts(),receiptLockBefore);
   await tx.query('BEGIN');await race.query('BEGIN');await race.query(exclusiveWriter,[sf.listing_id]);
   await reject(submitRecovery,goodRecovery,e=>e.code==='55P03');
   await race.query('ROLLBACK');
   const pending=(await tx.query(submitRecovery,goodRecovery)).rows[0].result;
   assert.equal(pending.state,'pending');
   await race.query('BEGIN');await race.query("SET LOCAL lock_timeout='250ms'");
   await assert.rejects(race.query(submitRecovery,goodRecovery),e=>e.code==='55P03');
   await race.query('ROLLBACK');
   // LRC-11..15: exact normalized replay, competing pending identities,
   // independent scope acquisition and real shared-clearing contention.
   const duplicateBank=goodRecovery.map((x,i)=>i===1?randomUUID():i===7?' '+bankRef.toUpperCase()+' ':i===8?extraDoc:x);
   const duplicateEvidence=goodRecovery.map((x,i)=>i===1?randomUUID():i===7?'other-'+bankRef:x);
   await race.query('BEGIN');
   await assert.rejects(race.query(submitRecovery,duplicateBank),busy);
   await race.query('ROLLBACK');
   await race.query('BEGIN');
   await assert.rejects(race.query(submitRecovery,duplicateEvidence),busy);
   await race.query('ROLLBACK');
   // Different listing barrier is independently obtainable. Actual submission
   // must still respect the common external ledger account held by tx.
   await race.query('BEGIN');
   await race.query('SELECT public.lock_v11_recovery_receipt_sources($1)',[postedB.settlementId]);
   await race.query('SAVEPOINT independent_busy');
   await assert.rejects(race.query(submitRecovery,recoveryB),busy);
   await race.query('ROLLBACK TO SAVEPOINT independent_busy');
   await race.query('ROLLBACK');
   assert.deepEqual(await recoveryCounts(),positiveBefore);
   await tx.query('COMMIT');
   assert.deepEqual((await owner.query(submitRecovery,goodRecovery)).rows[0].result,pending);
   const normalized=goodRecovery.map((x,i)=>i===6?' '+x+' ':i===7?' '+x.toUpperCase()+' ':i===9?' '+x+' ':x);
   assert.deepEqual((await owner.query(submitRecovery,normalized)).rows[0].result,pending);
   const submissionCounts=await recoveryCounts();
   assert.equal(BigInt(submissionCounts.requests),BigInt(positiveBefore.requests)+1n);
   assert.equal(BigInt(submissionCounts.audit),BigInt(positiveBefore.audit)+1n);
   for(const field of ['receipts','claims','journals'])assert.equal(submissionCounts[field],positiveBefore[field]);
   await assert.rejects(owner.query(submitRecovery,duplicateBank),e=>e.code==='23505'&&/duplicate recovery request bank payment/.test(e.message));
   await assert.rejects(owner.query(submitRecovery,duplicateEvidence),e=>e.code==='23505'&&/duplicate recovery request evidence/.test(e.message));
   for(const [i,v] of [[3,randomUUID()],[4,'1001'],[5,'2020-01-01T00:00:00Z'],[6,sfB.account_ref],[7,'changed-'+bankRef],[8,extraDoc],[9,'Changed reason']]) await assert.rejects(owner.query(submitRecovery,modified(i,v)),e=>e.code==='40001'&&/replay conflict/.test(e.message));
   await assert.rejects(owner.query(submitRecovery,recoveryB.map((x,i)=>i===1?receiptId:x)),e=>e.code==='40001'&&/replay conflict/.test(e.message));
   await race.query('BEGIN');
   const pendingB=(await race.query(submitRecovery,recoveryB)).rows[0].result;
   assert.equal(pendingB.state,'pending');assert.equal(pendingB.settlementId,postedB.settlementId);
   assert.deepEqual((await race.query(submitRecovery,recoveryB)).rows[0].result,pendingB);
   await race.query('ROLLBACK');
   assert.deepEqual(await recoveryCounts(),submissionCounts);
   // LRC-16: deny restricted runtime, maker and unprivileged customer.
   await assert.rejects(runtime.query(confirmRecovery,confirmArgs),/permission denied/i);
   await assert.rejects(owner.query(confirmRecovery,[sf.maker,...confirmArgs.slice(1)]),e=>e.code==='42501');
   await assert.rejects(owner.query(confirmRecovery,[sf.investor_id,...confirmArgs.slice(1)]),e=>e.code==='42501');
   await tx.query('BEGIN');
   await tx.query('DELETE FROM public.user_roles WHERE user_id=$1',[sf.finance_id]);
   await reject(confirmRecovery,confirmArgs,e=>e.code==='42501');
   await tx.query('ROLLBACK');
   assert.deepEqual(await recoveryCounts(),submissionCounts);
   // LRC-18: two independently submitted requests against the same original.
   const competingId=randomUUID();
   const competing=goodRecovery.map((x,i)=>i===1?competingId:i===7?'competing-'+bankRef:i===8?extraDoc:x);
   assert.equal((await owner.query(submitRecovery,competing)).rows[0].result.state,'pending');
   const competingConfirm=[sf.finance_id,competingId,'Independent competing recovery confirmation'];
   // LRC-19: actual shipment and wallet commands contend with a pending
   // recovery on the same bank identity. Create a separate live sale.
   const collisionFixture=template.replaceAll('ci_sale_race_fixture','ci_v11_recovery_collision_fixture')
    .replace("account_ref:='ci-bank:'||listing_id_v;","account_ref:='"+sf.account_ref+"';")
    .replace(' INSERT INTO sale_receiving_accounts VALUES(account_ref,true);','')
    .replace("'race-one','Synthetic buyer',receipt_doc,'race-one'","'"+bankRef+"','Synthetic buyer',receipt_doc,'race-one'");
   // The fixture closes its temporary gates before commit.
   // Its approval runs before its wallets are filled, so the Broker contribution must not be collected yet.
   await owner.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key='finance.internal_funding_enabled'");
   await owner.query(collisionFixture);
   await owner.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=ANY($1)",[receiptGateKeys]);
   const collision=(await owner.query('SELECT * FROM public.ci_v11_recovery_collision_fixture')).rows[0];
   const saleConfirm='SELECT public.sale_receipt_decide($1,$2,1,\'confirm\',\'Disposable competing bank receipt\') result';
   const saleArgs=[collision.finance_id,collision.first_request];
   // Create a valid pending manual top-up against the very same payment.
   const manualGate='finance.manual_bank_enabled';
   const manualSaved=(await owner.query('SELECT value FROM public.system_settings WHERE key=$1',[manualGate])).rows[0].value;
   assert.equal(manualSaved,false);
   await owner.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[manualGate]);
   try{
    const party=(await owner.query('SELECT id,display_name FROM public.parties WHERE user_id=$1',[sf.investor_id])).rows[0];
    const proof=(await owner.query("SELECT public.manual_topup_upload_proof($1,$2,'collision.pdf','application/pdf',10,$3,$4,'test') result",[sf.finance_id,party.id,'9'.repeat(64),randomUUID().replaceAll('-','')+randomUUID().replaceAll('-','')])).rows[0].result.documentVersionId;
    const topup=(await owner.query('SELECT public.manual_topup_record($1,$2,500,$3,$4,$5,current_date,$6,$7,NULL) result',[sf.finance_id,party.id,sf.account_ref,bankRef,party.display_name,proof,randomUUID()])).rows[0].result;
    const topupConfirm="SELECT public.manual_topup_decide($1::uuid,$2::uuid,1::integer,'approve'::text,NULL::text,NULL::text,true) result";
    const topupArgs=[sfB.finance_id,topup.id];
    const crossBefore=await recoveryCounts();
    // Roll back each possible winner, checking that another actual command
    // cannot confirm while the bank/ledger transaction is uncommitted.
    for(const [winner,wargs,loser,largs] of [[saleConfirm,saleArgs,confirmRecovery,confirmArgs],[topupConfirm,topupArgs,confirmRecovery,confirmArgs],[confirmRecovery,confirmArgs,saleConfirm,saleArgs],[confirmRecovery,confirmArgs,topupConfirm,topupArgs]]){
     await tx.query('BEGIN');await race.query('BEGIN');
     try{
      await tx.query(winner,wargs);
      await race.query("SET LOCAL lock_timeout='250ms'");
      await assert.rejects(race.query(loser,largs),e=>e.code==='55P03'||e.code==='23505');
      assert.deepEqual(await recoveryCounts(),crossBefore);
     }finally{await race.query('ROLLBACK');await tx.query('ROLLBACK')}
     assert.deepEqual(await recoveryCounts(),crossBefore);
    }
   }finally{await owner.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=$1",[manualGate])}
   // LRC-21..25: disposable transaction-local fault injection at actual
   // posting stages. DDL and all financial changes are rolled back together.
   const atomicBefore=await recoveryCounts();
   const balances=async(client)=>(await client.query('SELECT account_id,balance_cents::text n FROM public.ledger_balances WHERE account_id=ANY($1::uuid[]) ORDER BY account_id',[[sf.escrow_id,external]])).rows;
   const atomicBalances=await balances(owner);
   for(const table of ['ledger_transactions','settlement_v11_recovery_receipts','external_incoming_payment_claims','audit_logs']){
    await tx.query('BEGIN');
    try{
     await tx.query("CREATE FUNCTION public.ci_v11_recovery_injected_failure() RETURNS trigger LANGUAGE plpgsql AS $ci_fault$ BEGIN RAISE EXCEPTION 'disposable recovery stage failure' USING ERRCODE='P0001'; END $ci_fault$");
     await tx.query('CREATE TRIGGER zz_ci_v11_recovery_failure AFTER INSERT ON public.'+table+' FOR EACH ROW EXECUTE FUNCTION public.ci_v11_recovery_injected_failure()');
     await reject(confirmRecovery,confirmArgs,e=>e.code==='P0001'&&/disposable recovery stage failure/.test(e.message));
     assert.deepEqual(await balances(tx),atomicBalances);
    }finally{await tx.query('ROLLBACK')}
    assert.deepEqual(await recoveryCounts(),atomicBefore);
    assert.deepEqual(await balances(owner),atomicBalances);
   }
   // Actual command rollback and retry, with independently visible balances
   // and counts, not only a simulated bank claim.
   await tx.query('BEGIN');
   try{
    const provisional=(await tx.query(confirmRecovery,confirmArgs)).rows[0].result;
    assert.ok(provisional.journalId);
    assert.deepEqual(await recoveryCounts(),atomicBefore);
    assert.deepEqual(await balances(owner),atomicBalances);
    const inside=await balances(tx);
    for(const row of atomicBalances)assert.equal(BigInt(inside.find(x=>x.account_id===row.account_id).n)-BigInt(row.n),row.account_id===sf.escrow_id?1000n:-1000n);
    assert.deepEqual((await tx.query(confirmRecovery,confirmArgs)).rows[0].result,provisional);
    await tx.query('SET CONSTRAINTS ALL IMMEDIATE');
   }finally{await tx.query('ROLLBACK')}
   assert.deepEqual(await recoveryCounts(),atomicBefore);
   assert.deepEqual(await balances(owner),atomicBalances);
   // Gate/account/role changes in a transaction must not permit a posting.
   for(const key of receiptGateKeys){
    await tx.query('BEGIN');
    try{
     await tx.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=$1",[key]);
     await reject(confirmRecovery,confirmArgs,e=>e.code==='55000');
    }finally{await tx.query('ROLLBACK')}
   }
   await tx.query('BEGIN');
   try{
    await tx.query('UPDATE public.sale_receiving_accounts SET is_active=false WHERE account_ref=$1',[sf.account_ref]);
    await reject(confirmRecovery,confirmArgs,e=>e.code==='23514'&&/receiving account not approved/.test(e.message));
   }finally{await tx.query('ROLLBACK')}
   for(const table of ['system_settings','user_roles','document_versions','documents']){
    await assertRecoveryBusy('LOCK TABLE public.'+table+' IN ROW EXCLUSIVE MODE',[],confirmRecovery,confirmArgs,atomicBefore);
   }
   // Restricted role cannot read or mutate the recovery bookkeeping.
   for(const table of ['settlement_v11_recovery_receipt_requests','settlement_v11_recovery_receipts']){
    await assert.rejects(runtime.query('SELECT * FROM public.'+table+' LIMIT 1'),/permission denied/i);
    await assert.rejects(runtime.query('DELETE FROM public.'+table+' WHERE id=$1',[receiptId]),/permission denied/i);
   }
   await assert.rejects(runtime.query('SELECT public.v11_recovery_receipt_source($1)',[receiptId]),/permission denied/i);
   assert.deepEqual(await recoveryCounts(),atomicBefore);
   assert.deepEqual(await balances(owner),atomicBalances);
   // LRC-26..28: exercise the actual first-recovery command under both
   // configured settlement modes. Recovery itself always takes the scoped
   // source barrier; the global settlement fallback must remain available.
   const integrationBefore=await recoveryCounts();
   const integrationBalances=await balances(owner);
   const modeResults=[];
   try{
    for(const mode of [false,true]){
     await owner.query("UPDATE public.system_settings SET value=to_jsonb($2::boolean) WHERE key=$1",[scopedGate,mode]);
     // Both modes must reject a competing writer and restore all counts.
     await assertRecoveryBusy(exclusiveWriter,[sf.listing_id],confirmRecovery,confirmArgs,integrationBefore);
     await tx.query('BEGIN');await race.query('BEGIN');
     try{
      await tx.query("SET LOCAL statement_timeout='10s'");
      const provisional=(await tx.query(confirmRecovery,confirmArgs)).rows[0].result;
      assert.equal(provisional.amountCents,'1000');
      assert.equal(provisional.distributionAuthorized,false);
      assert.deepEqual(await recoveryCounts(),integrationBefore);
      assert.deepEqual(await balances(owner),integrationBalances);
      const lines=(await tx.query('SELECT account_id,amount_cents::text amount FROM public.ledger_entries WHERE transaction_id=$1 ORDER BY account_id',[provisional.journalId])).rows;
      const claim=(await tx.query('SELECT source_kind,source_id FROM public.external_incoming_payment_claims WHERE account_namespace=$1 AND normalized_reference=$2',[sf.account_ref,bankRef])).rows;
      assert.deepEqual(claim,[{source_kind:'settlement_late_recovery_receipt',source_id:receiptId}]);
      modeResults.push({lines,claim,amount:provisional.amountCents,distribution:provisional.distributionAuthorized});
      // Bounded competing workload: repeated independent-session attempts
      // on the same request and a second genuine original sharing clearing.
      await race.query("SET LOCAL statement_timeout='10s'");
      for(let i=0;i<3;i++){
       await race.query('SAVEPOINT lrc_workload');
       await assert.rejects(race.query(confirmRecovery,confirmArgs),busy);
       await race.query('ROLLBACK TO SAVEPOINT lrc_workload');await race.query('RELEASE SAVEPOINT lrc_workload');
       await race.query('SAVEPOINT lrc_workload');
       await assert.rejects(race.query(submitRecovery,recoveryB),busy);
       await race.query('ROLLBACK TO SAVEPOINT lrc_workload');await race.query('RELEASE SAVEPOINT lrc_workload');
      }
      await tx.query('SET CONSTRAINTS ALL IMMEDIATE');
     }finally{await race.query('ROLLBACK');await tx.query('ROLLBACK')}
     assert.deepEqual(await recoveryCounts(),integrationBefore);
     assert.deepEqual(await balances(owner),integrationBalances);
    }
    assert.deepEqual(modeResults[0],modeResults[1]);
   }finally{await owner.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=$1",[scopedGate])}
   const beforeConfirmation=await recoveryCounts();
   for(const [block,args] of [...commonBlockers,
    ["SELECT pg_advisory_xact_lock(hashtextextended('settlement-recovery-receipt:'||$1::text,0))",[receiptId]]
   ]) await assertRecoveryBusy(block,args,confirmRecovery,confirmArgs,beforeConfirmation);
   await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
   await reject(confirmRecovery,confirmArgs,e=>e.code==='25001');
   await tx.query('ROLLBACK');
   assert.deepEqual(await recoveryCounts(),beforeConfirmation);
   await tx.query('BEGIN');await race.query('BEGIN');await race.query(exclusiveWriter,[sf.listing_id]);
   await reject(confirmRecovery,confirmArgs,e=>e.code==='55P03');
   await race.query('ROLLBACK');
   const confirmed=(await tx.query(confirmRecovery,confirmArgs)).rows[0].result;
   assert.equal(confirmed.amountCents,'1000');assert.equal(confirmed.distributionAuthorized,false);
   assert.ok(confirmed.journalId);
   await race.query('BEGIN');await race.query("SET LOCAL lock_timeout='250ms'");
   await assert.rejects(race.query(confirmRecovery,confirmArgs),e=>e.code==='55P03');
   await race.query('ROLLBACK');
   await race.query('BEGIN');
   await assert.rejects(race.query(confirmRecovery,competingConfirm),e=>e.code==='55P03');
   await race.query('ROLLBACK');
   assert.equal((await tx.query('SELECT balance_cents::text n FROM public.ledger_balances WHERE account_id=$1',[sf.escrow_id])).rows[0].n,'1000');
   assert.equal((await owner.query('SELECT balance_cents::text n FROM public.ledger_balances WHERE account_id=$1',[sf.escrow_id])).rows[0].n,'0');
   await tx.query('SET CONSTRAINTS ALL IMMEDIATE');await tx.query('COMMIT');
   assert.deepEqual((await owner.query(confirmRecovery,confirmArgs)).rows[0].result,confirmed);
   const source=(await owner.query('SELECT public.v11_recovery_receipt_source($1) result',[receiptId])).rows[0].result;
   assert.equal(source.amountCents,'1000');assert.equal(source.journalId,confirmed.journalId);assert.equal(source.listingId,sf.listing_id);
   assert.equal(source.bankReference,bankRef);
   const after=await recoveryCounts();
   assert.equal(after.requests,beforeConfirmation.requests);
   for(const field of ['receipts','claims','journals'])assert.equal(BigInt(after[field]),BigInt(beforeConfirmation[field])+1n);
   assert.equal(BigInt(after.audit),BigInt(beforeConfirmation.audit)+1n);
   // LRC-17/18/20: persisted journal and unique bank claim, loser cannot post.
   const entries=(await owner.query('SELECT account_id,amount_cents::text amount FROM public.ledger_entries WHERE transaction_id=$1',[confirmed.journalId])).rows;
   assert.equal(entries.length,2);
   assert.equal(entries.reduce((sum,e)=>sum+BigInt(e.amount),0n),0n);
   assert.equal(entries.find(e=>e.account_id===sf.escrow_id)?.amount,'1000');
   assert.equal(entries.find(e=>e.account_id===external)?.amount,'-1000');
   const claims=(await owner.query('SELECT source_kind,source_id,journal_id FROM public.external_incoming_payment_claims WHERE account_namespace=$1 AND normalized_reference=$2',[sf.account_ref,bankRef])).rows;
   assert.deepEqual(claims,[{source_kind:'settlement_late_recovery_receipt',source_id:receiptId,journal_id:confirmed.journalId}]);
   await assert.rejects(owner.query(confirmRecovery,competingConfirm),e=>e.code==='23514'&&/subsequent recovery requires reconciliation/.test(e.message));
   // Durable receipt/request rows must remain immutable even to the test owner.
   await tx.query('BEGIN');
   try{
    for(const table of ['settlement_v11_recovery_receipt_requests','settlement_v11_recovery_receipts']){
     await reject('UPDATE public.'+table+' SET reason=reason WHERE id=$1',[receiptId],/immutable|mutation/i);
     await reject('DELETE FROM public.'+table+' WHERE id=$1',[receiptId],/immutable|mutation/i);
    }
   }finally{await tx.query('ROLLBACK')}
   assert.deepEqual(await recoveryCounts(),after);
   assert.equal((await owner.query("SELECT count(*)::text n FROM public.ledger_transactions t WHERE t.kind='settlement_late_recovery_receipt' AND NOT EXISTS(SELECT 1 FROM public.settlement_v11_recovery_receipts r WHERE r.journal_id=t.id)")).rows[0].n,'0');
   const newDoc=await uploadRecovery(sf,'f');
   const subsequent=goodRecovery.map((x,i)=>i===1?randomUUID():i===7?'subsequent-'+bankRef:i===8?newDoc:x);
   const afterEvidence=await recoveryCounts();
   await assert.rejects(owner.query(submitRecovery,subsequent),e=>e.code==='23514'&&/subsequent recovery requires reconciliation/.test(e.message));
   assert.deepEqual(await recoveryCounts(),afterEvidence);
   assert.equal((await owner.query("SELECT status FROM public.listings WHERE id=$1",[sf.listing_id])).rows[0].status,'live');
   await assert.rejects(owner.query(confirmRecovery,[sf.finance_id,receiptId,'Conflicting confirmation']),/recovery confirmation conflict/);
   await assert.rejects(owner.query(submitRecovery,[...goodRecovery.slice(0,4),'1001',...goodRecovery.slice(5)]),/recovery receipt replay conflict/);
   assert.deepEqual(await recoveryCounts(),afterEvidence);
   // Positive domain commands against the actual durable first recovery.
   // Capture and approval are committed in disposable CI so independent
   // sessions can race the same immutable source and approved digest.
   const captureLate='SELECT public.capture_v11_late_recovery($1,$2,$3,$4,$5,$6) result';
   const approveLate='SELECT public.approve_v11_late_recovery($1,$2,$3,$4,$5) result';
   const executeLate='SELECT public.execute_v11_late_recovery($1,$2,$3) result';
   const captureArgs=[sf.maker,durableShortfall.settlementId,receiptId,null,null,null];
   const lateGates=['finance.v11_late_recovery_approval_enabled','finance.v11_late_recovery_execution_enabled'];
   const readLateGates=async()=>(await owner.query('SELECT key,value FROM public.system_settings WHERE key=ANY($1) ORDER BY key',[lateGates])).rows;
   const originalLateGates=await readLateGates();
   assert.equal(originalLateGates.length,2);assert.ok(originalLateGates.every(x=>x.value===false));
   const lateCounts=async()=>(await owner.query("SELECT (SELECT count(*) FROM public.settlement_v11_late_recovery_candidates)::text candidates,(SELECT count(*) FROM public.settlement_v11_late_recovery_approvals)::text approvals,(SELECT count(*) FROM public.settlement_v11_late_recovery_executions)::text executions,(SELECT count(*) FROM public.ledger_transactions)::text journals,(SELECT count(*) FROM public.audit_logs)::text audit")).rows[0];
   const lateBefore=await lateCounts();
   await assert.rejects(runtime.query(captureLate,captureArgs),/permission denied/i);
   await race.query('BEGIN');
   try{
    await race.query(exclusiveWriter,[sf.listing_id]);
    await assert.rejects(owner.query(captureLate,captureArgs),busy);
   }finally{await race.query('ROLLBACK')}
   assert.deepEqual(await lateCounts(),lateBefore);
   const candidate=(await owner.query(captureLate,captureArgs)).rows[0].result;
   assert.equal(candidate.receiptId,receiptId);
   assert.equal(candidate.candidate.originalSettlementId,durableShortfall.settlementId);
   assert.equal(candidate.candidate.receipt.journalId,confirmed.journalId);
   assert.equal(candidate.candidate.calculation.amount,'1000');
   for(const key of ['fee','managerShare'])assert.equal(candidate.candidate.calculation[key],'0');
   assert.equal(candidate.candidate.calculation.offsetApplied,false);
   assert.equal(candidate.candidate.postingAuthorized,false);
   assert.deepEqual((await owner.query(captureLate,captureArgs)).rows[0].result,candidate);
   const captured=await lateCounts();
   assert.equal(BigInt(captured.candidates),BigInt(lateBefore.candidates)+1n);
   assert.equal(BigInt(captured.audit),BigInt(lateBefore.audit)+1n);
   assert.equal(captured.journals,lateBefore.journals);
   const approveArgs=[sf.finance_id,receiptId,candidate.candidateHash,false,'Disposable independent recovery approval'];
   const executeArgs=[sf.finance_id,receiptId,candidate.candidateHash];
   await assert.rejects(owner.query(approveLate,approveArgs),/late recovery approval disabled/);
   await assert.rejects(owner.query(executeLate,executeArgs),/late recovery execution disabled/);
   await assert.rejects(runtime.query(approveLate,approveArgs),/permission denied/i);
   await assert.rejects(runtime.query(executeLate,executeArgs),/permission denied/i);
   try{
    await owner.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=ANY($1)",[lateGates]);
    await assert.rejects(owner.query(approveLate,[sf.maker,...approveArgs.slice(1)]),e=>e.code==='42501');
    await assert.rejects(owner.query(approveLate,[...approveArgs.slice(0,2),'0'.repeat(64),false,approveArgs[4]]),e=>e.code==='40001');
    await tx.query('BEGIN');await race.query('BEGIN');
    try{
     await tx.query("SET LOCAL statement_timeout='10s'");
     const provisional=(await tx.query(approveLate,approveArgs)).rows[0].result;
     assert.equal(provisional.financialApproval,true);
     assert.equal(provisional.executionRecorded,false);
     assert.deepEqual(await lateCounts(),captured);
     await race.query("SET LOCAL lock_timeout='250ms'");
     await assert.rejects(race.query(approveLate,approveArgs),busy);
    }finally{await race.query('ROLLBACK');await tx.query('ROLLBACK')}
    assert.deepEqual(await lateCounts(),captured);
    await race.query('BEGIN');
    try{
     await race.query('LOCK TABLE public.user_roles IN ROW EXCLUSIVE MODE');
     await assert.rejects(owner.query(approveLate,approveArgs),busy);
    }finally{await race.query('ROLLBACK')}
    assert.deepEqual(await lateCounts(),captured);
    const approval=(await owner.query(approveLate,approveArgs)).rows[0].result;
    assert.deepEqual((await owner.query(approveLate,approveArgs)).rows[0].result,approval);
    await assert.rejects(owner.query(approveLate,[...approveArgs.slice(0,4),'Conflicting reason']),e=>e.code==='40001');
    await assert.rejects(owner.query(executeLate,[sf.maker,...executeArgs.slice(1)]),e=>e.code==='42501');
    const approved=await lateCounts();
    assert.equal(BigInt(approved.approvals),BigInt(captured.approvals)+1n);
    assert.equal(approved.journals,captured.journals);
    const plan=(await owner.query('SELECT public.prepare_v11_late_recovery_execution($1,$2) result',executeArgs.slice(1))).rows[0].result;
    assert.equal(plan.linesHash,approval.linesHash);
    assert.equal(plan.lines.reduce((sum,l)=>sum+BigInt(l.amount_cents),0n),0n);
    assert.equal(plan.lines.find(l=>l.account_id===sf.escrow_id).amount_cents,'-1000');
    const destination=plan.lines.find(l=>BigInt(l.amount_cents)>0n).account_id;
    const readDistributionBalances=async(client)=>(await client.query('SELECT account_id,balance_cents::text n FROM public.ledger_balances WHERE account_id=ANY($1::uuid[]) ORDER BY account_id',[plan.lines.map(l=>l.account_id)])).rows;
    const distributionBefore=await readDistributionBalances(owner);
    await race.query('BEGIN');await tx.query('BEGIN');
    try{
     await race.query('SELECT id FROM public.ledger_accounts WHERE id=$1 FOR UPDATE',[destination]);
     await tx.query("SET LOCAL lock_timeout='250ms'");
     await assert.rejects(tx.query(executeLate,executeArgs),busy);
    }finally{await tx.query('ROLLBACK');await race.query('ROLLBACK')}
    assert.deepEqual(await lateCounts(),approved);
    assert.deepEqual(await readDistributionBalances(owner),distributionBefore);
    await tx.query('BEGIN');await race.query('BEGIN');
    try{
     const execution=(await tx.query(executeLate,executeArgs)).rows[0].result;
     assert.equal(execution.executionRecorded,true);assert.equal(execution.offsetApplied,false);
     assert.deepEqual((await tx.query(executeLate,executeArgs)).rows[0].result,execution);
     const postedLines=(await tx.query('SELECT account_id,amount_cents::text amount_cents FROM public.ledger_entries WHERE transaction_id=$1 ORDER BY account_id',[execution.journalId])).rows;
     assert.deepEqual(postedLines,plan.lines);
     for(const row of await readDistributionBalances(tx)){
      assert.equal(BigInt(row.n)-BigInt(distributionBefore.find(b=>b.account_id===row.account_id).n),BigInt(plan.lines.find(l=>l.account_id===row.account_id).amount_cents));
     }
     assert.deepEqual(await lateCounts(),approved);
     assert.deepEqual(await readDistributionBalances(owner),distributionBefore);
     await race.query("SET LOCAL lock_timeout='250ms'");
     await assert.rejects(race.query(executeLate,executeArgs),busy);
     await tx.query('SET CONSTRAINTS ALL IMMEDIATE');
    }finally{await race.query('ROLLBACK');await tx.query('ROLLBACK')}
    assert.deepEqual(await lateCounts(),approved);
    assert.deepEqual(await readDistributionBalances(owner),distributionBefore);
    await race.query('BEGIN');
    try{
     await race.query("SELECT pg_advisory_xact_lock(hashtextextended('settlement-late-recovery:'||$1::text,0))",[receiptId]);
     await assert.rejects(owner.query(executeLate,executeArgs),busy);
    }finally{await race.query('ROLLBACK')}
    assert.deepEqual(await lateCounts(),approved);
    const finalExecution=(await owner.query(executeLate,executeArgs)).rows[0].result;
    assert.deepEqual((await owner.query(executeLate,executeArgs)).rows[0].result,finalExecution);
    const finalCounts=await lateCounts();
    for(const key of ['executions','journals','audit'])assert.equal(BigInt(finalCounts[key]),BigInt(approved[key])+1n);
    assert.equal((await owner.query('SELECT balance_cents::text n FROM public.ledger_balances WHERE account_id=$1',[sf.escrow_id])).rows[0].n,'0');
    assert.equal((await owner.query('SELECT status FROM public.listings WHERE id=$1',[sf.listing_id])).rows[0].status,'live');
    await assert.rejects(owner.query(executeLate,[...executeArgs.slice(0,2),'0'.repeat(64)]),e=>e.code==='40001');
    for(const table of ['settlement_v11_late_recovery_candidates','settlement_v11_late_recovery_approvals','settlement_v11_late_recovery_executions']){
     await assert.rejects(runtime.query('SELECT * FROM public.'+table),/permission denied/i);
     await assert.rejects(owner.query('DELETE FROM public.'+table+' WHERE receipt_id=$1',[receiptId]),/immutable|mutation/i);
    }
    assert.deepEqual(await lateCounts(),finalCounts);
   }finally{await owner.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=ANY($1)",[lateGates])}
   assert.deepEqual(await readLateGates(),originalLateGates);
  }finally{
   await tx.query('ROLLBACK').catch(()=>{});await race.query('ROLLBACK').catch(()=>{});race.release();
   await owner.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=ANY($1)",[receiptGateKeys]);
  }
  assert.deepEqual(await readReceiptGates(),savedReceiptGates);

  // Definer trigger privileges must never expose the protected receipt table
  // or trigger function to the restricted runtime.
  const acl=(await runtime.query("SELECT has_table_privilege(current_user,'public.settlement_v11_execution_receipts','SELECT') readable,has_function_privilege(current_user,'public.check_v11_settlement_journal()','EXECUTE') executable")).rows[0];
  assert.deepEqual(acl,{readable:false,executable:false});


 }finally{
  await tx.query('ROLLBACK').catch(()=>{});tx.release();
  await owner.query('DROP TABLE IF EXISTS public.ci_v11_approval_fixture, public.ci_v11_historical_approval_fixture, public.ci_v11_zero_approval_fixture, public.ci_v11_parallel_money_fixture, public.ci_v11_parallel_zero_fixture, public.ci_v11_shared_money_fixture, public.ci_v11_shortfall_fixture, public.ci_v11_shortfall_fixture_b, public.ci_v11_scale_zero_a, public.ci_v11_scale_zero_b, public.ci_v11_scale_zero_c, public.ci_v11_recovery_collision_fixture');
  await runtime.end();await owner.end();
 }
});
