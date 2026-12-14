import {test} from 'node:test';import assert from 'node:assert/strict';import {reconcileFinancialLifecycleOnClient} from '../dist/financial-lifecycle-reconciliation.js';
test('internal payment findings share existing deterministic pagination without exposing provider secrets',async()=>{const row={domain:'payment_transaction',entity_id:'00000000-0000-7000-8000-000000000001',reason:'credit_present_while_adapter_gated'};let query,params;const c={async query(sql,args){query=sql;params=args;return {rows:[row]}}};const r=await reconcileFinancialLifecycleOnClient(c,10,row);assert.deepEqual(params,[11,row.domain,row.entity_id,row.reason]);assert.match(query,/payment_webhook_events/);assert.match(query,/payout_present_while_adapter_gated/);assert.doesNotMatch(query,/payload_encrypted|destination_snapshot_encrypted|provider_transaction_ref/);assert.deepEqual(r.exceptions,[row]);assert.equal(r.coverage,'partial');assert.ok(r.limitations.includes('external_provider_finality'))});


test('manual top-up diagnostics check missing payment linkage and both exact reversal legs',async()=>{
 let query;const c={async query(sql){query=sql;return {rows:[]}}};
 const result=await reconcileFinancialLifecycleOnClient(c,10);
 assert.match(query,/approved_payment_link_mismatch/);
 assert.match(query,/reversal_state_mismatch/);
 const reversal=query.slice(query.indexOf("'reversal_journal_mismatch'"),query.indexOf("'request_identity_mismatch'"));
 assert.match(reversal,/a\.party_id=m\.party_id/);
 assert.match(reversal,/e\.amount_cents=-m\.amount_cents/);
 assert.match(reversal,/a\.code='external:clearing'/);
 assert.match(reversal,/e\.amount_cents=m\.amount_cents/);
 assert.equal(result.coverage,'partial');
 assert.deepEqual(result.exceptions,[]);
});
