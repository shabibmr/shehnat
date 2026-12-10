import {mkdtemp,rm,writeFile,readFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {evidenceStore} from '../../dist/kyc-evidence.js';
// Test-only scanner stub: consumes stdin and returns clean. Not a ClamAV test.
export async function syntheticEvidence(){
 const dir=await mkdtemp(join(tmpdir(),'shehnat-ci-evidence-'));
 const scanner=join(dir,'scanner');
 await writeFile(scanner,'#!/bin/sh\ncat >/dev/null\nexit 0\n',{mode:0o700});
 process.env.KYC_STORAGE_DIR=dir;process.env.KYC_CLAMSCAN_PATH=scanner;
 const store=evidenceStore();
 const bytes=Buffer.from('%PDF-1.4\nSynthetic CI evidence only\n%%EOF\n');
 return {bytes,dir,store,async corrupt(storageKey){const p=join(dir,storageKey);const data=await readFile(p);data[data.length-1]^=1;await writeFile(p,data)},async close(){delete process.env.KYC_STORAGE_DIR;delete process.env.KYC_CLAMSCAN_PATH;await rm(dir,{recursive:true,force:true})}};
}
