import {test} from 'node:test';
import {mkdtempSync,rmSync,chmodSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createLocalAlertJournal,withLocalAlertJournal} from '../scripts/a09-alert-journal.mjs';
import {createAlertReceiptArchive} from '../scripts/a09-alert-receipt-archive.mjs';
import assert from 'node:assert/strict';
import {generateKeyPairSync,createHash,sign} from 'node:crypto';
import {createAlertDeliveryAdapter} from '../scripts/a09-alert-delivery.mjs';
import {createAlertEvidenceLedger} from '../scripts/a09-alert-evidence.mjs';
const canonical=v=>Array.isArray(v)?v.map(canonical):v!==null&&typeof v==='object'?Object.fromEntries(Object.keys(v).sort().map(k=>[k,canonical(v[k])])):v;
function fixture(opts={}){
 const {publicKey,privateKey}=generateKeyPairSync('ed25519');
 const anchor={signerId:'receiver',publicKeyPem:publicKey.export({type:'spki',format:'pem'}),spkiSha256:createHash('sha256').update(publicKey.export({type:'spki',format:'der'})).digest('hex')};
 const destinationId='a'.repeat(32);
 const ledger=createAlertEvidenceLedger({trustEntries:[{anchor,validFromMs:0,validUntilMs:1000,revokedAtMs:null,kinds:['alert-receipt']}],destinationId,receiptTimeoutMs:100,...opts});
 function receipt(alert,changes={}){
  const record={format:'shehnat-a09-alert-receipt-v1',alertId:alert.alertId,destinationId,alertSha256:alert.alertSha256,status:'accepted',receivedAtMs:alert.createdAtMs,...changes};
  const payload=Buffer.from(JSON.stringify(canonical({format:'shehnat-a09-signed-evidence-v1',kind:'alert-receipt',signerId:anchor.signerId,record})));
  return {record,envelope:{payload:payload.toString('base64url'),signature:sign(null,payload,privateKey).toString('base64url')},keyFingerprint:anchor.spkiSha256};
 }
 return {ledger,receipt,anchor};
}
const observation=(state,now,findings=[])=>({state,observedAtMs:now,findings,raw:'private-error'});
test('a09 alert transitions are deduplicated and sanitized',()=>{
 const {ledger:l}=fixture();assert.equal(l.transition(observation('healthy',10),10),null);
 const a=l.transition(observation('degraded',11,[{family:'worker',reason:'worker_degraded',raw:'private'}]),11);
 assert.equal(a.state,'degraded');assert.doesNotMatch(JSON.stringify(a),/private/);
 assert.equal(l.transition(observation('degraded',12),12),null);
 assert.equal(l.transition(observation('healthy',13),13).previousState,'degraded');
});
test('a09 alert receipt binds exact transition and configured signer',()=>{
 const {ledger:l,receipt}=fixture(),a=l.transition(observation('unknown',10),10),r=receipt(a);
 const e=l.acknowledge(r,11);assert.equal(e.receiptSignatureVerified,true);assert.equal(e.actualDeliveryVerified,false);
 assert.throws(()=>l.acknowledge(r,12),/ALERT_RECEIPT_BINDING/);
});
test('a09 alert receipt rejects substitution and tampering',()=>{
 const {ledger:l,receipt}=fixture(),a=l.transition(observation('degraded',10),10);
 assert.throws(()=>l.acknowledge(receipt(a,{alertSha256:'0'.repeat(64)}),11),/ALERT_RECEIPT_BINDING/);
 assert.throws(()=>l.acknowledge(receipt(a,{destinationId:'b'.repeat(32)}),11),/ALERT_RECEIPT_BINDING/);
 const r=receipt(a);r.record.status='changed';assert.throws(()=>l.acknowledge(r,11),/SIGNED_BINDING/);
 assert.equal(l.pendingCount(11),1);
});
test('a09 alert receipt expires at deadline and rejects future timestamps',()=>{
 const {ledger:l,receipt}=fixture(),a=l.transition(observation('unknown',10),10);
 assert.throws(()=>l.acknowledge(receipt(a,{receivedAtMs:12}),11),/ALERT_RECEIPT_TIME/);
 assert.throws(()=>l.acknowledge(receipt(a),110),/ALERT_RECEIPT_BINDING/);assert.equal(l.pendingCount(110),0);
});
test('a09 alert capacity is bounded and failed insertion does not advance state',()=>{
 const {ledger:l}=fixture({maxPending:1});l.transition(observation('degraded',10),10);
 assert.throws(()=>l.transition(observation('unknown',11),11),/ALERT_CAPACITY/);
 assert.equal(l.transition(observation('unknown',110),110).previousState,'degraded');
});
test('a09 alert rejects arbitrary labels and regressing clock',()=>{
 const {ledger:l}=fixture();assert.throws(()=>l.transition(observation('unknown',10,[{family:'private',reason:'dead'}]),10),/ALERT_FINDINGS/);
 assert.throws(()=>l.pendingCount(9),/ALERT_CLOCK/);
});

test('a09 delivery integrates authenticated ledger and consumes signed receipt once',async()=>{
 const {ledger,receipt}=fixture();
 const alert=ledger.transition(observation('degraded',10,[{family:'worker',reason:'dead',raw:'secret'}]),10);
 const deliver=createAlertDeliveryAdapter({ledger,wallNow:()=>11,transport:async ({alert:sent,idempotencyKey})=>{
  assert.equal(idempotencyKey,alert.alertSha256);assert.doesNotMatch(JSON.stringify(sent),/secret/);return receipt(sent);
 }});
 const result=await deliver(alert);assert.equal(result.code,'receipt_verified');assert.equal(result.receiptSignatureVerified,true);assert.equal(result.actualDeliveryVerified,false);
 assert.equal(ledger.pendingCount(11),0);assert.equal((await deliver(alert)).code,'receipt_rejected');
});
test('a09 delivery rejects signed receipt after ledger expiry',async()=>{
 const {ledger,receipt}=fixture(),alert=ledger.transition(observation('unknown',10),10);
 const deliver=createAlertDeliveryAdapter({ledger,wallNow:()=>110,maxAttempts:1,transport:async()=>receipt(alert)});
 assert.equal((await deliver(alert)).code,'receipt_rejected');assert.equal(ledger.pendingCount(110),0);
});

function archiveFixture(t){
 const {ledger,receipt,anchor}=fixture();
 const dir=mkdtempSync(join(tmpdir(),'a09-integrated-'));chmodSync(dir,0o700);t.after(()=>rmSync(dir,{recursive:true,force:true}));
 const alert=ledger.transition(observation('unknown',10),10);
 const journal=createLocalAlertJournal(dir);
 const trustEntries=[{anchor,validFromMs:0,validUntilMs:1000,revokedAtMs:null,kinds:['alert-receipt']}];
 const archive=(j=journal)=>createAlertReceiptArchive({journal:j,trustEntries,destinationId:alert.destinationId});
 return {ledger,receipt,dir,alert,journal,archive};
}
test('a09 integrated delivery persists authenticated receipt before success and blocks replay',async t=>{
 const f=archiveFixture(t);let calls=0;
 const deliver=withLocalAlertJournal(createAlertDeliveryAdapter({ledger:f.ledger,receiptArchive:f.archive(),wallNow:()=>11,transport:async()=>{calls++;return f.receipt(f.alert);}}),f.journal,{receiptArchive:f.archive(),wallNow:()=>12});
 const result=await deliver(f.alert);assert.equal(result.code,'receipt_verified');assert.equal(result.receiptPersisted,true);
 const reopened=createLocalAlertJournal(f.dir);assert.equal(reopened.status(f.alert.alertId,f.alert.alertSha256),'recorded_receipt');
 assert.equal(f.archive(reopened).reverify(f.alert,12).receiptSignatureVerified,true);
 assert.equal((await deliver(f.alert)).code,'journal_receipt_recorded');assert.equal(calls,1);
});
test('a09 integrated delivery persistence failure never reports success or retries',async t=>{
 const f=archiveFixture(t);let calls=0;
 const deliver=withLocalAlertJournal(createAlertDeliveryAdapter({ledger:f.ledger,receiptArchive:{persist(){throw Error('private disk error');}},wallNow:()=>11,transport:async()=>{calls++;return f.receipt(f.alert);}}),f.journal);
 const result=await deliver(f.alert);assert.equal(result.code,'receipt_persistence_failed');assert.equal(calls,1);assert.doesNotMatch(JSON.stringify(result),/private/);
 assert.equal(f.journal.status(f.alert.alertId,f.alert.alertSha256),'ambiguous');
 assert.equal((await deliver(f.alert)).code,'journal_ambiguous');assert.equal(calls,1);
});
test('a09 local reconciliation requires independently verified archived receipt',t=>{
 const f=archiveFixture(t);f.journal.reserve(f.alert.alertId,f.alert.alertSha256);
 assert.throws(()=>f.archive().reconcileRecordedReceipt(f.alert,12),/ARCHIVE_MISSING/);
 f.archive().persist(f.alert,f.receipt(f.alert),11);
 const reopened=createLocalAlertJournal(f.dir);
 const e=f.archive(reopened).reconcileRecordedReceipt(f.alert,12);
 assert.equal(e.redispatchAuthorized,false);assert.equal(e.actualDeliveryVerified,false);
 assert.equal(reopened.status(f.alert.alertId,f.alert.alertSha256),'recorded_receipt');
 assert.equal(f.archive(reopened).reconcileRecordedReceipt(f.alert,13).localReceiptRecorded,true);
});

test('a09 completed replay requires current signed receipt verification',async t=>{
 const f=archiveFixture(t);f.journal.reserve(f.alert.alertId,f.alert.alertSha256);
 f.archive().persist(f.alert,f.receipt(f.alert),11);f.journal.recordVerifiedReceipt(f.alert.alertId,f.alert.alertSha256);
 let calls=0;const transport=async()=>{calls++;};
 const reopened=createLocalAlertJournal(f.dir);
 assert.equal((await withLocalAlertJournal(transport,reopened)(f.alert)).code,'journal_receipt_unverified');
 assert.equal((await withLocalAlertJournal(transport,reopened,{receiptArchive:f.archive(reopened),wallNow:()=>12})(f.alert)).code,'journal_receipt_recorded');
 assert.equal((await withLocalAlertJournal(transport,reopened,{receiptArchive:f.archive(reopened),wallNow:()=>1000})(f.alert)).code,'journal_receipt_unverified');
 assert.equal(calls,0);
});
