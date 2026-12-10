// Synthetic, non-malicious EICAR test signature; never use actual malware.
import assert from 'node:assert/strict';
import {mkdtemp, readdir, rm, readFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {randomBytes} from 'node:crypto';
import {evidenceStore} from '../dist/kyc-evidence.js';

const dir=await mkdtemp(join(tmpdir(),'shehnat-scanner-smoke-'));
try {
 const env={KYC_STORAGE_DIR:dir,KYC_ENCRYPTION_KEY_HEX:randomBytes(32).toString('hex'),KYC_ENCRYPTION_KEY_ID:'synthetic-probe',KYC_CLAMSCAN_PATH:process.env.KYC_CLAMSCAN_PATH||'/usr/bin/clamscan'};
 const store=evidenceStore(env);
 const clean=Buffer.from('%PDF-1.4\nSHEHNAT synthetic scanner probe\n%%EOF\n');
 const saved=await store.save(clean,'application/pdf');
 assert.deepEqual(await store.read(saved.storageKey,saved.keyId,saved.sha256),clean);
 assert.equal((await readFile(join(dir,saved.storageKey))).includes(clean),false);
 await store.remove(saved.storageKey);
 // Standard EICAR harmless antivirus test file, scanned directly at the storage boundary.
 const eicar=Buffer.from('X5O!P%@AP[4\\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*','ascii');
 assert.equal(eicar.length,68);
 await assert.rejects(store.save(eicar,'application/pdf'),e=>e.statusCode===422&&e.code==='unsafe_document');
 assert.deepEqual(await readdir(dir),[]);
 const unavailable=evidenceStore({...env,KYC_CLAMSCAN_PATH:join(dir,'nonexistent-scanner')});
 await assert.rejects(unavailable.save(clean,'application/pdf'),e=>e.statusCode===503&&e.code==='scanner_unavailable');
 assert.deepEqual(await readdir(dir),[]);
 console.log('PASS: real ClamAV clean and EICAR rejection, encryption round trip, missing scanner fail-closed, no rejected artifacts');
} finally {await rm(dir,{recursive:true,force:true});}
