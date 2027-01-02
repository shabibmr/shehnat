import {test} from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {readFile} from 'node:fs/promises';
import {randomUUID} from 'node:crypto';
import {capturePreparationEvidence,reviewPreparationEvidence,captureV11AllocationCandidate,reviewV11AllocationCandidate} from '../dist/settlement-preparation-evidence.js';

const db=process.env.DATABASE_URL,restricted=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const id=n=>'00000000-0000-7000-8000-'+String(n).padStart(12,'0');

test('A05 genuine Treasury overrun fill is a valid shareholder original contribution source',{skip:!db||!restricted},async()=>{
 for(const url of [db,restricted]){const address=new URL(url);assert.ok(['localhost','127.0.0.1','[::1]'].includes(address.hostname));assert.ok(['/shehnat_ci','/adm006_validation'].includes(address.pathname));}
 const owner=new Pool({connectionString:db}),runtime=new Pool({connectionString:restricted}),tx=await owner.connect();
 const gates=['finance.shareholder_funding_enabled','finance.internal_funding_enabled','finance.treasury_funding_enabled','trade.shipment_execution_enabled','finance.sale_receipts_enabled','finance.treasury_overrun_enabled','finance.expense_payments_enabled','finance.v11_general_settlement_approval_enabled'];
 const count=async()=>(await owner.query("SELECT (SELECT count(*) FROM public.ledger_transactions)::text journals,(SELECT count(*) FROM public.settlements)::text settlements,(SELECT count(*) FROM public.settlement_v11_execution_receipts)::text receipts,(SELECT count(*) FROM public.outbox_events)::text outbox,(SELECT count(*) FROM public.audit_logs)::text audit")).rows[0];
 try{
  const template=await readFile(new URL('./fixtures/restricted-waiver.sql',import.meta.url),'utf8');
  const anchor="'{\"shareholderShareBps\":7500,\"waiverStandInBps\":2000}','test','approved'";
  assert.equal(template.split(anchor).length,2);
  // New synthetic rule is pinned before approval; never repin historical listings.
  {
  const separateBuyer=true,overdue=false;
  const table='ci_a05_shareholder_overrun';
  let fixture=template.replaceAll('restricted_waiver_fixture',table)
   .replace(anchor,()=>"'{"+"\"shareholderShareBps\":7500,\"waiverStandInBps\":2000,\"policy\":\"SHEHNAT-FBR-001-v1.1\"}','SHEHNAT-FBR-001-v1.1','approved'");
  if(separateBuyer){
   const review="result:=public.staff_record_shareholder_review(staff_id,request_id_v,1,manager_party,true,'synthetic waiver');";
   assert.equal(fixture.split(review).length,2);
   fixture=fixture.replace(review,()=> "PERFORM public.owner_set_shareholder(staff_id,other_party,0,true,'synthetic distinct buyer shareholder');\n  "+review.replace('manager_party','other_party'));
  }
  await owner.query(fixture);
  const f=(await owner.query('SELECT * FROM public.'+table)).rows[0];assert.ok(f);
  const buyerParty=separateBuyer?(await owner.query('SELECT id FROM public.parties WHERE user_id=$1',[f.other_user])).rows[0].id:f.manager_party;
  assert.equal((await owner.query("SELECT count(*)::int n FROM public.system_settings WHERE key=ANY($1::text[]) AND value='true'::jsonb",[gates])).rows[0].n,0);
  await tx.query('BEGIN');
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=ANY($1::text[])",[gates.slice(0,5)]);
  const approved=(await tx.query("SELECT public.listing_decide_review($1,$2,2,'approve',NULL) result",[f.checker_id,f.request_id])).rows[0].result;
  assert.equal(approved.listingStatus,'live');
  const {rows:[accounts]}=await tx.query("SELECT (SELECT a.id FROM public.ledger_accounts a JOIN public.parties p ON p.id=a.party_id WHERE p.user_id=$1 AND a.kind='wallet') wallet,(SELECT id FROM public.ledger_accounts WHERE code='external:clearing') external",[f.investor_user]);
  // Opening wallet cash is explicitly a disposable test credit, not trade income.
  await tx.query("SELECT public.ledger_post('synthetic_test_credit',$1,$2::jsonb)",['a05-shareholder-wallet:'+randomUUID(),JSON.stringify([{account_id:accounts.external,amount_cents:'-80000'},{account_id:accounts.wallet,amount_cents:'80000'}])]);
  await tx.query("SELECT public.fund_listing($1,$2,'investor',$3,$4)",[f.listing_id,f.investor_user,overdue?75000:80000,'a05-shareholder-invest:'+randomUUID()]);
  const shipment=(await tx.query('SELECT id FROM public.shipments WHERE listing_version_id=$1',[f.version_id])).rows[0].id;
  const run=async(actor,step,version,action)=>(await tx.query("SELECT public.shipment_execute($1,$2,$3,$4,$5,'[]') result",[actor,shipment,step,version,action])).rows[0].result;
  let current={version:1}; // The last funding opened the shipment (migration 252).
  const steps=(await tx.query('SELECT id,verification_required FROM public.shipment_steps WHERE shipment_id=$1 ORDER BY sequence_no',[shipment])).rows;
  assert.equal(steps.length,5);
  current=await run(f.manager_user,steps[0].id,current.version,'start');
  current=await run(f.manager_user,steps[0].id,current.version,'complete');
  if(steps[0].verification_required)current=await run(f.checker_id,steps[0].id,current.version,'verify');
  // Genuine over-budget expense: budget 100000, expense 110000, no proceeds, so
  // shortfall is 10000 and must be funded by an independently approved Treasury overrun.
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=ANY($1::text[])",[['finance.treasury_overrun_enabled','finance.expense_payments_enabled']]);
  const cat=(await tx.query('SELECT id FROM public.expense_categories ORDER BY id LIMIT 1')).rows[0].id;
  const doc=async(type,name)=>{const d=(await tx.query('INSERT INTO public.documents(owner_party_id,document_type,created_by) VALUES($1,$2,$3) RETURNING id',[f.manager_party,type,f.manager_user])).rows[0].id;
   return (await tx.query("INSERT INTO public.document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by) VALUES($1,1,$2,'application/pdf',10,$3,$4,'test','clean',$5) RETURNING id",[d,name,'e'.repeat(64),randomUUID(),f.manager_user])).rows[0].id;};
  const expenseDoc=await doc('expense_evidence','a05-overrun-cost.pdf');
  const proofDoc=(await tx.query("SELECT public.sale_evidence_upload($1,$2,'proceeds_evidence','a05-overrun-proof.pdf','application/pdf',10,$3,$4,'test') result",[f.manager_user,shipment,'f'.repeat(64),randomUUID().replaceAll('-','')+randomUUID().replaceAll('-','')])).rows[0].result.documentVersionId;
  const expense=(await tx.query("SELECT public.expense_propose($1,$2,NULL,$3,'goods','Disposable over-budget goods cost',110000,$4,$5) result",[f.manager_user,shipment,cat,expenseDoc,'a05-overrun-expense:'+randomUUID()])).rows[0].result;
  const overrun=(await tx.query("SELECT public.overrun_propose($1,$2,1,'Documented goods cost overrun',$3,$4) result",[f.maker_id,expense.id,proofDoc,'a05-overrun:'+randomUUID()])).rows[0].result;
  assert.equal(overrun.shortfallCents,'10000');
  const treasuryId=(await tx.query("SELECT id FROM public.ledger_accounts WHERE code='platform:treasury'")).rows[0].id;
  await tx.query("SELECT public.ledger_post('synthetic_test_credit',$1,$2::jsonb)",['a05-overrun-cash:'+randomUUID(),JSON.stringify([{account_id:accounts.external,amount_cents:'-10000'},{account_id:treasuryId,amount_cents:'10000'}])]);
  await tx.query("SELECT public.overrun_decide($1,$2,1,'approve','Disposable independent overrun approval')",[f.checker_id,overrun.id]);
  const executedOverrun=(await tx.query("SELECT public.overrun_decide($1,$2,2,'execute','Authorize exact shortfall') result",[f.checker_id,overrun.id])).rows[0].result;
  assert.equal(executedOverrun.shortfallCents,'10000');assert.ok(executedOverrun.contributionId);
  await tx.query("SELECT public.expense_decide($1,$2,2,'pay','Disposable approved goods payment',$3)",[f.checker_id,expense.id,'a05-overrun-payment:'+randomUUID()]);
  const account='a05-shareholder:'+f.listing_id;
  await tx.query('INSERT INTO public.sale_receiving_accounts VALUES($1,true)',[account]);
  const evidence=async(purpose,name)=>(await tx.query("SELECT public.sale_evidence_upload($1,$2,$3,$4,'application/pdf',10,$5,$6,'test') result",[f.manager_user,shipment,purpose,name,'a'.repeat(64),randomUUID().replaceAll('-','')+randomUUID().replaceAll('-','')])).rows[0].result.documentVersionId;
  const invoice=await evidence('sale_invoice','a05-invoice.pdf'),receipt=await evidence('sale_receipt','a05-receipt.pdf');
  const sale=(await tx.query("SELECT public.sale_propose($1,$2,$3,current_date,130000,$4) result",[f.manager_user,shipment,'a05-shareholder-invoice:'+randomUUID(),invoice])).rows[0].result;
  await tx.query("SELECT public.sale_confirm($1,$2,1,'Disposable independent invoice approval')",[f.checker_id,sale.id]);
  const payment=(await tx.query("SELECT public.sale_receipt_submit($1,$2,130000,now(),$3,$4,'Synthetic buyer',$5,$4) result",[f.manager_user,sale.id,account,'a05-shareholder-payment:'+randomUUID(),receipt])).rows[0].result;
  await tx.query("SELECT public.sale_receipt_decide($1,$2,1,'confirm','Disposable verified receipt')",[f.checker_id,payment.id]);
  for(const step of steps.slice(1)){
   current=await run(f.manager_user,step.id,current.version,'start');
   current=await run(f.manager_user,step.id,current.version,'complete');
   if(step.verification_required)current=await run(f.checker_id,step.id,current.version,'verify');
  }
  assert.equal((await tx.query('SELECT derived_stage FROM public.shipment_progress WHERE shipment_id=$1',[shipment])).rows[0].derived_stage,5);
  await tx.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key=ANY($1::text[])",[gates]);
  await tx.query('COMMIT');
  const overrunFunding=(await owner.query("SELECT id,requested_by FROM public.funding_requests WHERE listing_id=$1 AND request_type='overrun_fill' AND status='executed'",[f.listing_id])).rows[0];assert.ok(overrunFunding);
  const p=await capturePreparationEvidence(owner,f.maker_id,f.listing_id,0);
  await reviewPreparationEvidence(owner,f.checker_id,p.diagnosticId,p.evidenceHash,'examined','Disposable independent source review');
  const c=await captureV11AllocationCandidate(owner,f.maker_id,p.diagnosticId,p.evidenceHash,p.liabilityHash);
  await reviewV11AllocationCandidate(owner,f.checker_id,p.diagnosticId,c.candidateHash,'calculation_checked','Disposable independent calculation review');
  const readSource=async pool=>(await pool.query('SELECT public.v11_shareholder_settlement_source($1) result',[p.diagnosticId])).rows[0].result;
  const source=await readSource(owner);
  assert.equal(source.capitalCents,'110000');assert.equal(source.treasuryCapitalCents,'30000');
  assert.equal(source.fundingSources.length,2);
  const fill=source.fundingSources.find(x=>x.type==='overrun_fill');
  assert.deepEqual(fill,{requestId:overrunFunding.id,type:'overrun_fill',contributionId:executedOverrun.contributionId,journalId:executedOverrun.journalId,amountCents:'10000',actorId:f.checker_id});
  const weights=c.candidate.calculation.allocations;
  assert.equal(weights.find(a=>a.id===executedOverrun.contributionId).capital,'10000');
  assert.equal(weights.reduce((n,a)=>n+BigInt(a.capital),0n),110000n);
  assert.equal(source.executionEnabled,false);assert.equal(source.eligibleForApproval,false);
  // Disposable rollback-only tampers: every overrun provenance condition must reject.
  const o=executedOverrun.id??overrun.id;
  const tampers=[
   ['overrun not executed',"UPDATE public.expense_overrun_requests SET status='approved' WHERE id=$1",[o]],
   ['overrun shortfall differs',"UPDATE public.expense_overrun_requests SET shortfall_cents=shortfall_cents+1 WHERE id=$1",[o]],
   ['overrun approver is expense creator',"UPDATE public.expense_overrun_requests SET approved_by=$2 WHERE id=$1",[o,f.manager_user]],
   ['overrun executor is expense creator',"UPDATE public.expense_overrun_requests SET executed_by=$2 WHERE id=$1",[o,f.manager_user]],
   ['overrun execute audit missing',"DELETE FROM public.audit_logs WHERE action='overrun.execute' AND entity_id=$1",[o]],
   ['overrun approve audit missing',"DELETE FROM public.audit_logs WHERE action='overrun.approve' AND entity_id=$1",[o]],
   ['overrun journal kind changed',"UPDATE public.ledger_transactions SET kind='generic_x' WHERE id=$1",[executedOverrun.journalId]],
   ['overrun contribution refunded',"INSERT INTO public.contribution_refunds(contribution_id,listing_id,amount_cents,ledger_transaction_id,reason,created_by) SELECT id,listing_id,1,ledger_transaction_id,'probe',created_by FROM public.contributions WHERE id=$1",[executedOverrun.contributionId]],
  ];
  for(const [name,sql,args] of tampers){
   await tx.query('BEGIN');
   try {
    await tx.query('SET LOCAL session_replication_role=replica');
    await tx.query(sql,args);
    await assert.rejects(readSource(tx),e=>['40001','23514'].includes(e.code),'tamper must be rejected: '+name);
   } finally {await tx.query('ROLLBACK');}
   assert.deepEqual(await readSource(owner),source,'rollback restored source: '+name);
  }
  assert.equal((await owner.query("SELECT count(*)::int n FROM public.system_settings WHERE key=ANY($1::text[]) AND value='true'::jsonb",[gates])).rows[0].n,0);
  }
 }finally{await tx.query('ROLLBACK').catch(()=>{});tx.release();await runtime.end();await owner.end();}
});
