import {test} from 'node:test';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {createAlertDeliveryAdapter} from '../scripts/a09-alert-delivery.mjs';
const payload={format:'shehnat-a09-alert-v1',alertId:'12345678-1234-1234-1234-123456789abc',destinationId:'a'.repeat(32),previousState:null,state:'unknown',createdAtMs:10,findings:[]};
const alert={...payload,alertSha256:createHash('sha256').update(JSON.stringify(payload)).digest('hex')};
const receipt={record:{alertId:alert.alertId,alertSha256:alert.alertSha256}};
const fixture=(transport,options={})=>{
 let acknowledged=0;
 const deliver=createAlertDeliveryAdapter({ledger:{acknowledge(){acknowledged++;return {receiptSignatureVerified:true};}},transport,...options});
 return {deliver,count:()=>acknowledged};
};
test('a09 delivery retries with stable key and sanitized failure',async()=>{
 const keys=[]; const f=fixture(async x=>{keys.push(x.idempotencyKey);throw Error('private token');});
 const result=await f.deliver(alert);
 assert.equal(result.code,'transport_failed');assert.equal(result.attempts,3);assert.equal(new Set(keys).size,1);assert.doesNotMatch(JSON.stringify(result),/private/);
});
test('a09 delivery acknowledges matching receipt after retry',async()=>{
 let n=0;const f=fixture(async()=>{if(++n===1)throw Error('retry');return receipt;});
 const result=await f.deliver(alert);assert.equal(result.code,'receipt_verified');assert.equal(result.attempts,2);assert.equal(result.actualDeliveryVerified,false);assert.equal(f.count(),1);
});
test('a09 delivery rejects receipt after monotonic deadline',async()=>{
 let now=0;const f=fixture(async()=>{now=11;return receipt;},{monotonicNow:()=>now,timeoutMs:10});
 assert.equal((await f.deliver(alert)).code,'deadline');assert.equal(f.count(),0);
});
test('a09 delivery cancellation rejects late resolution',async()=>{
 const c=new AbortController();let resolve;
 const f=fixture(()=>new Promise(r=>{resolve=r;}));
 const pending=f.deliver(alert,{signal:c.signal});await Promise.resolve();c.abort();
 assert.equal((await pending).code,'cancelled');resolve(receipt);await Promise.resolve();assert.equal(f.count(),0);
});
test('a09 delivery rejects substituted receipt',async()=>{
 const f=fixture(async()=>({record:{...receipt.record,alertId:'other'}}),{maxAttempts:1});
 assert.equal((await f.deliver(alert)).code,'receipt_rejected');assert.equal(f.count(),0);
});
test('a09 delivery timeout aborts nonresponsive transport',async()=>{
 let signal;const f=fixture(x=>{signal=x.signal;return new Promise(()=>{});},{timeoutMs:10});
 assert.equal((await f.deliver(alert)).code,'deadline');assert.equal(signal.aborted,true);assert.equal(f.count(),0);
});
test('a09 delivery rejects changed alert payload',async()=>{
 const f=fixture(async()=>receipt);assert.equal((await f.deliver({...alert,state:'healthy'})).code,'invalid_alert');assert.equal(f.count(),0);
});

test('a09 delivery rejects nested private finding fields even with recomputed digest',async()=>{
 const dirty={...payload,findings:[{family:'worker',reason:'dead',private:'secret'}]};
 const f=fixture(async()=>{assert.fail('transport called');});
 assert.equal((await f.deliver({...dirty,alertSha256:createHash('sha256').update(JSON.stringify(dirty)).digest('hex')})).code,'invalid_alert');
});
test('a09 delivery rejects duplicate concurrent submission',async()=>{
 let resolve;const f=fixture(()=>new Promise(r=>{resolve=r;}));
 const pending=f.deliver(alert);await Promise.resolve();
 assert.equal((await f.deliver(alert)).code,'delivery_busy');resolve(receipt);
 assert.equal((await pending).code,'receipt_verified');
});
test('a09 delivery rejects invalid and regressing monotonic clocks',async()=>{
 const a=fixture(async()=>receipt,{monotonicNow:()=>NaN});
 assert.equal((await a.deliver(alert)).code,'invalid_clock');
 let now=10;const b=fixture(async()=>{now=9;return receipt;},{monotonicNow:()=>now});
 assert.equal((await b.deliver(alert)).code,'invalid_clock');assert.equal(b.count(),0);
});
test('a09 delivery pre-aborted signal never calls transport',async()=>{
 const c=new AbortController();c.abort();let called=0;
 const f=fixture(async()=>{called++;return receipt;});
 assert.equal((await f.deliver(alert,{signal:c.signal})).code,'cancelled');assert.equal(called,0);
});
test('a09 delivery rejects invalid wall clock before acknowledgement',async()=>{
 const f=fixture(async()=>receipt,{wallNow:()=>NaN});
 assert.equal((await f.deliver(alert)).code,'invalid_clock');assert.equal(f.count(),0);
});

test('a09 delivery timeout retains slot until ignored cancellation settles',async()=>{
 let resolve;let called=0;
 const f=fixture(()=>{called++;return new Promise(r=>{resolve=r;});},{timeoutMs:10});
 assert.equal((await f.deliver(alert)).code,'deadline');
 assert.equal((await f.deliver(alert)).code,'delivery_busy');
 assert.equal(called,1);
 resolve(receipt);await new Promise(r=>setImmediate(r));
 assert.equal(f.count(),0);
 const next=f.deliver(alert);await Promise.resolve();resolve(receipt);
 assert.equal((await next).code,'receipt_verified');assert.equal(called,2);
});
test('a09 delivery cancellation retains slot and prevents duplicate transport',async()=>{
 let resolve;let called=0;const c=new AbortController();
 const f=fixture(()=>{called++;return new Promise(r=>{resolve=r;});});
 const pending=f.deliver(alert,{signal:c.signal});await Promise.resolve();c.abort();
 assert.equal((await pending).code,'cancelled');assert.equal((await f.deliver(alert)).code,'delivery_busy');assert.equal(called,1);
 resolve(receipt);await new Promise(r=>setImmediate(r));assert.equal(f.count(),0);
});
test('a09 delivery does not accept an unverified acknowledgement',async()=>{
 const f=fixture(async()=>receipt,{maxAttempts:1,ledger:{acknowledge(){return {receiptSignatureVerified:false};}}});
 const r=await f.deliver(alert);assert.equal(r.code,'receipt_rejected');assert.equal(r.actualDeliveryVerified,false);
});
