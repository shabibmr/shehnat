import {test} from 'node:test';
import assert from 'node:assert/strict';
import {mkdtempSync,rmSync,writeFileSync,symlinkSync,chmodSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createLocalAlertJournal,withLocalAlertJournal} from '../scripts/a09-alert-journal.mjs';
const alert={alertId:'12345678-1234-1234-1234-123456789abc',alertSha256:'a'.repeat(64)};
const fixture=t=>{const dir=mkdtempSync(join(tmpdir(),'a09-journal-'));chmodSync(dir,0o700);t.after(()=>rmSync(dir,{recursive:true,force:true}));return dir;};
test('a09 journal persists verified receipt marker across reopen',async t=>{
 const dir=fixture(t);let calls=0;
 const deliver=async()=>{calls++;return {code:'receipt_verified',receiptSignatureVerified:true,actualDeliveryVerified:false};};
 assert.equal((await withLocalAlertJournal(deliver,createLocalAlertJournal(dir))(alert)).code,'receipt_verified');
 const result=await withLocalAlertJournal(deliver,createLocalAlertJournal(dir))(alert);
 assert.equal(result.code,'journal_receipt_recorded');assert.equal(result.actualDeliveryVerified,false);assert.equal(calls,1);
});
test('a09 journal blocks ambiguous crash reservation across reopen',async t=>{
 const dir=fixture(t);assert.equal(createLocalAlertJournal(dir).reserve(alert.alertId,alert.alertSha256),true);
 const result=await withLocalAlertJournal(async()=>assert.fail('unexpected dispatch'),createLocalAlertJournal(dir))(alert);
 assert.equal(result.code,'journal_ambiguous');
});
test('a09 journal rejects conflicting key for existing identity',t=>{
 const j=createLocalAlertJournal(fixture(t));j.reserve(alert.alertId,alert.alertSha256);
 assert.throws(()=>j.reserve(alert.alertId,'b'.repeat(64)),/JOURNAL_BINDING/);
});
test('a09 journal competing reservations have one winner',t=>{
 const dir=fixture(t),a=createLocalAlertJournal(dir),b=createLocalAlertJournal(dir);
 assert.equal(a.reserve(alert.alertId,alert.alertSha256),true);assert.equal(b.reserve(alert.alertId,alert.alertSha256),false);
});
test('a09 journal refuses corrupt records and symbolic links',t=>{
 const dir=fixture(t),j=createLocalAlertJournal(dir),path=join(dir,alert.alertId+'.claim');
 writeFileSync(path,'invalid',{mode:0o600});assert.throws(()=>j.status(alert.alertId,alert.alertSha256),/JOURNAL_RECORD/);
 rmSync(path);symlinkSync('/dev/null',path);assert.throws(()=>j.status(alert.alertId,alert.alertSha256),/JOURNAL_READ/);
});
test('a09 journal does not reserve pre-cancelled delivery',async t=>{
 const j=createLocalAlertJournal(fixture(t)),c=new AbortController();c.abort();
 assert.equal((await withLocalAlertJournal(async()=>assert.fail('unexpected dispatch'),j)(alert,{signal:c.signal})).code,'cancelled');
 assert.equal(j.status(alert.alertId,alert.alertSha256),'new');
});
test('a09 journal fails closed after transport exception',async t=>{
 const dir=fixture(t);const result=await withLocalAlertJournal(async()=>{throw Error('secret');},createLocalAlertJournal(dir))(alert);
 assert.equal(result.code,'journal_ambiguous');assert.doesNotMatch(JSON.stringify(result),/secret/);
 assert.equal(createLocalAlertJournal(dir).status(alert.alertId,alert.alertSha256),'ambiguous');
});
