import {test} from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';import {randomUUID} from 'node:crypto';
import {planSettlementCorrectionV11} from '../../financial-rules/calculator-v1.1.mjs';
const db=process.env.DATABASE_URL,restricted=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
test('PostgreSQL v1.1 correction exact cents and restricted nonfinancial persistence boundary',{skip:!db||!restricted},async()=>{
 const owner=new Pool({connectionString:db}),runtime=new Pool({connectionString:restricted});
 try{
  const query='SELECT public.settlement_correction_v11_amounts($1,$2) result';
  for(const [original,corrected] of [['9007199254740993','9007199254740990'],['1','9223372036854775807'],['9223372036854775807','0'],['1','1']]){
   const actual=(await owner.query(query,[original,corrected])).rows[0].result;
   const reference=planSettlementCorrectionV11({originalSettlementId:'settlement',beneficiaryPartyId:'party',adjustmentId:'adjustment',
    originalPayoutCents:original,correctedPayoutCents:corrected,spendableWalletCents:'0',confirmedRecoveredCents:'0',
    review:{makerId:'maker',reviewerId:'reviewer',approvalId:'review',versionId:'version'}});
   assert.equal(actual.proposedRecoverableCents,reference.recoverable);assert.equal(actual.additionalCreditCents,reference.additionalCredit);
   assert.equal(actual.automaticWalletDebitCents,'0');assert.equal(actual.offsetApplied,false);
  }
  await assert.rejects(owner.query(query,['-1','0']),/invalid correction amounts/);
  await assert.rejects(runtime.query(query,['1','0']),/permission denied/i);
  for(const table of ['settlement_v11_correction_candidates','settlement_v11_correction_reviews']){
   await assert.rejects(runtime.query('SELECT * FROM public.'+table+' LIMIT 1'),/permission denied/i);
   await assert.rejects(runtime.query('DELETE FROM public.'+table),/permission denied/i);
  }
  const capture='SELECT public.capture_settlement_v11_correction($1,$2,$3,$4,$5,$6,$7)';
  const review='SELECT public.review_settlement_v11_correction($1,$2,$3,$4,$5)';
  const args=[randomUUID(),randomUUID(),randomUUID(),randomUUID(),'0','a'.repeat(64),'Synthetic'];
  await assert.rejects(runtime.query(capture,args),/permission denied/i);
  await assert.rejects(runtime.query(review,[args[0],args[1],args[5],'evidence_examined','Synthetic']),/permission denied/i);
  await assert.rejects(runtime.query('SELECT public.settlement_correction_v11_source($1,$2)',[args[2],args[3]]),/permission denied/i);
  const tx=await owner.connect();
  try{
   await tx.query('BEGIN');
   const f=(await tx.query(`SELECT l.id,l.approved_version_id,l.manager_party_id,
    (SELECT id FROM public.users WHERE (public.overrun_staff_capabilities(id)->>'operations')::boolean ORDER BY id LIMIT 1) maker
    FROM public.listings l WHERE l.approved_version_id IS NOT NULL AND l.manager_party_id IS NOT NULL ORDER BY l.id LIMIT 1`)).rows[0];
   assert.ok(f?.maker);
   await tx.query('INSERT INTO public.settlements(listing_id,listing_version_id,created_by) VALUES($1,$2,$3) ON CONFLICT(listing_id) DO NOTHING',[f.id,f.approved_version_id,f.maker]);
   const s=(await tx.query('SELECT id,status FROM public.settlements WHERE listing_id=$1',[f.id])).rows[0];
   assert.equal(s.status,'draft');
   await assert.rejects(tx.query(capture,[f.maker,randomUUID(),s.id,f.manager_party_id,'0','a'.repeat(64),'Synthetic draft denial']),/original posted settlement required/);
  }finally{await tx.query('ROLLBACK');tx.release()}
  assert.equal((await owner.query('SELECT count(*)::text n FROM public.settlement_v11_correction_candidates')).rows[0].n,'0');
 }finally{await runtime.end();await owner.end()}
});
