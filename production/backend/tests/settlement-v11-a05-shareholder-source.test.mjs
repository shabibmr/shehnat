import {test} from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {readFile} from 'node:fs/promises';
import {randomUUID} from 'node:crypto';
import {recoverShareholderWaiverFunding} from '../dist/financial-command-recovery.js';
import {verifyShareholderDistributionDestinations} from '../dist/shareholder-distribution-destinations.js';
import {capturePreparationEvidence,reviewPreparationEvidence,captureV11AllocationCandidate,reviewV11AllocationCandidate} from '../dist/settlement-preparation-evidence.js';

const db=process.env.DATABASE_URL,restricted=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const id=n=>'00000000-0000-7000-8000-'+String(n).padStart(12,'0');
test('A05 waiver outcome operator lookup rejects ambiguous and conflicting evidence',async()=>{
 const intent={actorId:id(1),requestId:id(2),listingId:id(3),listingVersionId:id(4),amountCents:'20000'};
 const row={contribution_id:id(5),journal_id:id(6),approval_request_id:id(7),rule_version_id:id(8),terms_hash:'a'.repeat(64),rule_parameters_hash:'b'.repeat(64),evidence_matches:true};
 const mock=rows=>({async query(sql,args){assert.match(sql,/^SELECT/);assert.doesNotMatch(sql,/FOR UPDATE|INSERT INTO|UPDATE public/);assert.match(sql,/waiver_stand_in/);assert.match(sql,/treasury.manage/);assert.deepEqual(args,Object.values(intent));return {rows}}});
 const found=await recoverShareholderWaiverFunding(mock([row]),intent);
 assert.equal(found.state,'recorded');assert.equal(found.executionAuthorized,false);assert.equal(found.receipt.approvalRequestId,id(7));
 assert.deepEqual(await recoverShareholderWaiverFunding(mock([]),intent),{state:'unresolved',receipt:null,executionAuthorized:false});
 for(const rows of [[row,row],[{...row,evidence_matches:false}],[{...row,terms_hash:null}]])await assert.rejects(recoverShareholderWaiverFunding(mock(rows),intent),/evidence conflict/);
 await assert.rejects(recoverShareholderWaiverFunding(mock([]),{...intent,amountCents:'01'}),/invalid treasury intent/);
});

test('A05 typed distribution destinations reject inconsistent candidates without a database',async()=>{
 const buyer=id(11),manager=id(12),other=id(13);
 const calc={state:'calculated',zeroDistribution:false,distributable:'910',manager:'100',fee:'10',treasuryPayout:'700',shareholder:'75',reserve:'25',
  allocations:[{id:id(21),source:'treasury',partyId:null,payout:'700'}],shareholderBeneficiaries:[{partyId:buyer,amount:'38'},{partyId:manager,amount:'37'}]};
 const wallet=p=>({id:id(100+Number(p.slice(-2))),code:'wallet:'+p,kind:'wallet',party_id:p,listing_id:null,currency_code:'USD',party_status:'active'});
 const platform=(kind,code)=>({id:id(200+code.length),code,kind,party_id:null,listing_id:null,currency_code:'USD',party_status:null});
 const accounts=[wallet(buyer),wallet(manager),platform('treasury','platform:treasury'),platform('reserve','platform:reserve'),platform('revenue','platform:revenue')];
 const pool=(change={},rows=accounts)=>({async query(sql){
  assert.match(sql,/^\s*SELECT/);assert.doesNotMatch(sql,/FOR UPDATE|INSERT INTO|UPDATE public|DELETE/);
  if(/settlement_v11_allocation_candidates/.test(sql))return {rows:[{candidate_hash:'a'.repeat(64),manager_party_id:manager,candidate:{executionEnabled:false,eligibleForApproval:false,shareholderShareBps:7500,buyerPartyId:buyer,managerShareholderPartyId:manager,calculation:{...calc,...change}}}]};
  return {rows};
 }});
 const good=await verifyShareholderDistributionDestinations(pool(),id(1));
 assert.equal(good.state,'verified');assert.equal(good.distribution.totalCents,'910');assert.equal(good.executionAuthorized,false);
 await assert.rejects(verifyShareholderDistributionDestinations(pool({shareholderBeneficiaries:[{partyId:other,amount:'75'}]}),id(1)),/beneficiary/);
 await assert.rejects(verifyShareholderDistributionDestinations(pool({shareholderBeneficiaries:[{partyId:buyer,amount:'38'},{partyId:buyer,amount:'37'}]}),id(1)),/beneficiary/);
 await assert.rejects(verifyShareholderDistributionDestinations(pool({shareholderBeneficiaries:[{partyId:buyer,amount:'40'},{partyId:manager,amount:'37'}]}),id(1)),/beneficiary total/);
 await assert.rejects(verifyShareholderDistributionDestinations(pool({distributable:'911'}),id(1)),/conservation/);
 await assert.rejects(verifyShareholderDistributionDestinations(pool({zeroDistribution:true}),id(1)),/candidate/);
 await assert.rejects(verifyShareholderDistributionDestinations(pool({reserve:'-1'}),id(1)),/reserve/);
 await assert.rejects(verifyShareholderDistributionDestinations(pool({},accounts.filter(a=>a.party_id!==manager)),id(1)),/wallet missing/);
 await assert.rejects(verifyShareholderDistributionDestinations(pool({},[...accounts,wallet(buyer)]),id(1)),/wallet/);
 await assert.rejects(verifyShareholderDistributionDestinations(pool({},accounts.map(a=>a.kind==='reserve'?{...a,currency_code:'EUR'}:a)),id(1)),/currency/);
 await assert.rejects(verifyShareholderDistributionDestinations(pool({},accounts.filter(a=>a.kind!=='revenue')),id(1)),/platform account/);
});

test('A05 genuine shareholder waiver funding, original weights and blocked v1.1 settlement candidate',{skip:!db||!restricted},async()=>{
 for(const url of [db,restricted]){const address=new URL(url);assert.ok(['localhost','127.0.0.1','[::1]'].includes(address.hostname));assert.ok(['/shehnat_ci','/adm006_validation'].includes(address.pathname));}
 const owner=new Pool({connectionString:db}),runtime=new Pool({connectionString:restricted}),tx=await owner.connect();
 const gates=['finance.shareholder_funding_enabled','finance.internal_funding_enabled','finance.treasury_funding_enabled','trade.shipment_execution_enabled','finance.sale_receipts_enabled','finance.v11_general_settlement_approval_enabled'];
 const count=async()=>(await owner.query("SELECT (SELECT count(*) FROM public.ledger_transactions)::text journals,(SELECT count(*) FROM public.settlements)::text settlements,(SELECT count(*) FROM public.settlement_v11_execution_receipts)::text receipts,(SELECT count(*) FROM public.outbox_events)::text outbox,(SELECT count(*) FROM public.audit_logs)::text audit")).rows[0];
 try{
  const template=await readFile(new URL('./fixtures/restricted-waiver.sql',import.meta.url),'utf8');
  const anchor="'{\"shareholderShareBps\":7500,\"waiverStandInBps\":2000}','test','approved'";
  assert.equal(template.split(anchor).length,2);
  // New synthetic rule is pinned before approval; never repin historical listings.
  for(const [separateBuyer,overdue] of [[false,false],[true,false],[true,true]]){
  const table=overdue?'ci_a05_shareholder_overdue':separateBuyer?'ci_a05_shareholder_distinct':'ci_a05_shareholder_source';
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
  let overdueSource=null;
  if(overdue){
   // Same disposable elapsed-time simulation as database/tests/treasury_race_fixture.sql.
   const previous=(await tx.query("SELECT value FROM public.system_settings WHERE key='funding.overdue_days'")).rows[0].value;
   await tx.query("ALTER TABLE public.listings DISABLE TRIGGER guard_listing");
   await tx.query("UPDATE public.listings SET live_at=now()-interval '5 days' WHERE id=$1",[f.listing_id]);
   await tx.query("ALTER TABLE public.listings ENABLE TRIGGER guard_listing");
   await tx.query("UPDATE public.system_settings SET value='5'::jsonb WHERE key='funding.overdue_days'");
   await tx.query("UPDATE public.approval_workflows SET status='published',published_at=now() WHERE code='treasury_funding' AND status='draft'");
   const proposed=(await tx.query("SELECT public.treasury_propose_overdue($1,$2,5000,'Disposable overdue shareholder funding') result",[f.maker_id,f.listing_id])).rows[0].result;
   const approvalVersion=(await tx.query("SELECT version FROM public.approval_requests WHERE id=$1",[proposed.approvalRequestId])).rows[0].version;
   const approved=(await tx.query("SELECT public.treasury_review_request($1,$2,$3,'approve',NULL,NULL) result",[f.checker_id,proposed.id,approvalVersion])).rows[0].result;
   assert.equal(approved.status,'approved');
   const treasury=(await tx.query("SELECT id FROM public.ledger_accounts WHERE code='platform:treasury'")).rows[0].id;
   await tx.query("SELECT public.ledger_post('synthetic_test_credit',$1,$2::jsonb)",['a05-overdue-cash:'+randomUUID(),JSON.stringify([{account_id:accounts.external,amount_cents:'-5000'},{account_id:treasury,amount_cents:'5000'}])]);
   const executed=(await tx.query("SELECT public.execute_overdue_treasury($1,$2) result",[proposed.id,f.checker_id])).rows[0].result;
   assert.equal(executed.replayed,false);
   overdueSource={requestId:proposed.id,type:'overdue_fill',contributionId:executed.contributionId,journalId:executed.journalId,amountCents:'5000',actorId:f.checker_id};
   await tx.query("UPDATE public.system_settings SET value=$1::jsonb WHERE key='funding.overdue_days'",[JSON.stringify(previous)]);
  }
  const shipment=(await tx.query('SELECT id FROM public.shipments WHERE listing_version_id=$1',[f.version_id])).rows[0].id;
  const run=async(actor,step,version,action)=>(await tx.query("SELECT public.shipment_execute($1,$2,$3,$4,$5,'[]') result",[actor,shipment,step,version,action])).rows[0].result;
  let current={version:1}; // The last funding opened the shipment (migration 256).
  const steps=(await tx.query('SELECT id,verification_required FROM public.shipment_steps WHERE shipment_id=$1 ORDER BY sequence_no',[shipment])).rows;
  assert.equal(steps.length,5);
  current=await run(f.manager_user,steps[0].id,current.version,'start');
  current=await run(f.manager_user,steps[0].id,current.version,'complete');
  if(steps[0].verification_required)current=await run(f.checker_id,steps[0].id,current.version,'verify');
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
  const funding=(await owner.query("SELECT id FROM public.funding_requests WHERE listing_id=$1 AND request_type='waiver_stand_in' AND status='executed'",[f.listing_id])).rows[0];assert.ok(funding);
  const intent={actorId:f.checker_id,requestId:funding.id,listingId:f.listing_id,listingVersionId:f.version_id,amountCents:'20000'};
  const before=await count(),found=await recoverShareholderWaiverFunding(owner,intent);
  assert.equal(found.state,'recorded');assert.equal(found.receipt.approvalRequestId,f.request_id);assert.equal(found.executionAuthorized,false);
  assert.deepEqual(await recoverShareholderWaiverFunding(owner,intent),found);
  assert.deepEqual(await recoverShareholderWaiverFunding(owner,{...intent,actorId:f.maker_id}),{state:'unresolved',receipt:null,executionAuthorized:false});
  await assert.rejects(recoverShareholderWaiverFunding(owner,{...intent,amountCents:'20001'}),/evidence conflict/);
  await assert.rejects(recoverShareholderWaiverFunding(owner,{...intent,listingVersionId:randomUUID()}),/evidence conflict/);
  await assert.rejects(recoverShareholderWaiverFunding(runtime,intent),/permission denied/i);
  assert.deepEqual(await count(),before);
  const p=await capturePreparationEvidence(owner,f.maker_id,f.listing_id,0);
  assert.ok(p.blockers.includes('shareholder_policy_unresolved'));
  await reviewPreparationEvidence(owner,f.checker_id,p.diagnosticId,p.evidenceHash,'examined','Disposable independent source review');
  const c=await captureV11AllocationCandidate(owner,f.maker_id,p.diagnosticId,p.evidenceHash,p.liabilityHash);
  await reviewV11AllocationCandidate(owner,f.checker_id,p.diagnosticId,c.candidateHash,'calculation_checked','Disposable independent calculation review');
  const candidate=c.candidate,calc=candidate.calculation;
  // SHS-03: typed distribution with verified persisted destinations. Read-only, nonfinancial.
  {
   const dest=await verifyShareholderDistributionDestinations(owner,p.diagnosticId);
   assert.equal(dest.state,'verified');assert.equal(dest.executionAuthorized,false);
   const d=dest.distribution;
   assert.equal(d.totalCents,calc.distributable);assert.equal(d.candidateHash,c.candidateHash);
   assert.match(d.destinationDigest,/^[0-9a-f]{64}$/);
   assert.deepEqual(await verifyShareholderDistributionDestinations(owner,p.diagnosticId),dest);
   const walletOf=async party=>(await owner.query("SELECT id,code FROM public.ledger_accounts WHERE kind='wallet' AND party_id=$1",[party])).rows[0];
   assert.deepEqual(d.lines.filter(x=>x.kind==='shareholder_share').map(x=>({partyId:x.partyId,amount:x.amountCents})),calc.shareholderBeneficiaries);
   for(const line of d.lines.filter(x=>x.partyId)){const w=await walletOf(line.partyId);assert.equal(line.accountId,w.id);assert.equal(line.accountCode,w.code);}
   const reserveLine=d.lines.find(x=>x.kind==='reserve');
   assert.equal(reserveLine.amountCents,calc.reserve);assert.equal(reserveLine.accountCode,'platform:reserve');
   assert.equal(d.lines.find(x=>x.kind==='treasury_payout').accountCode,'platform:treasury');
   assert.equal(d.lines.reduce((n,x)=>n+BigInt(x.amountCents),0n),BigInt(calc.distributable));
   assert.deepEqual(await verifyShareholderDistributionDestinations(owner,randomUUID()),{state:'unresolved',distribution:null,executionAuthorized:false});
   await assert.rejects(verifyShareholderDistributionDestinations(owner,'not-a-uuid'),/invalid diagnostic/);
   await assert.rejects(verifyShareholderDistributionDestinations(runtime,p.diagnosticId),/permission denied/i);
   const beneficiary=d.lines.find(x=>x.kind==='shareholder_share').partyId;
   const destinationTampers=[
    ['beneficiary wallet missing',"DELETE FROM public.ledger_accounts WHERE kind='wallet' AND party_id=$1",[beneficiary],/wallet missing/],
    ['reserve account missing',"DELETE FROM public.ledger_accounts WHERE kind='reserve'",[],/platform account/],
    ['treasury account renamed',"UPDATE public.ledger_accounts SET code='platform:other' WHERE kind='treasury'",[],/platform account/],
    ['revenue account renamed',"UPDATE public.ledger_accounts SET code='platform:other' WHERE kind='revenue'",[],/platform account/],
   ];
   for(const [name,sql,args,pattern] of destinationTampers){
    await tx.query('BEGIN');
    try {
     await tx.query('SET LOCAL session_replication_role=replica');
     await tx.query(sql,args);
     await assert.rejects(verifyShareholderDistributionDestinations(tx,p.diagnosticId),pattern,'destination tamper must be rejected: '+name);
    } finally {await tx.query('ROLLBACK');}
    assert.deepEqual(await verifyShareholderDistributionDestinations(owner,p.diagnosticId),dest,'rollback restored destinations: '+name);
   }
  }
  const readSource=async pool=>(await pool.query('SELECT public.v11_shareholder_settlement_source($1) result',[p.diagnosticId])).rows[0].result;
  const source=await readSource(owner);
  assert.equal(source.approvalRequestId,f.request_id);
  assert.equal(source.buyerPartyId,buyerParty);
  assert.equal(source.capitalCents,'100000');assert.equal(source.treasuryCapitalCents,overdue?'25000':'20000');
  assert.equal(source.fundingSources.length,overdue?2:1);
  if(overdue)assert.deepEqual(source.fundingSources.find(x=>x.type==='overdue_fill'),overdueSource);
  assert.deepEqual(source.fundingSources.find(x=>x.type==='waiver_stand_in'),{requestId:funding.id,type:'waiver_stand_in',contributionId:found.receipt.contributionId,journalId:found.receipt.journalId,amountCents:'20000',actorId:f.checker_id});
  assert.equal(source.executionEnabled,false);assert.equal(source.eligibleForApproval,false);
  assert.ok(source.blockers.includes('related_party_and_sharia_documentary_verification_pending'));
  assert.match(source.sourceDigest,/^[0-9a-f]{64}$/);
  assert.equal((await owner.query("SELECT encode(sha256(convert_to(($1::jsonb-'sourceDigest')::text,'UTF8')),'hex') digest",[JSON.stringify(source)])).rows[0].digest,source.sourceDigest);
  assert.deepEqual(await readSource(owner),source);
  await assert.rejects(readSource(runtime),/permission denied/i);
  await assert.rejects(owner.query('SELECT public.v11_shareholder_settlement_source(NULL)'),e=>e.code==='22023');
  await assert.rejects(owner.query('SELECT public.v11_shareholder_settlement_source($1)',[randomUUID()]),e=>e.code==='P0002');
  const acl=(await owner.query("SELECT prosecdef,provolatile,proconfig,has_function_privilege('shehnat_api_trade',oid,'EXECUTE') trade FROM pg_proc WHERE oid='public.v11_shareholder_settlement_source(uuid)'::regprocedure")).rows[0];
  assert.equal(acl.prosecdef,false);assert.equal(acl.provolatile,'s');assert.equal(acl.trade,false);
  assert.deepEqual(acl.proconfig,['search_path=pg_catalog, public, pg_temp']);
  const publicAcl=(await owner.query("SELECT EXISTS(SELECT 1 FROM pg_proc p CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a WHERE p.oid='public.v11_shareholder_settlement_source(uuid)'::regprocedure AND a.grantee=0 AND a.privilege_type='EXECUTE') allowed")).rows[0];
  assert.equal(publicAcl.allowed,false);
  // Actual inverse of the posted waiver journal, inside a disposable rollback only.
  // A generic reversal must never remain a valid original contribution source.
  await tx.query('BEGIN');
  try {
   const inverse=(await tx.query("SELECT jsonb_agg(jsonb_build_object('account_id',account_id,'amount_cents',(-amount_cents)::text) ORDER BY account_id) lines FROM public.ledger_entries WHERE transaction_id=$1",[found.receipt.journalId])).rows[0].lines;
   assert.equal(inverse.length,2);
   await tx.query("SELECT public.ledger_post('generic_reversal',$1,$2::jsonb,$3,NULL,$4,$5)",['a05-waiver-inverse:'+randomUUID(),JSON.stringify(inverse),funding.id,f.checker_id,found.receipt.journalId]);
   await assert.rejects(readSource(tx),e=>['40001','23514'].includes(e.code));
  } finally {await tx.query('ROLLBACK');}
  assert.deepEqual(await readSource(owner),source);
  // SHS-01: the pinned manager-shareholder classification must match the candidate.
  // Disposable tamper of the immutable approval row, rolled back; never committed.
  await tx.query('BEGIN');
  try {
   await tx.query('ALTER TABLE public.listing_shareholder_approvals DISABLE TRIGGER immutable_shareholder_approval');
   await tx.query('UPDATE public.listing_shareholder_approvals SET manager_shareholder=NOT manager_shareholder WHERE listing_version_id=$1',[f.version_id]);
   await assert.rejects(readSource(tx),e=>['40001','23514'].includes(e.code));
  } finally {await tx.query('ROLLBACK');}
  assert.deepEqual(await readSource(owner),source);
  // SHS-02: every Treasury provenance and journal condition must reject tampering.
  // Disposable rollback-only edits under replica role (triggers skipped); never committed.
  {
   const waiverContribution=found.receipt.contributionId,waiverJournal=found.receipt.journalId;
   const tampers=[
    ['waiver request not executed',"UPDATE public.funding_requests SET status='approved' WHERE id=$1",[funding.id]],
    ['waiver amount differs from contribution',"UPDATE public.funding_requests SET amount_cents=amount_cents+1 WHERE id=$1",[funding.id]],
    ['waiver journal kind changed',"UPDATE public.ledger_transactions SET kind='generic_x' WHERE id=$1",[waiverJournal]],
    ['waiver journal not posted (building)',"UPDATE public.ledger_transactions SET status='building',posted_at=NULL WHERE id=$1",[waiverJournal]],
    ['waiver journal escrow leg differs',"UPDATE public.ledger_entries SET amount_cents=amount_cents+1 WHERE transaction_id=$1 AND amount_cents>0",[waiverJournal]],
    ['waiver journal extra leg',"INSERT INTO public.ledger_entries(transaction_id,account_id,amount_cents) SELECT $1,id,1 FROM public.ledger_accounts WHERE id NOT IN(SELECT account_id FROM public.ledger_entries WHERE transaction_id=$1) LIMIT 1",[waiverJournal]],
    ['waiver contribution refunded',"INSERT INTO public.contribution_refunds(contribution_id,listing_id,amount_cents,ledger_transaction_id,reason,created_by) SELECT id,listing_id,1,ledger_transaction_id,'probe',created_by FROM public.contributions WHERE id=$1",[waiverContribution]],
    ['waiver audit missing',"DELETE FROM public.audit_logs WHERE action='listing.waiver_funded' AND entity_id=$1",[waiverContribution]],
    ['waiver requester equals contributor',"UPDATE public.funding_requests SET requested_by=(SELECT created_by FROM public.contributions WHERE id=$2) WHERE id=$1",[funding.id,waiverContribution]],
    ...(overdue?[
     ['overdue approval by requester',"UPDATE public.approval_actions SET actor_id=(SELECT requested_by FROM public.funding_requests WHERE id=$1) WHERE request_id=(SELECT approval_request_id FROM public.funding_requests WHERE id=$1) AND action='approve'",[overdueSource.requestId]],
     ['overdue approval rejected',"UPDATE public.approval_requests SET status='rejected' WHERE id=(SELECT approval_request_id FROM public.funding_requests WHERE id=$1)",[overdueSource.requestId]],
     ['overdue execute audit missing',"DELETE FROM public.audit_logs WHERE action='treasury.execute' AND entity_id=$1",[overdueSource.requestId]],
     ['overdue journal kind changed',"UPDATE public.ledger_transactions SET kind='generic_x' WHERE id=$1",[overdueSource.journalId]],
     ['overdue amount differs',"UPDATE public.funding_requests SET amount_cents=amount_cents+1 WHERE id=$1",[overdueSource.requestId]],
    ]:[])];
   for(const [name,sql,args] of tampers){
    await tx.query('BEGIN');
    try {
     await tx.query('SET LOCAL session_replication_role=replica');
     await tx.query(sql,args);
     await assert.rejects(readSource(tx),e=>['40001','23514'].includes(e.code),'tamper must be rejected: '+name);
    } finally {await tx.query('ROLLBACK');}
    assert.deepEqual(await readSource(owner),source,'rollback restored source: '+name);
   }
  }

  assert.equal(candidate.financialRuleVersionId,found.receipt.ruleVersionId);assert.equal(candidate.termsHash,found.receipt.termsHash);
  assert.equal(candidate.ruleParametersHash,found.receipt.ruleParametersHash);
  assert.equal(candidate.shareholderShareBps,7500);
  assert.equal(candidate.buyerPartyId,buyerParty);assert.equal(candidate.managerShareholderPartyId,f.manager_party);
  assert.equal(calc.capital,'100000');assert.equal(calc.treasuryPayout,overdue?'25000':'20000');
  if(!overdue){assert.equal(calc.treasuryProfit,'15444');
  assert.equal(calc.shareholder,'11583');assert.equal(calc.reserve,'3861');
  assert.deepEqual(calc.shareholderBeneficiaries,separateBuyer?[{partyId:buyerParty,amount:'5792'},{partyId:f.manager_party,amount:'5791'}]:[{partyId:f.manager_party,amount:'11583'}]);}
  else {assert.equal(calc.allocations.find(x=>x.id===overdueSource.contributionId).capital,'5000');assert.equal(BigInt(calc.shareholder),BigInt(calc.treasuryProfit)*7500n/10000n);}
  assert.equal(BigInt(calc.shareholder)+BigInt(calc.reserve),BigInt(calc.treasuryProfit));
  assert.equal(BigInt(calc.participantPayout)+BigInt(calc.treasuryPayout)+BigInt(calc.shareholder)+BigInt(calc.reserve)+BigInt(calc.manager)+BigInt(calc.fee),BigInt(calc.distributable));
  // Historical pinned classification must not be silently recomputed from
  // current roles; this does not grant present eligibility or posting rights.
  await tx.query('BEGIN');
  const version=(await tx.query("SELECT version FROM public.party_roles WHERE party_id=$1 AND role_code='shareholder'",[buyerParty])).rows[0].version;
  await tx.query("SELECT public.owner_set_shareholder($1,$2,$3,false,'Disposable role change after approval')",[f.maker_id,buyerParty,version]);
  assert.deepEqual((await tx.query('SELECT public.build_settlement_v11_candidate($1) result',[p.diagnosticId])).rows[0].result,candidate);
  assert.deepEqual(await recoverShareholderWaiverFunding(tx,intent),found);
  assert.deepEqual(await readSource(tx),source);
  await tx.query('ROLLBACK');
  // Current staff authorization still governs recovery of the historic receipt.
  await tx.query('BEGIN');
  await tx.query("UPDATE public.users SET status='suspended' WHERE id=$1",[f.checker_id]);
  assert.deepEqual(await recoverShareholderWaiverFunding(tx,intent),{state:'unresolved',receipt:null,executionAuthorized:false});
  await tx.query('ROLLBACK');
  assert.deepEqual(await recoverShareholderWaiverFunding(owner,intent),found);
  assert.equal(calc.allocations.find(a=>a.id===found.receipt.contributionId).capital,'20000');
  assert.equal(calc.allocations.filter(a=>a.source==='investor').reduce((n,a)=>n+BigInt(a.capital),0n),overdue?75000n:80000n);
  assert.ok(candidate.blockers.includes('related_party_and_sharia_documentary_verification_pending'));
  assert.equal(candidate.eligibleForApproval,false);assert.equal(candidate.executionEnabled,false);
  await tx.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
  await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key=$1",[gates.at(-1)]);
  await assert.rejects(tx.query("SELECT public.decide_v11_general_settlement($1,$2,$3,'approve_settlement','Shareholder case must remain blocked')",[f.checker_id,p.diagnosticId,c.candidateHash]),/specialized case pending/);
  await tx.query('ROLLBACK');
  const after=await count();for(const key of ['journals','settlements','receipts','outbox'])assert.equal(after[key],before[key]);
  assert.equal((await owner.query("SELECT count(*)::int n FROM public.system_settings WHERE key=ANY($1::text[]) AND value='true'::jsonb",[gates])).rows[0].n,0);
  }
 }finally{await tx.query('ROLLBACK').catch(()=>{});tx.release();await runtime.end();await owner.end();}
});
