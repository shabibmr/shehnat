import {test} from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';
import {recoverFinancialCommand,recoverTreasuryExecution} from '../dist/financial-command-recovery.js';
const id=n=>'00000000-0000-7000-8000-'+String(n).padStart(12,'0');
const intent={family:'sales',actorId:id(1),commandKey:'same-key',kind:'receipt_decision',targetId:id(2),payload:{version:1,action:'confirm',reason:'Verified'}};
const row={id:id(3),kind:intent.kind,target_id:intent.targetId,payload_matches:true,version:2,outcome:{status:'reconciliation_required'},completed_at:'2026-12-13T00:00:00Z'};
const mock=rows=>({async query(sql,args){assert.match(sql,/^SELECT/);assert.doesNotMatch(sql,/FOR UPDATE|INSERT INTO|UPDATE public/);assert.deepEqual(args.slice(0,2),[intent.actorId,intent.commandKey]);return {rows}}});
test('exact actor and key lookup recovers recorded original outcome, not financial success',async()=>{
 const r=await recoverFinancialCommand(mock([row]),intent);assert.equal(r.state,'recorded');assert.equal(r.executionAuthorized,false);assert.deepEqual(r.outcome,row.outcome);
 const absent=await recoverFinancialCommand(mock([]),intent);assert.equal(absent.state,'unresolved');
 const pending=await recoverFinancialCommand(mock([{...row,version:1,outcome:null,completed_at:null}]),intent);assert.equal(pending.state,'prepared');
 assert.equal((await recoverFinancialCommand(mock([{...row,outcome:{status:'abandoned'}}]),intent)).state,'abandoned');
});
test('conflicting payload, target, operation and duplicate records fail closed',async()=>{
 for(const rows of [[{...row,payload_matches:false}],[{...row,target_id:id(4)}],[{...row,kind:'receipt'}],[row,row]])await assert.rejects(recoverFinancialCommand(mock(rows),intent),/evidence conflict/);
 await assert.rejects(recoverFinancialCommand(mock([{...row,completed_at:null}]),intent),/invalid command outcome/);
});
test('overrun uses exact payload and rechecks current independent decision authority',async()=>{
 const i={...intent,family:'overrun',kind:'decision',payload:{version:1,action:'execute',reason:'Verified'}};
 const result=await recoverFinancialCommand({async query(sql,args){assert.match(sql,/overrun_command_journal/);assert.match(sql,/j.actor_id<>o.requested_by AND j.actor_id<>e.created_by/);assert.match(sql,/j.payload=\$3::jsonb/);assert.deepEqual(JSON.parse(args[2]),i.payload);return {rows:[{...row,kind:'decision'}]}}},i);
 assert.equal(result.state,'recorded');
});
test('Treasury recovery is exact, fails closed on inconsistent receipts and never claims approval version',async()=>{
 const i={actorId:id(1),requestId:id(2),listingId:id(3),listingVersionId:id(4),amountCents:'5000'};
 const receipt={contribution_id:id(5),journal_id:id(6),evidence_matches:true};
 const p=rows=>({async query(sql,args){assert.match(sql,/treasury.execute/);assert.match(sql,/ledger_entries/);assert.deepEqual(args,[i.actorId,i.requestId,i.listingId,i.listingVersionId,i.amountCents]);return {rows}}});
 const found=await recoverTreasuryExecution(p([receipt]),i);assert.equal(found.state,'recorded');assert.equal(found.approvalVersionVerified,false);assert.equal(found.executionAuthorized,false);
 assert.equal((await recoverTreasuryExecution(p([]),i)).state,'unresolved');
 await assert.rejects(recoverTreasuryExecution(p([{...receipt,evidence_matches:false}]),i),/evidence conflict/);
});
test('PostgreSQL: recover actual persisted sales race outcome without replay or new ledger posting',{skip:!process.env.DATABASE_URL||!process.env.RESTRICTED_ONBOARDING_DATABASE_URL},async()=>{
 const pool=new Pool({connectionString:process.env.DATABASE_URL});const runtime=new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL});
 try{
 const {rows:[f]}=await pool.query(`SELECT j.actor_id,j.command_key,j.target_id,j.payload,j.id,j.outcome FROM public.sales_command_journal j
 JOIN public.shipment_receipt_requests q ON q.id=j.target_id JOIN public.shipment_sales s ON s.id=q.sale_id
 WHERE s.invoice_reference='invoice-race' AND j.kind='receipt_decision' AND j.outcome->>'status'='confirmed' ORDER BY j.id LIMIT 1`);
 assert.ok(f,'actual committed receipt race journal required');
 const i={family:'sales',actorId:f.actor_id,commandKey:f.command_key,kind:'receipt_decision',targetId:f.target_id,payload:f.payload};
 const before=(await pool.query('SELECT count(*)::text n FROM public.ledger_transactions')).rows[0].n;
 const recovered=await recoverFinancialCommand(pool,i);assert.equal(recovered.state,'recorded');assert.equal(recovered.commandId,f.id);assert.deepEqual(recovered.outcome,f.outcome);
 await assert.rejects(recoverFinancialCommand(pool,{...i,payload:{...i.payload,version:2}}),/evidence conflict/);
 const other=(await pool.query("SELECT id FROM public.users WHERE account_type='customer' AND id<>$1 LIMIT 1",[i.actorId])).rows[0].id;
 assert.equal((await recoverFinancialCommand(pool,{...i,actorId:other})).state,'unresolved');
 await assert.rejects(recoverFinancialCommand(runtime,i),/permission denied/i);
 assert.equal((await pool.query('SELECT count(*)::text n FROM public.ledger_transactions')).rows[0].n,before);
 }finally{await runtime.end();await pool.end()}
});
