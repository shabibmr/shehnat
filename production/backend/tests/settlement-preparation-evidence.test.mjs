import {test} from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';
import {capturePreparationEvidence,reviewPreparationEvidence} from '../dist/settlement-preparation-evidence.js';
const id='00000000-0000-7000-8000-000000000001';
test('invalid preparation identities fail before acquiring connection',async()=>{
 const p={connect(){throw Error('unexpected connection')}};
 await assert.rejects(capturePreparationEvidence(p,id,id,-1),/invalid preparation identity/);
 await assert.rejects(reviewPreparationEvidence(p,id,id,'bad','examined','Review'),/invalid preparation review/);
});
test('PostgreSQL: immutable detailed revision and independent examination are durable but nonfinancial',{skip:!process.env.DATABASE_URL||!process.env.RESTRICTED_ONBOARDING_DATABASE_URL},async()=>{
 const owner=new Pool({connectionString:process.env.DATABASE_URL});const runtime=new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL});
 try{
  const {rows:[f]}=await owner.query(`SELECT l.id listing_id FROM public.shipment_amendment_requests a JOIN public.shipment_plan_changes p ON p.id=a.change_id
  JOIN public.shipments s ON s.id=p.shipment_id JOIN public.listings l ON l.approved_version_id=s.listing_version_id
  WHERE a.request_key IN ('amendment-race-a','amendment-race-b') AND a.status='applied' ORDER BY a.change_id LIMIT 1`);
  assert.ok(f,'actual amendment race fixture required');
  const {rows:makers}=await owner.query("SELECT id FROM public.users WHERE (public.overrun_staff_capabilities(id)->>'operations')::boolean AND (public.overrun_staff_capabilities(id)->>'finance')::boolean ORDER BY id LIMIT 1");
  const maker=makers[0].id;
  const {rows:checkers}=await owner.query("SELECT id FROM public.users WHERE id<>$1 AND (public.overrun_staff_capabilities(id)->>'finance')::boolean ORDER BY id LIMIT 1",[maker]);
  const checker=checkers[0].id;
  const count=async()=> (await owner.query('SELECT count(*)::text n FROM public.settlements WHERE listing_id=$1',[f.listing_id])).rows[0].n;
  const before=await count();
  const prior=(await owner.query('SELECT coalesce(max(revision),0)::int n FROM public.settlement_diagnostic_revisions WHERE listing_id=$1',[f.listing_id])).rows[0].n;
  const captured=await capturePreparationEvidence(owner,maker,f.listing_id,prior);
  assert.equal(captured.revision,prior+1);assert.equal(captured.eligibleForApproval,false);assert.equal(captured.sourceFrozen,false);
  const saved=(await owner.query("SELECT source_hash,evidence_hash,evidence FROM public.settlement_preparation_evidence WHERE diagnostic_id=$1",[captured.diagnosticId])).rows[0];
  assert.equal(saved.source_hash,captured.sourceHash);assert.equal(saved.evidence_hash,captured.evidenceHash);assert.ok(saved.evidence.snapshot.amendments.some(a=>a.status==='applied'));
  await assert.rejects(capturePreparationEvidence(owner,maker,f.listing_id,prior),/stale revision/);
  await assert.rejects(reviewPreparationEvidence(owner,maker,captured.diagnosticId,captured.evidenceHash,'examined','Self review'),/independent reviewer/);
  await assert.rejects(reviewPreparationEvidence(owner,checker,captured.diagnosticId,'0'.repeat(64),'examined','Wrong hash'),/stale preparation evidence/);
  const reviewed=await reviewPreparationEvidence(owner,checker,captured.diagnosticId,captured.evidenceHash,'needs_correction','Diagnostic only');
  assert.equal(reviewed.eligibleForApproval,false);assert.equal(reviewed.executionEnabled,false);
  assert.deepEqual(await reviewPreparationEvidence(owner,checker,captured.diagnosticId,captured.evidenceHash,'needs_correction','Diagnostic only'),reviewed);
  await assert.rejects(reviewPreparationEvidence(owner,checker,captured.diagnosticId,captured.evidenceHash,'examined','Different decision'),/already reviewed/);
  await assert.rejects(owner.query("UPDATE public.settlement_preparation_evidence SET source_hash=source_hash WHERE diagnostic_id=$1",[captured.diagnosticId]));
  await assert.rejects(owner.query("DELETE FROM public.settlement_preparation_evidence_reviews WHERE diagnostic_id=$1",[captured.diagnosticId]));
  await assert.rejects(runtime.query("SELECT * FROM public.settlement_preparation_evidence WHERE diagnostic_id=$1",[captured.diagnosticId]),/permission denied/i);
  await assert.rejects(runtime.query("SELECT * FROM public.settlement_preparation_evidence_reviews WHERE diagnostic_id=$1",[captured.diagnosticId]),/permission denied/i);
  const next=await capturePreparationEvidence(owner,maker,f.listing_id,prior+1);
  assert.notEqual(next.diagnosticId,captured.diagnosticId);
  await assert.rejects(reviewPreparationEvidence(owner,checker,captured.diagnosticId,captured.evidenceHash,'needs_correction','Diagnostic only'),/stale preparation evidence/);
  assert.equal(await count(),before);
 }finally{await runtime.end();await owner.end()}
});
