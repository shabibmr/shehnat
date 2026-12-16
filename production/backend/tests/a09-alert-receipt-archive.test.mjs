import {test} from 'node:test';
import assert from 'node:assert/strict';
import {generateKeyPairSync,createHash,sign} from 'node:crypto';
import {mkdtempSync,rmSync,chmodSync,readFileSync,writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createLocalAlertJournal} from '../scripts/a09-alert-journal.mjs';
import {createAlertReceiptArchive} from '../scripts/a09-alert-receipt-archive.mjs';
const canonical=v=>Array.isArray(v)?v.map(canonical):v!==null&&typeof v==='object'?Object.fromEntries(Object.keys(v).sort().map(k=>[k,canonical(v[k])])):v;
function fixture(t){
 const dir=mkdtempSync(join(tmpdir(),'a09-archive-'));chmodSync(dir,0o700);t.after(()=>rmSync(dir,{recursive:true,force:true}));
 const {publicKey,privateKey}=generateKeyPairSync('ed25519');
 const anchor={signerId:'receiver',publicKeyPem:publicKey.export({type:'spki',format:'pem'}),spkiSha256:createHash('sha256').update(publicKey.export({type:'spki',format:'der'})).digest('hex')};
 const entry={anchor,validFromMs:0,validUntilMs:1000,revokedAtMs:null,kinds:['alert-receipt']};
 const alert={alertId:'12345678-1234-1234-1234-123456789abc',alertSha256:'a'.repeat(64),destinationId:'b'.repeat(32),createdAtMs:10};
 const journal=createLocalAlertJournal(dir);journal.reserve(alert.alertId,alert.alertSha256);
 function receipt(changes={}){
  const record={format:'shehnat-a09-alert-receipt-v1',alertId:alert.alertId,destinationId:alert.destinationId,alertSha256:alert.alertSha256,status:'accepted',receivedAtMs:11,...changes};
  const payload=Buffer.from(JSON.stringify(canonical({format:'shehnat-a09-signed-evidence-v1',kind:'alert-receipt',signerId:anchor.signerId,record})));
  return {record,envelope:{payload:payload.toString('base64url'),signature:sign(null,payload,privateKey).toString('base64url')},keyFingerprint:anchor.spkiSha256};
 }
 const archive=(opts={})=>createAlertReceiptArchive({journal:createLocalAlertJournal(dir),trustEntries:[entry],destinationId:alert.destinationId,...opts});
 return {dir,alert,journal,entry,receipt,archive};
}
test('a09 archive persists signed receipt and independently reverifies after reopen',t=>{
 const f=fixture(t);assert.equal(f.archive().persist(f.alert,f.receipt(),12).receiptSignatureVerified,true);
 const e=f.archive().reverify(f.alert,13);assert.equal(e.receiptSignatureVerified,true);assert.equal(e.actualDeliveryVerified,false);
 assert.equal(f.journal.status(f.alert.alertId,f.alert.alertSha256),'ambiguous');
 assert.throws(()=>f.archive().persist(f.alert,f.receipt(),13),/JOURNAL_STATE/);
});
test('a09 archive rejects tampering on disk',t=>{
 const f=fixture(t);f.archive().persist(f.alert,f.receipt(),12);
 const path=join(f.dir,f.alert.alertId+'.receipt'),saved=JSON.parse(readFileSync(path,'utf8'));saved.receipt.record.status='changed';writeFileSync(path,JSON.stringify(saved));
 assert.throws(()=>f.archive().reverify(f.alert,13));
});
test('a09 archive rejects revoked or expired signer on reopen',t=>{
 const f=fixture(t);f.archive().persist(f.alert,f.receipt(),12);
 assert.throws(()=>f.archive({trustEntries:[{...f.entry,revokedAtMs:13}]}).reverify(f.alert,13),/TRUST_REVOKED/);
 assert.throws(()=>f.archive().reverify(f.alert,1000),/TRUST_EXPIRED/);
});
test('a09 archive rejects mismatched destination and digest',t=>{
 const f=fixture(t);assert.throws(()=>f.archive().persist(f.alert,f.receipt({destinationId:'c'.repeat(32)}),12),/ARCHIVE_BINDING/);
 assert.throws(()=>f.archive().persist(f.alert,f.receipt({alertSha256:'c'.repeat(64)}),12),/ARCHIVE_BINDING/);
 assert.equal(f.journal.readAuthenticatedReceipt(f.alert.alertId,f.alert.alertSha256),null);
});
test('a09 archive rejects stale and future signed receipt',t=>{
 const f=fixture(t);assert.throws(()=>f.archive({maxReceiptAgeMs:1}).persist(f.alert,f.receipt(),13),/ARCHIVE_TIME/);
 assert.throws(()=>f.archive().persist(f.alert,f.receipt({receivedAtMs:14}),13),/ARCHIVE_TIME/);
});
