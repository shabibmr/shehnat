import {test} from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {readFile} from 'node:fs/promises';
import {randomUUID} from 'node:crypto';
import {readSettlementReconciliationDiagnostics} from '../dist/settlement-reconciliation-diagnostics.js';
import {recoverCorrectionRecognition,recoverLateRecoveryExecution} from '../dist/financial-command-recovery.js';
import {capturePreparationEvidence,captureV11AllocationCandidate,reviewV11AllocationCandidate,reviewPreparationEvidence} from '../dist/settlement-preparation-evidence.js';

const db=process.env.DATABASE_URL,restricted=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const gate='finance.v11_general_settlement_approval_enabled';
const executionGate='finance.v11_general_settlement_execution_enabled';
const scopedGate='finance.v11_scoped_settlement_locking_enabled';
const gates=[gate,executionGate,scopedGate,'finance.internal_funding_enabled'];
const unresolved={state:'unresolved',commandId:null,outcome:null,executionAuthorized:false};

test('A05 restricted receipt discovery: real ordinary positive, loss, zero and specialized shortfall; rollback, replay and immutable exact cents',{skip:!db||!restricted},async()=>{
 for(const url of [db,restricted]){
  const address=new URL(url);assert.ok(['localhost','127.0.0.1','[::1]'].includes(address.hostname));assert.ok(['/shehnat_ci','/adm006_validation'].includes(address.pathname));
 }
 const owner=new Pool({connectionString:db}),runtime=new Pool({connectionString:restricted}),tx=await owner.connect();
 const query='SELECT public.staff_financial_command_outcome($1,$2,$3,$4,$5,$6::jsonb) result';
 const lookup=async(args)=>(await runtime.query(query,args)).rows[0].result;
 const counts=async()=>(await owner.query("SELECT (SELECT count(*) FROM public.ledger_transactions)::text journals,(SELECT count(*) FROM public.settlement_v11_execution_receipts)::text receipts,(SELECT count(*) FROM public.settlements)::text settlements,(SELECT count(*) FROM public.audit_logs)::text audit,(SELECT count(*) FROM public.outbox_events)::text outbox")).rows[0];
 const switchGates=async(enabled)=>tx.query("UPDATE public.system_settings SET value=to_jsonb($1::boolean) WHERE key=ANY($2::text[])",[enabled,gates]);
 const decide='SELECT public.decide_v11_general_settlement($1,$2,$3,$4,$5) result';
 const execute='SELECT public.execute_v11_general_settlement($1,$2,$3,$4) result';
 try{
  const template=await readFile(new URL('../../../database/tests/sale_receipt_race_fixture.sql',import.meta.url),'utf8');
  const anchor=' SELECT balance_cents INTO before_balance FROM ledger_balances WHERE account_id=escrow_id;';
  assert.equal(template.split(anchor).length,2);
  // Reuse the accepted domain-command setup, without editing A04's fixture.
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

  for(const mode of ['positive','loss','zero']){
   const table='ci_a05_receipt_'+mode;
   const costs=mode==='positive'?'':mode==='zero'?zeroCosts:zeroCosts.replace('114001 ELSE 115000','104001 ELSE 105000').replace('IF (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id)<>0','IF (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id)<>20000');
   const fixture=template.replaceAll('ci_sale_race_fixture',table)
    .replaceAll('invoice-race','a05-'+mode+'-invoice')
    .replace("'Synthetic only','{}','test','approved'","'Synthetic v1.1 only','{\"policy\":\"SHEHNAT-FBR-001-v1.1\"}','SHEHNAT-FBR-001-v1.1','approved'")
    .replace(anchor,extra.replaceAll('ordinary-second-invoice','a05-'+mode+'-second-invoice')+costs+anchor);
   assert.notEqual(fixture,template);await owner.query(fixture);
   const f=(await owner.query('SELECT f.*,r.activated_by maker FROM public.'+table+' f JOIN public.shipment_execution_runs r ON r.shipment_id=f.shipment_id')).rows[0];
   assert.ok(f);
   const p=await capturePreparationEvidence(owner,f.maker,f.listing_id,0);
   assert.deepEqual(p.blockers,[]);
   await reviewPreparationEvidence(owner,f.finance_id,p.diagnosticId,p.evidenceHash,'examined','Disposable independent source review');
   const c=await captureV11AllocationCandidate(owner,f.maker,p.diagnosticId,p.evidenceHash,p.liabilityHash);
   await reviewV11AllocationCandidate(owner,f.finance_id,p.diagnosticId,c.candidateHash,'calculation_checked','Disposable independent arithmetic review');
   const calc=c.candidate.calculation;
   assert.equal(calc.zeroDistribution,mode==='zero');
   assert.ok(mode==='positive'?BigInt(calc.gross)>0n:BigInt(calc.gross)<0n);
   await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
   await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[gate]);
   const decision=(await tx.query(decide,[f.finance_id,p.diagnosticId,c.candidateHash,'approve_settlement','A05 disposable exact independent approval'])).rows[0].result;
   assert.equal(decision.financialApproval,true);assert.equal(decision.postingAuthorized,false);
   await switchGates(false);await tx.query('COMMIT');
   const payload={candidateHash:c.candidateHash,planHash:decision.planHash};
   const args=[f.finance_id,'settlement',p.diagnosticId,'execute',p.diagnosticId,JSON.stringify(payload)];
   const execArgs=[f.finance_id,p.diagnosticId,c.candidateHash,decision.planHash];
   assert.deepEqual(await lookup(args),unresolved);
   const before=await counts();
   await tx.query('BEGIN');await switchGates(true);
   const rolled=(await tx.query(execute,execArgs)).rows[0].result;
   assert.equal(rolled.status,'posted');await tx.query('ROLLBACK');
   assert.deepEqual(await lookup(args),unresolved);assert.deepEqual(await counts(),before);
   await tx.query('BEGIN');await switchGates(true);
   const posted=(await tx.query(execute,execArgs)).rows[0].result;
   assert.deepEqual((await tx.query(execute,execArgs)).rows[0].result,posted);
   await switchGates(false);await tx.query('SET CONSTRAINTS ALL IMMEDIATE');await tx.query('COMMIT');
   const after=await counts();
   assert.equal(BigInt(after.receipts),BigInt(before.receipts)+1n);
   assert.equal(BigInt(after.journals),BigInt(before.journals)+(mode==='zero'?0n:1n));
   const found=await lookup(args);
   assert.deepEqual(found,{state:'recorded',commandId:p.diagnosticId,outcome:posted,executionAuthorized:false});
   assert.deepEqual(await lookup(args),found);
   assert.deepEqual(await lookup([f.maker,...args.slice(1)]),unresolved);
   await assert.rejects(lookup([f.investor_id,...args.slice(1)]),e=>e.code==='42501');
   await assert.rejects(lookup([...args.slice(0,5),JSON.stringify({...payload,planHash:'0'.repeat(64)})]),e=>e.code==='40001');
   await assert.rejects(lookup([...args.slice(0,4),randomUUID(),args[5]]),e=>e.code==='40001');
   await assert.rejects(lookup([...args.slice(0,3),'shortfall_execute',...args.slice(4)]),e=>e.code==='40001');
   await assert.rejects(lookup([...args.slice(0,5),JSON.stringify({...payload,extra:true})]),e=>e.code==='22023');
   const missing=randomUUID();assert.deepEqual(await lookup([f.finance_id,'settlement',missing,'execute',missing,args[5]]),unresolved);
   const receipt=(await owner.query('SELECT * FROM public.settlement_v11_execution_receipts WHERE diagnostic_id=$1',[p.diagnosticId])).rows[0];
   assert.equal(receipt.executed_by,f.finance_id);assert.equal(receipt.settlement_version_id,posted.settlementVersionId);assert.equal(receipt.journal_id,posted.journalId);
   const allocations=(await owner.query('SELECT contribution_id id,capital_cents::text capital,profit_loss_cents::text result,payout_cents::text payout FROM public.settlement_allocations WHERE settlement_version_id=$1 ORDER BY contribution_id',[posted.settlementVersionId])).rows;
   assert.deepEqual(allocations,calc.allocations.map(({id,capital,result,payout})=>({id,capital,result,payout})));
   assert.equal(allocations.reduce((n,a)=>n+BigInt(a.result),0n),BigInt(calc.pool));
   assert.equal(allocations.reduce((n,a)=>n+BigInt(a.payout),0n),BigInt(calc.capital)+BigInt(calc.pool));
   for(const a of allocations)assert.equal(BigInt(a.capital)+BigInt(a.result),BigInt(a.payout));
   const plan=(await owner.query('SELECT plan FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=$1',[p.diagnosticId])).rows[0].plan;
   const distributions=(await owner.query("SELECT coalesce(jsonb_agg(jsonb_build_object('kind',d.distribution_kind,'contributionId',a.contribution_id,'partyId',d.beneficiary_party_id,'accountId',d.destination_account_id,'amountCents',d.amount_cents::text) ORDER BY d.distribution_kind,a.contribution_id,d.destination_account_id),'[]'::jsonb) result FROM public.settlement_distributions d LEFT JOIN public.settlement_allocations a ON a.id=d.allocation_id WHERE d.settlement_version_id=$1",[posted.settlementVersionId])).rows[0].result;
   assert.deepEqual(distributions,plan.distributions);
   if(mode==='zero'){assert.equal(posted.journalId,null);assert.ok(allocations.every(a=>a.payout==='0'));assert.deepEqual(distributions,[]);}
   else{
    const lines=(await owner.query("SELECT jsonb_agg(jsonb_build_object('account_id',account_id,'amount_cents',amount_cents::text) ORDER BY account_id) result FROM public.ledger_entries WHERE transaction_id=$1",[posted.journalId])).rows[0].result;
    assert.deepEqual(lines,plan.journalLines);assert.equal(lines.reduce((n,l)=>n+BigInt(l.amount_cents),0n),0n);
   }
   assert.equal((await owner.query("SELECT count(*)::int n FROM public.audit_logs WHERE entity_id=$1 AND action='settlement.v11.execute'",[posted.settlementId])).rows[0].n,1);
   assert.equal((await owner.query("SELECT count(*)::int n FROM public.outbox_events WHERE aggregate_id=$1 AND event_type='settlement.posted' AND dedupe_key=$2",[posted.settlementId,'settlement-v11:'+p.diagnosticId])).rows[0].n,1);
   assert.equal((await owner.query('SELECT balance_cents::text n FROM public.ledger_balances WHERE account_id=$1',[f.escrow_id])).rows[0].n,'0');
   await assert.rejects(owner.query('DELETE FROM public.settlement_v11_execution_receipts WHERE diagnostic_id=$1',[p.diagnosticId]));
   await assert.rejects(runtime.query('SELECT * FROM public.settlement_v11_execution_receipts'),/permission denied/i);
   // A valid posted zero outcome must not be reported as a missing journal.
   // Use the same bounded keyset contract as the unified operator reconciler.
   const reconciled=await readSettlementReconciliationDiagnostics(owner,200,{settlement_id:posted.settlementId,settlement_version_id:null,reason:''});
   assert.deepEqual(reconciled.exceptions.filter(x=>x.settlement_id===posted.settlementId).map(x=>x.reason),['posting_requires_separate_acceptance']);
   assert.equal(reconciled.postingCertified,false);
   assert.deepEqual(await counts(),after);
   assert.equal((await owner.query("SELECT count(*)::int n FROM public.system_settings WHERE key=ANY($1::text[]) AND value='true'::jsonb",[gates])).rows[0].n,0);
   if(mode==='positive'){
    // Actual original posted distribution, genuine independently examined
    // correction and recognition; keep the entire recognition test disposable.
    const beneficiary=distributions.find(d=>d.partyId&&BigInt(d.amountCents)>1n).partyId;
    const source=(await owner.query('SELECT public.settlement_correction_v11_source($1,$2) result',[posted.settlementId,beneficiary])).rows[0].result;
    const evidence=(await owner.query("SELECT dv.id,dv.sha256::text sha FROM public.shipment_sale_evidence e JOIN public.shipments sh ON sh.id=e.shipment_id JOIN public.document_versions dv ON dv.id=e.document_version_id JOIN public.documents d ON d.id=dv.document_id WHERE sh.listing_version_id=$1 AND dv.scan_status='clean' AND d.status='active' ORDER BY dv.id LIMIT 1",[source.listingVersionId])).rows[0];
    assert.ok(evidence);
    const recognitionGate='finance.v11_correction_recoverable_recognition_enabled',adjustmentId=randomUUID();
    const originalRecords=async(client)=>(await client.query("SELECT (SELECT count(*) FROM public.settlement_v11_correction_candidates)::text candidates,(SELECT count(*) FROM public.settlement_v11_correction_reviews)::text reviews,(SELECT count(*) FROM public.settlement_v11_recoverables)::text recognized,(SELECT count(*) FROM public.ledger_transactions)::text journals,(SELECT count(*) FROM public.outbox_events)::text outbox")).rows[0];
    const originalBefore=await originalRecords(owner);
    await tx.query('BEGIN');
    const candidate=(await tx.query('SELECT public.capture_settlement_v11_correction($1,$2,$3,$4,$5,$6,$7) result',[f.maker,adjustmentId,posted.settlementId,beneficiary,String(BigInt(source.originalCents)-1n),evidence.sha,'Disposable exact correction'])).rows[0].result;
    const intent={actorId:f.finance_id,adjustmentId,candidateHash:candidate.candidateHash,evidenceVersionId:evidence.id,approvalReason:'Disposable exact recognition'};
    await tx.query("SELECT public.review_settlement_v11_correction($1,$2,$3,'evidence_examined','Disposable independent examination')",[f.finance_id,adjustmentId,candidate.candidateHash]);
    assert.deepEqual(await recoverCorrectionRecognition(tx,intent),unresolved);
    await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[recognitionGate]);
    const recognized=(await tx.query('SELECT public.approve_settlement_v11_recoverable($1,$2,$3,$4,$5) result',[f.finance_id,adjustmentId,candidate.candidateHash,evidence.id,intent.approvalReason])).rows[0].result;
    const expected={state:'recorded',commandId:adjustmentId,outcome:recognized,executionAuthorized:false};
    assert.equal(recognized.recognizedCents,'1');assert.equal(recognized.collectionAuthorized,false);assert.equal(recognized.generalLedgerPosted,false);
    assert.deepEqual(await recoverCorrectionRecognition(tx,intent),expected);
    assert.deepEqual(await recoverCorrectionRecognition(owner,intent),unresolved);
    assert.deepEqual(await recoverCorrectionRecognition(tx,{...intent,actorId:f.maker}),unresolved);
    assert.deepEqual(await recoverCorrectionRecognition(tx,{...intent,actorId:f.investor_id}),unresolved);
    for(const patch of [{candidateHash:'0'.repeat(64)},{evidenceVersionId:randomUUID()},{approvalReason:'Other approval'}])await assert.rejects(recoverCorrectionRecognition(tx,{...intent,...patch}),/outcome evidence conflict/);
    await assert.rejects(recoverCorrectionRecognition(runtime,intent),/permission denied/i);
    await tx.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=$1",[recognitionGate]);
    assert.deepEqual(await recoverCorrectionRecognition(tx,intent),expected);
    await tx.query("UPDATE public.users SET status='suspended' WHERE id=$1",[f.finance_id]);
    assert.deepEqual(await recoverCorrectionRecognition(tx,intent),unresolved);
    const provisional=await originalRecords(tx);
    for(const key of ['candidates','reviews','recognized'])assert.equal(BigInt(provisional[key]),BigInt(originalBefore[key])+1n);
    for(const key of ['journals','outbox'])assert.equal(provisional[key],originalBefore[key]);
    await tx.query('ROLLBACK');
    assert.deepEqual(await recoverCorrectionRecognition(owner,intent),unresolved);
    assert.deepEqual(await originalRecords(owner),originalBefore);
    assert.deepEqual(await counts(),after);
    assert.deepEqual(await lookup(args),found);
    assert.equal((await owner.query('SELECT public.settlement_v11_recoverable_enabled() enabled')).rows[0].enabled,false);
   }
  }

  // Independently produce the actual approved original partial shortfall.
  // Never infer final operational closure from a posted investor distribution.
  const remainder=" result:=sale_receipt_submit(manager_user,sale_id_v,25000,now(),account_ref,'ordinary-remainder','Synthetic buyer',receipt_doc,'ordinary-remainder');\n PERFORM sale_receipt_decide(finance_user,(result->>'id')::uuid,1,'confirm','Disposable final receipt');";
  assert.equal(extra.split(remainder).length,2);
  const specialExtra=extra.replace(remainder,()=>`
 result:=sale_evidence_upload(staff_id,shipment_id_v,'sale_shortfall','shortfall.pdf','application/pdf',10,repeat('c',64),replace(uuidv7()::text,'-','')||replace(uuidv7()::text,'-',''),'test');
 shortfall_doc:=(result->>'documentVersionId')::uuid;
 result:=sale_shortfall_propose(staff_id,sale_id_v,(SELECT version FROM shipment_sales WHERE id=sale_id_v),'Disposable approved original shortfall',shortfall_doc);
 shortfall_id:=(result->>'id')::uuid;
 IF result->>'amountCents' IS DISTINCT FROM '25000' THEN RAISE EXCEPTION 'shortfall fixture mismatch'; END IF;
 PERFORM sale_shortfall_decide(finance_user,shortfall_id,'approve','Disposable independent shortfall approval');
 `);
  const sfFixture=template.replaceAll('ci_sale_race_fixture','ci_a05_receipt_shortfall')
    .replaceAll('invoice-race','a05-shortfall-invoice')
    .replace("'Synthetic only','{}','test','approved'","'Synthetic v1.1 only','{\"policy\":\"SHEHNAT-FBR-001-v1.1\"}','SHEHNAT-FBR-001-v1.1','approved'")
    .replace(anchor,specialExtra.replaceAll('ordinary-second-invoice','a05-shortfall-second-invoice')+anchor);
  await owner.query(sfFixture);
  const sf=(await owner.query("SELECT f.*,r.activated_by maker,q.id shortfall_id FROM public.ci_a05_receipt_shortfall f JOIN public.shipment_execution_runs r ON r.shipment_id=f.shipment_id JOIN public.shipment_sale_shortfalls q ON q.sale_id=f.sale_id AND q.status='approved'")).rows[0];
  assert.ok(sf);
  const sfGates=['finance.v11_shortfall_settlement_approval_enabled','finance.v11_shortfall_settlement_execution_enabled','finance.internal_funding_enabled',scopedGate];
  const switchSf=async(enabled)=>tx.query("UPDATE public.system_settings SET value=to_jsonb($1::boolean) WHERE key=ANY($2::text[])",[enabled,sfGates]);
  await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
  const verified=(await tx.query('SELECT public.v11_approved_shortfall_source($1,$2,$3) result',[sf.finance_id,sf.listing_id,sf.shortfall_id])).rows[0].result;
  assert.equal(verified.source.shortfallCents,'25000');
  await tx.query('SELECT public.capture_v11_shortfall_source($1,$2,$3,$4)',[sf.maker,sf.listing_id,sf.shortfall_id,verified.sourceHash]);
  await tx.query('COMMIT');
  await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
  await tx.query('SELECT public.review_v11_shortfall_source($1,$2,$3,$4,$5)',[sf.finance_id,sf.shortfall_id,verified.sourceHash,'evidence_examined','A05 independent shortfall review']);
  await tx.query('COMMIT');
  const sp=await capturePreparationEvidence(owner,sf.maker,sf.listing_id,0);
  assert.ok(sp.blockers.includes('outstanding_obligations'));
  await reviewPreparationEvidence(owner,sf.finance_id,sp.diagnosticId,sp.evidenceHash,'examined','A05 independent preparation review');
  const sc=await captureV11AllocationCandidate(owner,sf.maker,sp.diagnosticId,sp.evidenceHash,sp.liabilityHash);
  await reviewV11AllocationCandidate(owner,sf.finance_id,sp.diagnosticId,sc.candidateHash,'calculation_checked','A05 independent arithmetic review');
  const previewArgs=[sf.finance_id,sp.diagnosticId,sc.candidateHash,sf.shortfall_id,verified.sourceHash];
  await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
  const preview=(await tx.query('SELECT public.preview_v11_shortfall_settlement($1,$2,$3,$4,$5) result',previewArgs)).rows[0].result;
  assert.equal(preview.preview.postingAuthorized,false);
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[sfGates[0]]);
  const approval=(await tx.query('SELECT public.approve_v11_shortfall_settlement($1,$2,$3,$4,$5,$6,$7) result',[...previewArgs,preview.previewHash,'A05 independent specialized approval'])).rows[0].result;
  assert.equal(approval.financialApproval,true);assert.equal(approval.listingClosureAuthorized,false);
  await switchSf(false);await tx.query('COMMIT');
  const sfPayload={candidateHash:sc.candidateHash,planHash:approval.planHash};
  const sfArgs=[sf.finance_id,'settlement',sp.diagnosticId,'shortfall_execute',sp.diagnosticId,JSON.stringify(sfPayload)];
  const sfExec='SELECT public.execute_v11_shortfall_settlement($1,$2,$3,$4) result';
  const sfExecArgs=[sf.finance_id,sp.diagnosticId,sc.candidateHash,approval.planHash];
  assert.deepEqual(await lookup(sfArgs),unresolved);
  const sfBefore=await counts();
  await tx.query('BEGIN');await switchSf(true);
  const sfRolled=(await tx.query(sfExec,sfExecArgs)).rows[0].result;
  assert.equal(sfRolled.listingClosureAuthorized,false);
  await tx.query('ROLLBACK');
  assert.deepEqual(await lookup(sfArgs),unresolved);assert.deepEqual(await counts(),sfBefore);
  await tx.query('BEGIN');await switchSf(true);
  const sfPosted=(await tx.query(sfExec,sfExecArgs)).rows[0].result;
  assert.equal(sfPosted.status,'posted');assert.equal(sfPosted.listingStatus,'live');assert.equal(sfPosted.stage,5);
  assert.equal(sfPosted.listingClosureAuthorized,false);assert.ok(sfPosted.journalId);
  assert.deepEqual((await tx.query(sfExec,sfExecArgs)).rows[0].result,sfPosted);
  await switchSf(false);await tx.query('SET CONSTRAINTS ALL IMMEDIATE');await tx.query('COMMIT');
  const sfAfter=await counts();
  assert.equal(BigInt(sfAfter.receipts),BigInt(sfBefore.receipts)+1n);
  assert.equal(BigInt(sfAfter.journals),BigInt(sfBefore.journals)+1n);
  const sfFound=await lookup(sfArgs);
  assert.deepEqual(sfFound,{state:'recorded',commandId:sp.diagnosticId,outcome:sfPosted,executionAuthorized:false});
  assert.deepEqual(await lookup(sfArgs),sfFound);
  assert.deepEqual(await lookup([sf.maker,...sfArgs.slice(1)]),unresolved);
  await assert.rejects(lookup([sf.investor_id,...sfArgs.slice(1)]),e=>e.code==='42501');
  await assert.rejects(lookup([...sfArgs.slice(0,3),'execute',...sfArgs.slice(4)]),e=>e.code==='40001');
  await assert.rejects(lookup([...sfArgs.slice(0,5),JSON.stringify({...sfPayload,candidateHash:'0'.repeat(64)})]),e=>e.code==='40001');
  assert.equal((await owner.query('SELECT status FROM public.listings WHERE id=$1',[sf.listing_id])).rows[0].status,'live');
  const event=(await owner.query("SELECT payload FROM public.outbox_events WHERE aggregate_id=$1 AND event_type='settlement.shortfall_posted' AND dedupe_key=$2",[sfPosted.settlementId,'settlement-v11:'+sp.diagnosticId])).rows;
  assert.equal(event.length,1);assert.equal(event[0].payload.listingClosureAuthorized,false);
  assert.equal(event[0].payload.shortfallId,sf.shortfall_id);
  const sfReconciled=await readSettlementReconciliationDiagnostics(owner,200,{settlement_id:sfPosted.settlementId,settlement_version_id:null,reason:''});
  assert.deepEqual(sfReconciled.exceptions.filter(x=>x.settlement_id===sfPosted.settlementId).map(x=>x.reason),['posting_requires_separate_acceptance']);
  assert.equal(sfReconciled.postingCertified,false);
  assert.deepEqual(await counts(),sfAfter);
  assert.equal((await owner.query("SELECT count(*)::int n FROM public.system_settings WHERE key=ANY($1::text[]) AND value='true'::jsonb",[sfGates])).rows[0].n,0);
  // Genuine first recovery after independently posted shortfall.
  const lateGates=['finance.v11_post_settlement_receipt_enabled','finance.sale_receipts_enabled','finance.internal_funding_enabled','finance.v11_late_recovery_approval_enabled','finance.v11_late_recovery_execution_enabled'];
  const lateSettings=async()=>(await owner.query('SELECT key,value FROM public.system_settings WHERE key=ANY($1::text[]) ORDER BY key',[lateGates])).rows;
  const savedLate=await lateSettings();assert.equal(savedLate.length,lateGates.length);assert.ok(savedLate.every(x=>x.value===false));
  const lateCounts=async()=>(await owner.query("SELECT (SELECT count(*) FROM public.settlement_v11_recovery_receipts)::text receipts,(SELECT count(*) FROM public.external_incoming_payment_claims)::text claims,(SELECT count(*) FROM public.settlement_v11_late_recovery_executions)::text executions,(SELECT count(*) FROM public.ledger_transactions)::text journals,(SELECT count(*) FROM public.audit_logs)::text audit,(SELECT count(*) FROM public.outbox_events)::text outbox")).rows[0];
  const doc=(await owner.query("SELECT public.sale_evidence_upload($1,$2,'sale_receipt','a05-late-recovery.pdf','application/pdf',10,$3,$4,'test') result",[sf.maker,sf.shipment_id,'e'.repeat(64),randomUUID().replaceAll('-','')+randomUUID().replaceAll('-','')])).rows[0].result.documentVersionId;
  const lateId=randomUUID(),bankRef='a05-recovery-'+lateId;
  const received=(await owner.query('SELECT clock_timestamp()::text t')).rows[0].t;
  const lateBefore=await lateCounts();
  await tx.query('BEGIN');
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=ANY($1::text[])",[lateGates]);
  await tx.query('SELECT public.submit_v11_recovery_receipt($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)',[sf.maker,lateId,sfPosted.settlementId,sf.shortfall_id,'1000',received,sf.account_ref,bankRef,doc,'Disposable verified late payment']);
  const incoming=(await tx.query('SELECT public.confirm_v11_recovery_receipt($1,$2,$3) result',[sf.finance_id,lateId,'Independent disposable bank verification'])).rows[0].result;
  assert.equal(incoming.amountCents,'1000');assert.equal(incoming.distributionAuthorized,false);
  const lc=(await tx.query('SELECT public.capture_v11_late_recovery($1,$2,$3,$4,$5,$6) result',[sf.maker,sfPosted.settlementId,lateId,null,null,null])).rows[0].result;
  assert.equal(lc.candidate.calculation.amount,'1000');assert.equal(lc.candidate.calculation.fee,'0');assert.equal(lc.candidate.calculation.managerShare,'0');
  const intent={actorId:sf.finance_id,receiptId:lateId,candidateHash:lc.candidateHash};
  await tx.query('SELECT public.approve_v11_late_recovery($1,$2,$3,$4,$5)',[sf.finance_id,lateId,lc.candidateHash,false,'Disposable independent late recovery approval']);
  assert.deepEqual(await recoverLateRecoveryExecution(tx,intent),unresolved);
  const execLate='SELECT public.execute_v11_late_recovery($1,$2,$3) result',lateArgs=[sf.finance_id,lateId,lc.candidateHash];
  await tx.query('SAVEPOINT late_execution');
  const rolledLate=(await tx.query(execLate,lateArgs)).rows[0].result;
  assert.deepEqual(await recoverLateRecoveryExecution(tx,intent),{state:'recorded',commandId:lateId,outcome:rolledLate,executionAuthorized:false});
  assert.deepEqual(await recoverLateRecoveryExecution(owner,intent),unresolved);
  await tx.query('ROLLBACK TO SAVEPOINT late_execution');await tx.query('RELEASE SAVEPOINT late_execution');
  assert.deepEqual(await recoverLateRecoveryExecution(tx,intent),unresolved);
  const executedLate=(await tx.query(execLate,lateArgs)).rows[0].result;
  assert.deepEqual((await tx.query(execLate,lateArgs)).rows[0].result,executedLate);
  const expectedLate={state:'recorded',commandId:lateId,outcome:executedLate,executionAuthorized:false};
  assert.deepEqual(await recoverLateRecoveryExecution(tx,intent),expectedLate);
  await tx.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=ANY($1::text[])",[lateGates]);
  await tx.query('SET CONSTRAINTS ALL IMMEDIATE');await tx.query('COMMIT');
  const lateAfter=await lateCounts();
  for(const key of ['receipts','claims','executions'])assert.equal(BigInt(lateAfter[key]),BigInt(lateBefore[key])+1n);
  assert.equal(BigInt(lateAfter.journals),BigInt(lateBefore.journals)+2n);
  assert.equal(lateAfter.outbox,lateBefore.outbox);
  assert.deepEqual(await recoverLateRecoveryExecution(owner,intent),expectedLate);
  assert.deepEqual(await recoverLateRecoveryExecution(owner,{...intent,actorId:sf.maker}),unresolved);
  assert.deepEqual(await recoverLateRecoveryExecution(owner,{...intent,actorId:sf.investor_id}),unresolved);
  assert.deepEqual(await recoverLateRecoveryExecution(owner,{...intent,receiptId:randomUUID()}),unresolved);
  await assert.rejects(recoverLateRecoveryExecution(owner,{...intent,candidateHash:'0'.repeat(64)}),/outcome evidence conflict/);
  await assert.rejects(recoverLateRecoveryExecution(runtime,intent),/permission denied/i);
  await tx.query('BEGIN');
  await tx.query("UPDATE public.users SET status='suspended' WHERE id=$1",[sf.finance_id]);
  assert.deepEqual(await recoverLateRecoveryExecution(tx,intent),unresolved);
  await tx.query('ROLLBACK');
  assert.deepEqual(await recoverLateRecoveryExecution(owner,intent),expectedLate);
  assert.deepEqual(await lateCounts(),lateAfter);assert.deepEqual(await lateSettings(),savedLate);
  assert.deepEqual(await lookup(sfArgs),sfFound);
  assert.equal((await owner.query("SELECT status FROM public.listings WHERE id=$1",[sf.listing_id])).rows[0].status,'live');
 }finally{await tx.query('ROLLBACK').catch(()=>{});tx.release();await runtime.end();await owner.end();}
});
