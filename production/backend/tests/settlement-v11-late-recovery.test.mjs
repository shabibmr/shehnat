import {test} from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';import {randomUUID} from 'node:crypto';
import {calculateLateRecoveryV11} from '../../financial-rules/calculator-v1.1.mjs';
const db=process.env.DATABASE_URL,restricted=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const id=n=>'00000000-0000-7000-8000-'+String(n).padStart(12,'0');
test('PostgreSQL late recovery exact original-weight allocation and verified receipt source boundary',{skip:!db||!restricted},async()=>{
 const owner=new Pool({connectionString:db}),runtime=new Pool({connectionString:restricted});
 try{
  const rows=[{id:id(1),source:'investor',party_id:id(11),amount_cents:'6000'},{id:id(2),source:'treasury',party_id:null,amount_cents:'4000'}];
  const sql='SELECT public.calculate_v11_late_recovery($1::jsonb,$2,$3,$4,$5,$6,$7) result';
  for(const [amount,bps,buyer,manager,principal,profit] of [['10001',null,null,null,null,null],['101',7500,id(11),id(12),'0','40'],['9007199254740993',null,null,null,null,null]]){
   const actual=(await owner.query(sql,[JSON.stringify(rows),amount,bps,buyer,manager,principal,profit])).rows[0].result;
   const ref=calculateLateRecoveryV11({originalSettlementId:'s',recoveryEvidenceId:'r',recoveryCents:amount,originalContributions:rows.map(r=>({id:r.id,source:r.source,partyId:r.party_id,capitalCents:r.amount_cents})),shareholderTerms:bps===null?{qualifying:false}:{qualifying:true,shareholderShareBps:String(bps),buyerPartyId:buyer,managerPartyId:manager},treasuryClassification:principal===null?undefined:{evidenceId:'e',recoveredPrincipalCents:principal,positiveProfitCents:profit}});
   for(const key of ['amount','allocations','treasuryPayout','treasuryProfit','shareholder','reserve','shareholderBeneficiaries','fee','managerShare','offsetApplied'])assert.deepEqual(actual[key],ref[key],key);
   assert.equal(actual.postingAuthorized,false);
  }
  await assert.rejects(owner.query(sql,[JSON.stringify(rows),'101',7500,id(11),id(12),'0','39']),/treasury classification mismatch/);
  await assert.rejects(runtime.query(sql,[JSON.stringify(rows),'1',null,null,null,null,null]),/permission denied/i);
  const source='SELECT public.v11_recovery_receipt_source($1) result';
  await assert.rejects(owner.query(source,[randomUUID()]),/verified recovery receipt required/);
  await assert.rejects(runtime.query(source,[randomUUID()]),/permission denied/i);
  await assert.rejects(runtime.query('SELECT * FROM public.settlement_v11_late_recovery_candidates'),/permission denied/i);
  await assert.rejects(owner.query('TRUNCATE public.settlement_v11_late_recovery_candidates'));
  const receipt=(await owner.query("SELECT r.id FROM public.shipment_sale_receipts r JOIN public.external_incoming_payment_claims c ON c.source_id=r.id AND c.source_kind='shipment_receipt' JOIN public.shipment_receipt_requests q ON q.posted_receipt_id=r.id ORDER BY r.id LIMIT 1")).rows[0];
  assert.ok(receipt,'actual confirmed receipt fixture');
  const evidence=(await owner.query(source,[receipt.id])).rows[0].result;
  assert.equal(evidence.receiptId,receipt.id);assert.notEqual(evidence.receiptMakerId,evidence.receiptCheckerId);
  assert.ok(evidence.journalId);assert.match(evidence.evidenceSha256,/^[0-9a-f]{64}$/);
 }finally{await runtime.end();await owner.end()}
});
