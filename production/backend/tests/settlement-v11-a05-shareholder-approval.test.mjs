import {test} from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {readFile} from 'node:fs/promises';
import {randomUUID} from 'node:crypto';
import {capturePreparationEvidence,reviewPreparationEvidence,captureV11AllocationCandidate,reviewV11AllocationCandidate} from '../dist/settlement-preparation-evidence.js';

const db=process.env.DATABASE_URL,restricted=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const id=n=>'00000000-0000-7000-8000-'+String(n).padStart(12,'0');

test('A05 migration 224 shareholder approval and owner documentary exception behave exactly as approved',{skip:!db||!restricted},async()=>{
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
  const table='ci_a05_shareholder_approval';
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

  const GATE='finance.v11_shareholder_settlement_approval_enabled';
  const BLOCKER='related_party_and_sharia_documentary_verification_pending';
  const source=(await owner.query('SELECT public.v11_shareholder_settlement_source($1) result',[p.diagnosticId])).rows[0].result;
  const digest=source.sourceDigest,cand=c.candidateHash,TEXT='Owner confirms related-party and Sharia paperwork exception for this listing.';
  assert.match(digest,/^[0-9a-f]{64}$/);
  const mk=async(email,role)=>{const u=(await owner.query("INSERT INTO public.users(email,password_hash,account_type,status) VALUES($1,'test','staff','active') RETURNING id",[email+randomUUID()+'@example.invalid'])).rows[0].id;
   if(role)await owner.query("INSERT INTO public.user_roles(user_id,role_id) SELECT $1,id FROM public.roles WHERE code=$2",[u,role]);return u;};
  const approver=await mk('a05-approver-','owner'),plain=await mk('a05-plain-',null),signer2=await mk('a05-signer2-','owner');
  const rr=async()=>{await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[GATE]);};
  const sign=(actor,o={})=>tx.query('SELECT public.sign_v11_shareholder_documentary_exception($1,$2,$3,$4,$5,$6) r',[actor,p.diagnosticId,o.cand??cand,o.digest??digest,o.blocker??BLOCKER,o.text??TEXT]).then(x=>x.rows[0].r);
  const prep=(actor,decision,ex)=>tx.query('SELECT public.prepare_v11_shareholder_settlement_decision($1,$2,$3,$4,$5,$6) r',[actor,p.diagnosticId,cand,digest,decision,ex]).then(x=>x.rows[0].r);
  const decide=(actor,decision,ex,reason='Independent Treasury shareholder settlement approval')=>tx.query('SELECT public.decide_v11_shareholder_settlement($1,$2,$3,$4,$5,$6,$7) r',[actor,p.diagnosticId,cand,digest,decision,ex,reason]).then(x=>x.rows[0].r);
  const audits=async action=>Number((await tx.query("SELECT count(*) n FROM public.audit_logs WHERE action=$1 AND entity_id=$2",[action,f.listing_id])).rows[0].n);
  const inTx=async fn=>{await rr();try{return await fn();}finally{await tx.query('ROLLBACK');}};
  const code=x=>e=>e.code===x;
  const rej=async(fn,c)=>{await tx.query('SAVEPOINT r');await assert.rejects(fn(),c);await tx.query('ROLLBACK TO r');};
  const owner_signer=f.checker_id;
  // Gate off by default, non-RR refused, bad signers and bad inputs refused.
  await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');await assert.rejects(sign(owner_signer),code('55000'));await tx.query('ROLLBACK');
  await tx.query('BEGIN');await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[GATE]);await assert.rejects(sign(owner_signer),code('25001'));await tx.query('ROLLBACK');
  await inTx(async()=>{
   await rej(()=>sign(plain),code('42501'));
   await rej(()=>sign(owner_signer,{blocker:'v11_rule_activation_and_active_listing_transition_not_authorized'}),code('22023'));
   await rej(()=>sign(owner_signer,{text:'   '}),code('22023'));
  });
  await inTx(async()=>{await rej(()=>sign(owner_signer,{digest:'0'.repeat(64)}),code('40001'));});
  await inTx(async()=>{await rej(()=>sign(owner_signer,{cand:'1'.repeat(64)}),code('40001'));});
  // Signing: original database time kept on replay; one recorded audit; conflicting replay is 40001.
  await inTx(async()=>{
   const s=await sign(owner_signer);assert.equal(s.replayed,false);assert.equal(s.signedBy,owner_signer);assert.equal(s.financialApproval,false);assert.equal(s.postingAuthorized,false);
   assert.equal(await audits('settlement.v11.shareholder_documentary_exception_recorded'),1);
   const again=await sign(owner_signer);assert.equal(again.replayed,true);assert.equal(again.signedAt,s.signedAt);assert.equal(again.exceptionDigest,s.exceptionDigest);
   assert.equal(await audits('settlement.v11.shareholder_documentary_exception_recorded'),1);
   await rej(()=>sign(owner_signer,{text:TEXT+' changed'}),code('40001'));
   await rej(()=>sign(approver),code('40001'));
  });
  // Concurrent suspension or role revocation holding the row lock refuses signing (NOWAIT), never waits.
  {
   const other=await owner.connect();
   try{
    await other.query('BEGIN');await other.query("UPDATE public.users SET status='suspended' WHERE id=$1",[owner_signer]);
    await rr();await rej(()=>sign(owner_signer),code('55P03'));await tx.query('ROLLBACK');
    await other.query('ROLLBACK');
    await other.query('BEGIN');await other.query("UPDATE public.user_roles SET revoked_at=now() WHERE user_id=$1",[owner_signer]);
    await rr();await rej(()=>sign(owner_signer),code('55P03'));await tx.query('ROLLBACK');
    await other.query('ROLLBACK');
   }finally{await other.query('ROLLBACK').catch(()=>{});other.release();}
  }
  // Prepare / decide gates.
  await inTx(async()=>{await rej(()=>prep(approver,'approve_settlement',null),code('22023'));});
  await inTx(async()=>{await rej(()=>prep(approver,'approve_settlement','2'.repeat(64)),code('23514'));});
  await inTx(async()=>{await rej(()=>prep(approver,'return_for_correction','2'.repeat(64)),code('22023'));});
  await inTx(async()=>{
   const s=await sign(owner_signer);
   await rej(()=>prep(f.maker_id,'approve_settlement',s.exceptionDigest),code('42501'));
   await rej(()=>prep(f.checker_id,'approve_settlement',s.exceptionDigest),code('42501'));
   await rej(()=>prep(plain,'approve_settlement',s.exceptionDigest),code('42501'));
   await rej(()=>prep(approver,'approve_settlement','3'.repeat(64)),code('23514'));
   // Return for correction consumes no exception and writes no accepted event.
   const back=await decide(approver,'return_for_correction',null);
   assert.equal(back.financialApproval,false);assert.equal(back.exceptionDigest,null);assert.equal(await audits('settlement.v11.shareholder_documentary_exception_accepted'),0);
  });
  // Approval: exact plan, both audit events, exact replay emits nothing new, conflicting replay is 40001.
  await inTx(async()=>{
   const s=await sign(signer2);
   const plan=await prep(approver,'approve_settlement',s.exceptionDigest);
   assert.equal(plan.settlementScope,'shareholder_treasury_profit');assert.equal(plan.postingAuthorized,false);assert.equal(plan.executionEnabled,false);assert.equal(plan.sourceFrozen,false);
   assert.equal(plan.ownerException.exceptionDigest,s.exceptionDigest);assert.equal(plan.ownerException.signedBy,signer2);
   const sum=plan.journalLines.reduce((n,l)=>n+BigInt(l.amount_cents),0n);assert.equal(sum,0n);
   const share=plan.distributions.filter(d=>d.kind==='shareholder_share').reduce((n,d)=>n+BigInt(d.amountCents),0n);
   assert.equal(share,BigInt(c.candidate.calculation.shareholder));
   // Every typed line must be a kind the settlement table accepts, or SHS-05 cannot insert it.
   const allowedKinds=['capital_and_result','treasury_capital_and_result','manager_share','service_fee','shareholder_share','reserve_share'];
   assert.deepEqual(plan.distributions.filter(d=>!allowedKinds.includes(d.kind)),[]);
   assert.ok(BigInt(c.candidate.calculation.reserve)>0n,'fixture must exercise a positive Reserve line');
   assert.equal(plan.distributions.filter(d=>d.kind==='reserve_share').reduce((n,d)=>n+BigInt(d.amountCents),0n),BigInt(c.candidate.calculation.reserve));
   const d1=await decide(approver,'approve_settlement',s.exceptionDigest);
   assert.equal(d1.financialApproval,true);assert.equal(d1.postingAuthorized,false);assert.equal(d1.settlementStateChanged,false);
   assert.equal(await audits('settlement.v11.shareholder_documentary_exception_accepted'),1);assert.equal(await audits('settlement.v11.shareholder_financial_decision'),1);
   const d2=await decide(approver,'approve_settlement',s.exceptionDigest);assert.equal(d2.decidedAt,d1.decidedAt);assert.equal(d2.planHash,d1.planHash);
   assert.equal(await audits('settlement.v11.shareholder_documentary_exception_accepted'),1);assert.equal(await audits('settlement.v11.shareholder_financial_decision'),1);
   await rej(()=>decide(approver,'approve_settlement',s.exceptionDigest,'A different reason'),code('40001'));
   const cur=await tx.query('SELECT public.assert_v11_shareholder_decision_current($1) r',[p.diagnosticId]);assert.equal(cur.rows[0].r.current,true);
   // Immutability of both new tables, and nothing posted.
   for(const sql of ["UPDATE public.settlement_v11_shareholder_decisions SET reason='x'","DELETE FROM public.settlement_v11_shareholder_decisions","UPDATE public.settlement_v11_shareholder_exceptions SET exception_text='x'","DELETE FROM public.settlement_v11_shareholder_exceptions"]){
    await tx.query('SAVEPOINT s');await assert.rejects(tx.query(sql));await tx.query('ROLLBACK TO s');
   }
   assert.equal(Number((await tx.query('SELECT count(*) n FROM public.settlements WHERE listing_id=$1',[f.listing_id])).rows[0].n),0);
   // B01: the signer is the immutable historical actor. Losing the owner role afterwards does not void the decision.
   await tx.query("UPDATE public.user_roles SET revoked_at=now() WHERE user_id=$1",[signer2]);
   const still=await tx.query('SELECT public.assert_v11_shareholder_decision_current($1) r',[p.diagnosticId]);assert.equal(still.rows[0].r.current,true);
   // Audit binding: recorded event carries the stored time; accepted event carries decision identity and stored time.
   const rec=(await tx.query("SELECT details FROM public.audit_logs WHERE action='settlement.v11.shareholder_documentary_exception_recorded' AND entity_id=$1",[f.listing_id])).rows[0].details;
   assert.equal(rec.exceptionId,p.diagnosticId);assert.equal(new Date(rec.signedAt).getTime(),new Date(s.signedAt).getTime());assert.equal(rec.signedBy,signer2);
   const acc=(await tx.query("SELECT details FROM public.audit_logs WHERE action='settlement.v11.shareholder_documentary_exception_accepted' AND entity_id=$1",[f.listing_id])).rows[0].details;
   assert.equal(acc.decisionId,p.diagnosticId);assert.equal(acc.exceptionId,p.diagnosticId);assert.equal(acc.planHash,d1.planHash);assert.equal(acc.signedBy,signer2);assert.equal(acc.approvedBy,approver);
   assert.equal(new Date(acc.signedAt).getTime(),new Date(s.signedAt).getTime());assert.equal(new Date(acc.decidedAt).getTime(),new Date(d1.decidedAt).getTime());
  });
  // The signer may also approve only if independent of maker, capturer and both reviewers (checker is a reviewer).
  await inTx(async()=>{const s=await sign(approver);assert.equal(s.signedBy,approver);const plan=await prep(approver,'approve_settlement',s.exceptionDigest);assert.equal(plan.ownerException.signedBy,approver);});
  await inTx(async()=>{const s=await sign(f.checker_id);await rej(()=>prep(f.checker_id,'approve_settlement',s.exceptionDigest),code('42501'));});
  // Protected direct insert: every invalid caller value is refused; a valid direct insert is audited atomically
  // and its stored time is the database time, not a caller value.
  const direct=(o={})=>tx.query("INSERT INTO public.settlement_v11_shareholder_exceptions(diagnostic_id,listing_id,listing_version_id,candidate_hash,source_digest,blocker_code,exception_text,signed_by,exception_digest,signed_at) VALUES($1,$2,$3,$4,$5,$6,$7,$8,public.v11_shareholder_exception_digest($1,$2,$3,$4,$5,$6,$8,$7),$9)",
   [p.diagnosticId,o.listing??f.listing_id,o.version??f.version_id,o.cand??cand,o.digest??digest,BLOCKER,TEXT,o.signer??owner_signer,o.at??'2001-01-01T00:00:00Z']);
  await inTx(async()=>{await rej(()=>direct({signer:plain}),code('42501'));});
  await inTx(async()=>{await rej(()=>direct({cand:'1'.repeat(64)}),code('40001'));});
  await inTx(async()=>{await rej(()=>direct({digest:'0'.repeat(64)}),code('40001'));});
  await inTx(async()=>{await rej(()=>direct({listing:randomUUID()}),code('23514'));});
  await inTx(async()=>{await rej(()=>direct({version:randomUUID()}),code('23514'));});
  await tx.query('BEGIN');await assert.rejects(direct(),code('55000'));await tx.query('ROLLBACK');
  await tx.query('BEGIN');await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[GATE]);await assert.rejects(direct(),code('25001'));await tx.query('ROLLBACK');
  await inTx(async()=>{
   await direct();
   const row=(await tx.query('SELECT signed_at FROM public.settlement_v11_shareholder_exceptions WHERE diagnostic_id=$1',[p.diagnosticId])).rows[0];
   assert.ok(row.signed_at.getFullYear()>=2026,'caller supplied time must not be stored');
   assert.equal(await audits('settlement.v11.shareholder_documentary_exception_recorded'),1);
  });
  assert.equal(Number((await owner.query("SELECT count(*) n FROM public.audit_logs WHERE action LIKE 'settlement.v11.shareholder_%' AND entity_id=$1",[f.listing_id])).rows[0].n),0,'rollback leaves no audit');
  // Concurrency path 1: signing holds the locks first, so a concurrent suspension cannot proceed.
  {
   const other=await owner.connect();
   try{
    await rr();await sign(owner_signer);
    await other.query('BEGIN');await other.query("SET LOCAL lock_timeout='300ms'");
    await assert.rejects(other.query("UPDATE public.users SET status='suspended' WHERE id=$1",[owner_signer]),code('55P03'));
    await other.query('ROLLBACK');await tx.query('ROLLBACK');
    // Concurrency path 2: a revocation committed first makes signing fail as not-current-owner.
    await other.query('BEGIN');await other.query("UPDATE public.user_roles SET revoked_at=now() WHERE user_id=$1",[owner_signer]);await other.query('COMMIT');
    await rr();await assert.rejects(sign(owner_signer),code('42501'));await tx.query('ROLLBACK');
    await owner.query("UPDATE public.user_roles SET revoked_at=NULL WHERE user_id=$1",[owner_signer]);
   }finally{await other.query('ROLLBACK').catch(()=>{});other.release();}
  }
  // A diagnostic already decided on the 208 general path is refused on this path.
  await inTx(async()=>{
   await tx.query('SET LOCAL session_replication_role=replica');
   const plan={diagnosticId:p.diagnosticId,candidateHash:cand,sourceHash:'a'.repeat(64),listingId:f.listing_id,listingVersionId:f.version_id,decision:'return_for_correction',financialApproval:false,postingAuthorized:false,sourceFrozen:false};
   await tx.query("INSERT INTO public.settlement_v11_financial_decisions(diagnostic_id,candidate_hash,listing_id,listing_version_id,source_hash,decided_by,decision,reason,plan,plan_hash) VALUES($1,$2,$3,$4,$5,$6,'return_for_correction','probe',$7::jsonb,encode(sha256(convert_to($7::jsonb::text,'UTF8')),'hex'))",[p.diagnosticId,cand,f.listing_id,f.version_id,'a'.repeat(64),approver,JSON.stringify(plan)]);
   await tx.query('SET LOCAL session_replication_role=origin');
   await rej(()=>prep(approver,'return_for_correction',null),code('23514'));
   await rej(()=>decide(approver,'return_for_correction',null),code('23514'));
  });
  // ACL: nothing executable by PUBLIC or the runtime trade role.
  const sigs=['v11_shareholder_settlement_approval_enabled()','v11_shareholder_settlement_distribution_plan(jsonb,uuid,uuid)','v11_shareholder_exception_digest(uuid,uuid,uuid,text,text,text,uuid,text)','v11_lock_current_owner(uuid)','sign_v11_shareholder_documentary_exception(uuid,uuid,text,text,text,text)','prepare_v11_shareholder_settlement_decision(uuid,uuid,text,text,text,text)','decide_v11_shareholder_settlement(uuid,uuid,text,text,text,text,text)','assert_v11_shareholder_decision_current(uuid)','guard_v11_shareholder_exception()','audit_v11_shareholder_exception()','guard_v11_shareholder_settlement_decision()'];
  for(const sg of sigs){
   const a=(await owner.query("SELECT prosecdef,has_function_privilege('shehnat_api_trade',oid,'EXECUTE') trade,has_function_privilege('public',oid,'EXECUTE') pub FROM pg_proc WHERE oid=('public.'||$1)::regprocedure",[sg])).rows[0];
   assert.deepEqual(a,{prosecdef:false,trade:false,pub:false},sg);
  }
  for(const t of ['settlement_v11_shareholder_exceptions','settlement_v11_shareholder_decisions']){
   const a=(await owner.query("SELECT relrowsecurity,has_table_privilege('shehnat_api_trade',oid,'SELECT,INSERT,UPDATE,DELETE') trade FROM pg_class WHERE oid=('public.'||$1)::regclass",[t])).rows[0];
   assert.deepEqual(a,{relrowsecurity:true,trade:false},t);
  }
  assert.equal((await owner.query("SELECT count(*)::int n FROM public.system_settings WHERE key=ANY($1::text[]) AND value='true'::jsonb",[[...gates,GATE]])).rows[0].n,0);
  assert.equal((await owner.query('SELECT count(*)::int n FROM public.settlement_v11_shareholder_exceptions')).rows[0].n,0);
  }
 }finally{await tx.query('ROLLBACK').catch(()=>{});tx.release();await runtime.end();await owner.end();}
});
