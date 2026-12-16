import {test} from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';
import {capturePreparationEvidence} from '../dist/settlement-preparation-evidence.js';
test('PostgreSQL: actual approved unpaid expense and paid journal produce immutable listing liability evidence',{skip:!process.env.DATABASE_URL||!process.env.RESTRICTED_ONBOARDING_DATABASE_URL},async()=>{
 const owner=new Pool({connectionString:process.env.DATABASE_URL}),runtime=new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL});
 try{
  const {rows:[f]}=await owner.query(`SELECT o.listing_id,e.id expense_id,e.actual_amount_cents::text amount,l.approved_version_id version_id
   FROM public.expense_overrun_requests o JOIN public.shipment_expenses e ON e.id=o.expense_id JOIN public.listings l ON l.id=o.listing_id
   WHERE o.status='executed' AND e.status='approved' AND e.description IN ('Race overrun A','Race overrun B') ORDER BY o.id LIMIT 1`);
  assert.ok(f,'actual executed overrun with approved unpaid expense required');
  const maker=(await owner.query("SELECT id FROM public.users WHERE (public.overrun_staff_capabilities(id)->>'operations')::boolean ORDER BY id LIMIT 1")).rows[0].id;
  const prior=(await owner.query('SELECT coalesce(max(revision),0)::int n FROM public.settlement_diagnostic_revisions WHERE listing_id=$1',[f.listing_id])).rows[0].n;
  const before=(await owner.query('SELECT count(*)::text n FROM public.ledger_transactions')).rows[0].n;
  const captured=await capturePreparationEvidence(owner,maker,f.listing_id,prior);
  assert.match(captured.liabilityHash,/^[0-9a-f]{64}$/);
  const saved=(await owner.query('SELECT evidence_hash,evidence FROM public.settlement_expense_liability_evidence WHERE diagnostic_id=$1',[captured.diagnosticId])).rows[0];
  assert.equal(saved.evidence_hash,captured.liabilityHash);
  const e=saved.evidence,expense=e.items.find(x=>x.expenseId===f.expense_id);
  assert.equal(e.listingId,f.listing_id);assert.equal(e.listingVersionId,f.version_id);assert.equal(expense.outstandingCents,f.amount);assert.equal(expense.paidCents,'0');assert.equal(expense.approvalEvidenceValid,true);assert.equal(expense.paymentEvidenceValid,true);
  assert.ok(e.items.some(x=>x.status==='closed'&&x.paymentEvidenceValid===true&&x.outstandingCents==='0'),'actual paid expense expected');
  assert.equal(BigInt(e.approvedCostCents),BigInt(e.paidCostCents)+BigInt(e.unpaidCostCents));assert.equal(e.candidateRetentionCents,e.unpaidCostCents);
  assert.equal(BigInt(e.escrowCents)-BigInt(e.candidateRetentionCents),BigInt(e.candidateUnprotectedCashCents));
  assert.equal(e.policyActivationVerified,false);assert.equal(e.retentionEnforced,false);assert.equal(e.executionEnabled,false);
  await assert.rejects(runtime.query('SELECT * FROM public.settlement_expense_liability_evidence LIMIT 1'),/permission denied/i);
  await assert.rejects(runtime.query('SELECT public.settlement_expense_liability_snapshot($1,$2)',[f.listing_id,f.version_id]),/permission denied/i);
  await assert.rejects(owner.query('UPDATE public.settlement_expense_liability_evidence SET evidence=evidence WHERE diagnostic_id=$1',[captured.diagnosticId]));
  await assert.rejects(owner.query('DELETE FROM public.settlement_expense_liability_evidence WHERE diagnostic_id=$1',[captured.diagnosticId]));
  assert.equal((await owner.query('SELECT count(*)::text n FROM public.ledger_transactions')).rows[0].n,before);
 }finally{await runtime.end();await owner.end()}
});
