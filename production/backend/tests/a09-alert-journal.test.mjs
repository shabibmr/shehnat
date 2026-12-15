import {test} from 'node:test';
import {spawn} from 'node:child_process';
import {once} from 'node:events';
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
 assert.equal(result.code,'journal_receipt_unverified');assert.equal(result.actualDeliveryVerified,false);assert.equal(calls,1);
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

const moduleUrl=new URL('../scripts/a09-alert-journal.mjs',import.meta.url).href;
function child(dir,body){
 const script=`import {createLocalAlertJournal} from ${JSON.stringify(moduleUrl)}; const j=createLocalAlertJournal(process.argv[1]); const id=process.argv[2],key=process.argv[3]; ${body}`;
 const proc=spawn(process.execPath,['--input-type=module','-e',script,dir,alert.alertId,alert.alertSha256],{stdio:['ignore','pipe','pipe']});
 let out='',err='';proc.stdout.on('data',x=>out+=x);proc.stderr.on('data',x=>err+=x);
 const done=once(proc,'close').then(([code,signal])=>({code,signal,out,err}));
 return {proc,done};
}
test('a09 journal survives actual process death after durable reservation',{timeout:10000},async t=>{
 const dir=fixture(t),c=child(dir,"if(!j.reserve(id,key))process.exit(2); console.log('reserved');setInterval(()=>{},1000);");
 t.after(()=>{if(c.proc.exitCode===null&&c.proc.signalCode===null)c.proc.kill('SIGKILL');});
 await once(c.proc.stdout,'data');c.proc.kill('SIGKILL');
 const result=await c.done;assert.equal(result.signal,'SIGKILL');assert.match(result.out,/reserved/);
 const j=createLocalAlertJournal(dir);assert.equal(j.status(alert.alertId,alert.alertSha256),'ambiguous');
 let called=0;const evidence=await withLocalAlertJournal(async()=>{called++;},j)(alert);
 assert.equal(evidence.code,'journal_ambiguous');assert.equal(called,0);
});
test('a09 journal competing independent processes reserve exactly once',{timeout:10000},async t=>{
 const dir=fixture(t),children=Array.from({length:4},()=>child(dir,"console.log(j.reserve(id,key)?'won':'lost');"));
 t.after(()=>{for(const c of children)if(c.proc.exitCode===null&&c.proc.signalCode===null)c.proc.kill('SIGKILL');});
 const results=await Promise.all(children.map(c=>c.done));
 assert.ok(results.every(x=>x.code===0),JSON.stringify(results));
 assert.equal(results.filter(x=>x.out.trim()==='won').length,1);
 assert.equal(results.filter(x=>x.out.trim()==='lost').length,3);
});
test('a09 journal capacity blocks new reservations without removing replay markers',t=>{
 const dir=fixture(t),j=createLocalAlertJournal(dir,{maxEntries:1});
 assert.equal(j.reserve(alert.alertId,alert.alertSha256),true);
 const other='22345678-1234-1234-1234-123456789abc';
 assert.throws(()=>j.reserve(other,alert.alertSha256),/JOURNAL_CAPACITY/);
 j.recordVerifiedReceipt(alert.alertId,alert.alertSha256);
 assert.equal(j.status(alert.alertId,alert.alertSha256),'recorded_receipt');
 assert.throws(()=>j.reserve(other,alert.alertSha256),/JOURNAL_CAPACITY/);
});

test('a09 journal concurrent distinct identities cannot exceed admission quota',{timeout:10000},async t=>{
 const dir=fixture(t),children=Array.from({length:4},(_,i)=>child(dir,"const q=createLocalAlertJournal(process.argv[1],{maxEntries:1});try{console.log(q.reserve('"+(i+1)+"2345678-1234-1234-1234-123456789abc',key)?'won':'lost');}catch(e){if(e.message!=='JOURNAL_CAPACITY')throw e;console.log('lost');}"));
 t.after(()=>{for(const c of children)if(c.proc.exitCode===null&&c.proc.signalCode===null)c.proc.kill('SIGKILL');});
 const results=await Promise.all(children.map(c=>c.done));assert.ok(results.every(x=>x.code===0),JSON.stringify(results));
 assert.equal(results.filter(x=>x.out.trim()==='won').length,1);
});
test('a09 journal abandoned admission lock blocks new reservations',t=>{
 const dir=fixture(t);writeFileSync(join(dir,'.admission-lock'),'',{mode:0o600});
 const j=createLocalAlertJournal(dir);assert.equal(j.reserve(alert.alertId,alert.alertSha256),false);
 assert.equal(j.status(alert.alertId,alert.alertSha256),'new');
});

test('a09 journal aggregate byte quota rejects oversized publication without discarding claim',t=>{
 const dir=fixture(t),j=createLocalAlertJournal(dir,{maxBytes:8192});
 assert.equal(j.reserve(alert.alertId,alert.alertSha256),true);
 assert.throws(()=>j.storeAuthenticatedReceipt(alert.alertId,alert.alertSha256,{payload:'x'.repeat(5000)}),/JOURNAL_BYTE_CAPACITY/);
 assert.equal(j.status(alert.alertId,alert.alertSha256),'ambiguous');
 assert.equal(j.readAuthenticatedReceipt(alert.alertId,alert.alertSha256),null);
 j.recordVerifiedReceipt(alert.alertId,alert.alertSha256);
 assert.equal(j.status(alert.alertId,alert.alertSha256),'recorded_receipt');
});
test('a09 journal abandoned lock blocks receipt publication and preserves claim',t=>{
 const dir=fixture(t),j=createLocalAlertJournal(dir);
 j.reserve(alert.alertId,alert.alertSha256);
 writeFileSync(join(dir,'.admission-lock'),'',{mode:0o600});
 assert.throws(()=>j.storeAuthenticatedReceipt(alert.alertId,alert.alertSha256,{}),/JOURNAL_STATE/);
 assert.throws(()=>j.recordVerifiedReceipt(alert.alertId,alert.alertSha256),/JOURNAL_STATE/);
 assert.equal(j.status(alert.alertId,alert.alertSha256),'ambiguous');
});
