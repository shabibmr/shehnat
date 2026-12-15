import {test} from 'node:test';
import assert from 'node:assert/strict';
import {mkdtemp,writeFile,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createHash} from 'node:crypto';
import {executePinnedScanner,bindScannerReport} from '../scripts/a09-scanner-execution.mjs';
const hash=b=>createHash('sha256').update(b).digest('hex');
async function fixture(t,body){
 const root=await mkdtemp(join(tmpdir(),'a09-scanner-test-'));t.after(()=>rm(root,{recursive:true,force:true}));
 const executable=join(root,'scanner'),artifactPath=join(root,'artifact'),advisoryDbPath=join(root,'db');
 const scanner='#!/bin/sh\n'+body+'\n';
 await writeFile(executable,scanner,{mode:0o700});await writeFile(artifactPath,'artifact');await writeFile(advisoryDbPath,'db');
 const policy={scannerId:'fixture',executable,scannerSha256:hash(scanner),artifactSha256:hash('artifact'),advisoryDbSha256:hash('db'),timeoutMs:2000,maxOutputBytes:1024};
 return {policy,artifactPath,advisoryDbPath,revision:'a'.repeat(40)};
}
test('a09 scanner actually executes pinned local adapter with sanitized environment',async t=>{
 const f=await fixture(t,'test -z "$GITHUB_TOKEN" || exit 9; test "$1" = "--artifact" || exit 8; test "$(cat "$2")" = artifact || exit 7; printf \'{"packages":[]}\'');
 const r=await executePinnedScanner(f);assert.deepEqual(r.report,{packages:[]});assert.equal(r.localProcessExecutionVerified,true);assert.equal(r.releaseCertified,false);
});
test('a09 scanner rejects executable and artifact pin mismatch before launch',async t=>{
 const f=await fixture(t,'exit 9');f.policy.scannerSha256='0'.repeat(64);await assert.rejects(executePinnedScanner(f),/SCAN_DIGEST/);
});
test('a09 scanner rejects nonzero exit',async t=>{const f=await fixture(t,'exit 2');await assert.rejects(executePinnedScanner(f),/SCAN_EXIT/)});
test('a09 scanner kills timed-out process group',async t=>{const f=await fixture(t,'sleep 10');f.policy.timeoutMs=100;await assert.rejects(executePinnedScanner(f),/SCAN_TIMEOUT/)});
test('a09 scanner bounds output',async t=>{const f=await fixture(t,'while :; do echo 1234567890; done');await assert.rejects(executePinnedScanner(f),/SCAN_OUTPUT_LIMIT/)});
test('a09 scanner rejects malformed JSON',async t=>{const f=await fixture(t,'echo invalid');await assert.rejects(executePinnedScanner(f),/SCAN_JSON/)});
test('a09 scanner binds local report without claiming independent provenance',()=>{
 const report={revision:'r',artifactSha256:'a',scannerId:'s',scannerSha256:'h',advisoryDbSha256:'d'};
 const execution={...report,report,localProcessExecutionVerified:true};
 const authenticated={revision:'r',artifactSha256:'a',osAdvisorySignatureVerified:true};
 assert.equal(bindScannerReport(execution,authenticated,report).scannerExecutionVerified,false);
 assert.throws(()=>bindScannerReport(execution,authenticated,{...report,artifactSha256:'b'}),/SCAN_BINDING/);
});
