import {test} from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';
import {calculateV11} from '../../financial-rules/calculator-v1.1.mjs';
import {capturePreparationEvidence,captureV11AllocationCandidate,reviewV11AllocationCandidate} from '../dist/settlement-preparation-evidence.js';
const id=n=>'00000000-0000-7000-8000-'+String(n).padStart(12,'0');
const dbUrl=process.env.DATABASE_URL,restrictedUrl=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const c=(n,source,capital,partyId)=>({id:id(n),source,party_id:partyId,amount_cents:capital});
const keys=['state','capital','gross','fee','net','manager','pool','escrow','retained','distributable','allocations','treasuryProfit','treasuryPayout','participantPayout','shareholder','reserve','shareholderBeneficiaries','zeroDistribution','monetaryJournalRequired'];
test('PostgreSQL v1.1 allocation independently agrees with reference BigInt calculations',{skip:!dbUrl||!restrictedUrl},async()=>{
 const owner=new Pool({connectionString:dbUrl}),runtime=new Pool({connectionString:restrictedUrl});
 const rows=[c(1,'investor','6000',id(11)),c(2,'treasury','4000',null)];
 const cases=[
 [rows,'10050','9000','500','11050','600000',null,null,null],
 [rows,'10049','9000','0','11049','600000',null,null,null],
 [rows,'9001','9000','0','10001','600000',null,null,null],
 [[c(1,'investor','1',id(11)),c(2,'manager','1',id(12)),c(3,'treasury','1',null)],'0','2','0','1','600000',null,null,null],
 [rows,'0','10000','0','0','600000',null,null,null],
 [rows,'0','10000','1','0','600000',null,null,null],
 // SHS-03 boundaries: share 0 and 100 percent, and profits of a few cents (odd-cent buyer, same beneficiary).
 ...[['20',0],['20',10000],['1',7500],['3',7500],['7',7500],['107',7500],['107',1],['107',9999]].flatMap(([r,b])=>[
  [[c(1,'treasury','100',null)],r,'0','0',String(100+Number(r)),'950000',b,id(11),id(12)],
  [[c(1,'treasury','100',null)],r,'0','0',String(100+Number(r)),'950000',b,id(11),id(11)]]),
 [[c(1,'treasury','100',null)],'105','0','0','205','950000',7500,id(11),id(12)],
 [[c(1,'treasury','100',null)],'5','0','0','105','950000',7500,id(11),id(12)],
 [[c(1,'treasury','100',null)],'0','1','0','99','950000',7500,id(11),id(11)],
 [[c(1,'investor','9007199254740993',id(11)),c(2,'treasury','9007199254740995',null)],'10050','9000','500','18014398509483038','600000',null,null,null],
 ];
 const sql='SELECT public.calculate_settlement_v11_reference($1::jsonb,$2,$3,$4,$5,$6,$7,$8,$9) result';
 try{
 for(const [contributions,receipts,paid,unpaid,escrow,pct,bps,buyer,manager] of cases){
  const args=[JSON.stringify(contributions),receipts,paid,unpaid,escrow,pct,bps,buyer,manager];
  const actual=(await owner.query(sql,args)).rows[0].result;
  const expected=calculateV11({listingId:id(21),contributions:contributions.map(x=>({id:x.id,source:x.source,capitalCents:x.amount_cents,partyId:x.party_id})),receiptsCents:receipts,paidCostCents:paid,escrowCents:escrow,poolPctMillionths:pct,expenseLiabilities:unpaid==='0'?[]:[{id:id(31),listingId:id(21),approved:true,approvedCents:unpaid,paidCents:'0'}],shareholderTerms:bps===null?{qualifying:false}:{qualifying:true,shareholderShareBps:String(bps),buyerPartyId:buyer,managerPartyId:manager}});
  for(const k of keys)if(Object.hasOwn(expected,k))assert.deepEqual(actual[k],expected[k],k+' case '+JSON.stringify(args));
  assert.equal(actual.executionEnabled,false);assert.equal(actual.eligibleForApproval,false);
 }
 // Invariants for every shareholder case above, independent of the reference calculator.
 for(const [contributions,receipts,paid,unpaid,escrow,pct,bps,buyer,manager] of cases.filter(x=>x[6]!==null)){
  const r=(await owner.query(sql,[JSON.stringify(contributions),receipts,paid,unpaid,escrow,pct,bps,buyer,manager])).rows[0].result;
  const label=JSON.stringify([receipts,bps,buyer===manager]);
  const profit=BigInt(r.treasuryProfit),share=BigInt(r.shareholder),reserve=BigInt(r.reserve);
  const parts=r.shareholderBeneficiaries.map(x=>BigInt(x.amount));
  if(profit>0n){assert.equal(share,profit*BigInt(bps)/10000n,'floor share '+label);assert.equal(share+reserve,profit,'profit split '+label);}
  else assert.equal(share+reserve,0n,'no share without profit '+label);
  assert.equal(parts.reduce((n,x)=>n+x,0n),share,'beneficiaries sum '+label);
  assert.ok(parts.every(x=>x>0n),'no zero beneficiary '+label);
  assert.equal(new Set(r.shareholderBeneficiaries.map(x=>x.partyId)).size,r.shareholderBeneficiaries.length,'one row per beneficiary '+label);
  if(buyer!==manager&&share>0n){assert.equal(r.shareholderBeneficiaries[0].partyId,buyer,'buyer first '+label);if(parts.length===2){assert.ok(parts[0]-parts[1]===0n||parts[0]-parts[1]===1n,'odd cent to buyer '+label);}}
  assert.equal(BigInt(r.participantPayout)+BigInt(r.treasuryPayout)+share+reserve+BigInt(r.manager)+BigInt(r.fee),BigInt(r.distributable),'conservation '+label);
 }
 // SHS-03: exact positive Treasury profit, odd-cent buyer allocation,
 // principal protection, loss and same-beneficiary handling. Arithmetic only;
 // these fixtures do not establish genuine shareholder eligibility or posting.
 const shareholderRows=[c(1,'treasury','10000',null)];
 const check=async(receipts,paid,escrow,buyer,manager)=>(await owner.query(sql,[JSON.stringify(shareholderRows),receipts,paid,'0',escrow,'950000',7500,buyer,manager])).rows[0].result;
 const positive=await check('107','0','10107',id(11),id(12));
 assert.equal(positive.treasuryProfit,'101');
 assert.equal(positive.treasuryPayout,'10000');
 assert.equal(positive.shareholder,'75');
 assert.equal(positive.reserve,'26');
 assert.deepEqual(positive.shareholderBeneficiaries,[{partyId:id(11),amount:'38'},{partyId:id(12),amount:'37'}]);
 assert.equal(BigInt(positive.treasuryPayout)+BigInt(positive.shareholder)+BigInt(positive.reserve)+BigInt(positive.manager)+BigInt(positive.fee),BigInt(positive.distributable));
 const same=await check('107','0','10107',id(11),id(11));
 assert.deepEqual(same.shareholderBeneficiaries,[{partyId:id(11),amount:'75'}]);
 const loss=await check('0','101','9899',id(11),id(12));
 assert.equal(loss.treasuryProfit,'-101');assert.equal(loss.treasuryPayout,'9899');
 assert.equal(loss.shareholder,'0');assert.equal(loss.reserve,'0');assert.deepEqual(loss.shareholderBeneficiaries,[]);
 const args=[JSON.stringify([rows[0],rows[0]]),'0','0','0','12000','600000',null,null,null];
 await assert.rejects(owner.query(sql,args),/duplicate contribution/);
 await assert.rejects(runtime.query(sql,args),/permission denied/i);
 }finally{await runtime.end();await owner.end()}
});
test('PostgreSQL: immutable source-bound v1.1 candidate and independent typed examination never authorize posting',{skip:!dbUrl||!restrictedUrl},async()=>{
 const owner=new Pool({connectionString:dbUrl}),runtime=new Pool({connectionString:restrictedUrl});
 try{
 const f=(await owner.query(`SELECT o.listing_id FROM public.expense_overrun_requests o JOIN public.shipment_expenses e ON e.id=o.expense_id
 WHERE o.status='executed' AND e.status='approved' AND e.description IN ('Race overrun A','Race overrun B') LIMIT 1`)).rows[0];
 assert.ok(f,'actual approved unpaid overrun fixture');
 const maker=(await owner.query("SELECT id FROM public.users WHERE (public.overrun_staff_capabilities(id)->>'operations')::boolean AND (public.overrun_staff_capabilities(id)->>'finance')::boolean ORDER BY id LIMIT 1")).rows[0].id;
 const reviewer=(await owner.query("SELECT id FROM public.users WHERE id<>$1 AND (public.overrun_staff_capabilities(id)->>'finance')::boolean ORDER BY id LIMIT 1",[maker])).rows[0].id;
 const count=async()=> (await owner.query("SELECT (SELECT count(*) FROM public.ledger_transactions)::text journals,(SELECT count(*) FROM public.settlements)::text settlements")).rows[0];
 const before=await count(),prior=(await owner.query('SELECT coalesce(max(revision),0)::int n FROM public.settlement_diagnostic_revisions WHERE listing_id=$1',[f.listing_id])).rows[0].n;
 const p=await capturePreparationEvidence(owner,maker,f.listing_id,prior);
 const candidate=await captureV11AllocationCandidate(owner,maker,p.diagnosticId,p.evidenceHash,p.liabilityHash);
 assert.equal(candidate.candidate.referencePolicy,'SHEHNAT-FBR-001-v1.1');
 assert.equal(candidate.candidate.retentionEnforced,false);assert.equal(candidate.eligibleForApproval,false);
 assert.ok(candidate.candidate.blockers.includes('v11_rule_activation_and_active_listing_transition_not_authorized'));
 assert.equal(candidate.candidate.calculation.retained,'110000');
 assert.equal(candidate.candidate.calculation.distributable,'0');assert.equal(candidate.candidate.calculation.monetaryJournalRequired,false);
 assert.deepEqual(await captureV11AllocationCandidate(owner,maker,p.diagnosticId,p.evidenceHash,p.liabilityHash),candidate);
 await assert.rejects(captureV11AllocationCandidate(owner,maker,p.diagnosticId,p.evidenceHash,'0'.repeat(64)),/candidate evidence mismatch/);
 await assert.rejects(reviewV11AllocationCandidate(owner,maker,p.diagnosticId,candidate.candidateHash,'calculation_checked','Self review'),/independent reviewer/);
 const review=await reviewV11AllocationCandidate(owner,reviewer,p.diagnosticId,candidate.candidateHash,'calculation_checked','Checked arithmetic only');
 assert.equal(review.financialApproval,false);assert.equal(review.executionEnabled,false);
 assert.deepEqual(await reviewV11AllocationCandidate(owner,reviewer,p.diagnosticId,candidate.candidateHash,'calculation_checked','Checked arithmetic only'),review);
 await assert.rejects(reviewV11AllocationCandidate(owner,reviewer,p.diagnosticId,candidate.candidateHash,'return_for_correction','Different decision'),/already reviewed/);
 await assert.rejects(runtime.query('SELECT * FROM public.settlement_v11_allocation_candidates LIMIT 1'),/permission denied/i);
 await assert.rejects(runtime.query('SELECT public.capture_settlement_v11_candidate($1,$2,$3,$4)',[maker,p.diagnosticId,p.evidenceHash,p.liabilityHash]),/permission denied/i);
 await assert.rejects(owner.query('UPDATE public.settlement_v11_allocation_candidates SET candidate=candidate WHERE diagnostic_id=$1',[p.diagnosticId]));
 await assert.rejects(owner.query('DELETE FROM public.settlement_v11_candidate_reviews WHERE diagnostic_id=$1',[p.diagnosticId]));
 await capturePreparationEvidence(owner,maker,f.listing_id,prior+1);
 await assert.rejects(reviewV11AllocationCandidate(owner,reviewer,p.diagnosticId,candidate.candidateHash,'calculation_checked','Checked arithmetic only'),/stale liability or preparation/);
 assert.deepEqual(await count(),before);
 }finally{await runtime.end();await owner.end()}
});
