import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtemp,writeFile,readdir,rm,readFile,lstat} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {evidenceStore} from '../dist/kyc-evidence.js';

test('scanner exit status controls persistence and rejection',async()=>{
 const root=await mkdtemp(join(tmpdir(),'shehnat-scanner-test-'));
 const storage=await mkdtemp(join(tmpdir(),'shehnat-storage-test-'));
 try {
  const scanner=join(root,'scanner');
  const env={KYC_STORAGE_DIR:storage,KYC_ENCRYPTION_KEY_HEX:'ab'.repeat(32),KYC_ENCRYPTION_KEY_ID:'test',KYC_CLAMSCAN_PATH:scanner};
  const bytes=Buffer.from('%PDF-1.4\nSynthetic evidence\n');
  const store=evidenceStore(env);
  for(const [exit,status,code] of [[1,422,'unsafe_document'],[2,503,'scanner_unavailable']]){
   await writeFile(scanner,'#!/bin/sh\ncat >/dev/null\nexit '+exit+'\n',{mode:0o700});
   await assert.rejects(store.save(bytes,'application/pdf'),e=>e.statusCode===status&&e.code===code);
   assert.deepEqual(await readdir(storage),[]);
  }
  await assert.rejects(evidenceStore({...env,KYC_CLAMSCAN_PATH:join(root,'absent')}).save(bytes,'application/pdf'),e=>e.statusCode===503&&e.code==='scanner_unavailable');
  assert.deepEqual(await readdir(storage),[]);
  await writeFile(scanner,'#!/bin/sh\ncat >/dev/null\nexit 0\n',{mode:0o700});
  const saved=await store.save(bytes,'application/pdf');
  assert.deepEqual(await store.read(saved.storageKey,saved.keyId,saved.sha256),bytes);
  const file=join(storage,saved.storageKey);
  assert.equal((await lstat(file)).mode&0o777,0o600);
  const ciphertext=await readFile(file);
  assert.equal(ciphertext.includes(bytes),false);
  await assert.rejects(store.read(saved.storageKey,'wrong-key-id',saved.sha256),e=>e.statusCode===503&&e.code==='evidence_key_unavailable');
  const wrongStore=evidenceStore({...env,KYC_ENCRYPTION_KEY_HEX:'cd'.repeat(32)});
  await assert.rejects(wrongStore.read(saved.storageKey,saved.keyId,saved.sha256),e=>e.statusCode===503&&e.code==='evidence_corrupt');
  await assert.rejects(store.read(saved.storageKey,saved.keyId,'0'.repeat(64)),e=>e.statusCode===503&&e.code==='evidence_corrupt');
  assert.deepEqual(await store.read(saved.storageKey,saved.keyId,saved.sha256),bytes);
  const tampered=Buffer.from(ciphertext);tampered[12]^=1;
  await writeFile(file,tampered);
  await assert.rejects(store.read(saved.storageKey,saved.keyId,saved.sha256),e=>e.statusCode===503&&e.code==='evidence_corrupt');
  await store.remove(saved.storageKey);
  assert.deepEqual(await readdir(storage),[]);
 } finally {await Promise.all([rm(root,{recursive:true,force:true}),rm(storage,{recursive:true,force:true})]);}
});
