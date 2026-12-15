import {test} from 'node:test';
import assert from 'node:assert/strict';
import {mkdtemp,writeFile,rm,symlink,unlink,truncate,mkdir} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createHash,generateKeyPairSync,sign} from 'node:crypto';
import {executePinnedScanner,bindScannerReport,verifyExecutedOsAdvisories} from '../scripts/a09-scanner-execution.mjs';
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
test('a09 scanner rejects forged caller authentication status',()=>{
 assert.throws(()=>bindScannerReport({localProcessExecutionVerified:true},{osAdvisorySignatureVerified:true}),/SCAN_AUTH/);
});
test('a09 scanner refuses symlink inputs',async t=>{
 const f=await fixture(t,'exit 9');await unlink(f.artifactPath);await symlink(f.advisoryDbPath,f.artifactPath);
 await assert.rejects(executePinnedScanner(f),/SCAN_FILE/);
});
test('a09 scanner refuses oversized sparse artifact before reading',async t=>{
 const f=await fixture(t,'exit 9');await truncate(f.artifactPath,256*1024*1024+1);
 await assert.rejects(executePinnedScanner(f),/SCAN_FILE/);
});
test('a09 scanner rejects surviving descendants after successful parent exit',async t=>{
 const f=await fixture(t,'sleep 10 >/dev/null 2>&1 & printf \'{"packages":[]}\'');
 await assert.rejects(executePinnedScanner(f),/SCAN_DESCENDANTS/);
});
test('a09 scanner freezes real output and authenticates exact OS report bytes',async t=>{
 // Executable digest cannot be embedded in its own bytes; the fixture computes
 // the digest of its private executable at runtime, like an actual adapter.
 const f=await fixture(t,'h=$(sha256sum "$0"); h=${h%% *}; printf \'{"format":"shehnat-os-advisories-v1","revision":"'+ 'a'.repeat(40) +'","scannerId":"fixture","scannerSha256":"%s","artifactSha256":"'+hash('artifact')+'","advisoryDbSha256":"'+hash('db')+'","packages":[]}\' "$h"');
 const execution=await executePinnedScanner(f);
 assert.throws(()=>execution.report.packages.push({}),TypeError);
 const {publicKey,privateKey}=generateKeyPairSync('ed25519');
 const anchor={signerId:'scanner',publicKeyPem:publicKey.export({type:'spki',format:'pem'}),spkiSha256:hash(publicKey.export({type:'spki',format:'der'}))};
 const canonical=v=>Array.isArray(v)?v.map(canonical):v&&typeof v==='object'?Object.fromEntries(Object.keys(v).sort().map(k=>[k,canonical(v[k])])):v;
 const makeEnvelope=(record,kind='os-advisory')=>{const bytes=Buffer.from(JSON.stringify(canonical({format:'shehnat-a09-signed-evidence-v1',kind,signerId:anchor.signerId,record})));return {payload:bytes.toString('base64url'),signature:sign(null,bytes,privateKey).toString('base64url')}};
 const policy={...f.policy,anchor};
 const options={scannerPolicy:policy,nowMs:100,envelope:makeEnvelope(execution.report)};
 const r=bindScannerReport(execution,options);assert.equal(r.localScannerReportMatched,true);assert.equal(r.releaseCertified,false);
 assert.throws(()=>bindScannerReport(execution,{...options,envelope:makeEnvelope({...execution.report,packages:[{}]})}),/SIGNED_BINDING/);
 assert.throws(()=>bindScannerReport(execution,{...options,envelope:makeEnvelope(execution.report,'reproduction')}),/SIGNED_BINDING/);
 assert.throws(()=>bindScannerReport({...execution},options),/SCAN_AUTH/);
});

test('a09 scanner integrates actual signed output with complete authenticated supply chain coverage',async t=>{
 const {collectInventoryDigest}=await import('../scripts/a09-supply-chain-evidence.mjs');
 const root=await mkdtemp(join(tmpdir(),'a09-integrated-scan-'));t.after(()=>rm(root,{recursive:true,force:true}));
 const manifest={name:'fixture',version:'1.0.0',dependencies:{alpha:'1.0.0'}};
 const lock=JSON.stringify({name:manifest.name,version:manifest.version,lockfileVersion:3,requires:true,packages:{'':manifest,'node_modules/alpha':{version:'1.0.0',resolved:'https://registry.npmjs.org/alpha/-/alpha-1.0.0.tgz',integrity:'sha512-'+Buffer.alloc(64).toString('base64')}}});
 await mkdir(join(root,'node_modules/alpha'),{recursive:true});
 await writeFile(join(root,'package.json'),JSON.stringify(manifest));await writeFile(join(root,'package-lock.json'),lock);
 await writeFile(join(root,'node_modules/alpha/package.json'),JSON.stringify({name:'alpha',version:'1.0.0'}));await writeFile(join(root,'node_modules/alpha/index.js'),'export {};');
 const osOutput='libc6:amd64\t2.36-9\tamd64\tinstalled\n',nowMs=Date.parse('2026-12-15T00:00:00.000Z');
 const record={revision:'a'.repeat(40),artifactSha256:hash('artifact'),lockSha256:hash(lock),inventorySha256:collectInventoryDigest(root,osOutput),collectedAt:new Date(nowMs-1000).toISOString()};
 const canonical=v=>Array.isArray(v)?v.map(canonical):v&&typeof v==='object'?Object.fromEntries(Object.keys(v).sort().map(k=>[k,canonical(v[k])])):v;
 function signer(signerId){
  const {publicKey,privateKey}=generateKeyPairSync('ed25519');
  const anchor={signerId,publicKeyPem:publicKey.export({type:'spki',format:'pem'}),spkiSha256:hash(publicKey.export({type:'spki',format:'der'}))};
  return {anchor,envelope(kind,record){const b=Buffer.from(JSON.stringify(canonical({format:'shehnat-a09-signed-evidence-v1',kind,signerId,record})));return {payload:b.toString('base64url'),signature:sign(null,b,privateKey).toString('base64url')}}};
 }
 const auditSigner=signer('audit'),reproSigner=signer('reproduction'),scannerSigner=signer('scanner');
 const audit={...record,document:{auditReportVersion:2,metadata:{vulnerabilities:{info:0,low:0,moderate:0,high:0,critical:0,total:0}},vulnerabilities:{}},exitCode:0};
 const reproduction={...record,originalBuildId:'build-1',buildId:'build-2'};
 async function run(packages){
  const report={...record,format:'shehnat-os-advisories-v1',scannerId:'fixture',scannerSha256:'PLACEHOLDER',advisoryDbSha256:hash('db'),advisoryDbCollectedAt:record.collectedAt,complete:true,exitCode:0,packages};
  const f=await fixture(t,'h=$(sha256sum "$0"); h=${h%% *}; printf \''+JSON.stringify(report).replace('PLACEHOLDER','%s')+'\' "$h"');
  f.policy.maxOutputBytes=8192;
  const execution=await executePinnedScanner(f);
  const supplyChain={input:{root,artifactPath:f.artifactPath,osOutput,expectedRevision:record.revision,expectedArtifactSha256:record.artifactSha256,expectedLockSha256:record.lockSha256,audit,reproduction},envelopes:{audit:auditSigner.envelope('audit',audit),reproduction:reproSigner.envelope('reproduction',reproduction)},trustPolicy:{audit:auditSigner.anchor,reproduction:reproSigner.anchor}};
  const options={supplyChain,envelope:scannerSigner.envelope('os-advisory',execution.report),scannerPolicy:{...f.policy,anchor:scannerSigner.anchor},nowMs,maxAgeMs:60000};
  return {execution,options};
 }
 const {execution,options}=await run([{name:'libc6:amd64',version:'2.36-9',architecture:'amd64',status:'scanned',advisories:[]}]);
 const r=verifyExecutedOsAdvisories(execution,options);assert.equal(r.reportedOsCoverageVerified,true);assert.equal(r.localScannerReportMatched,true);assert.equal(r.releaseCertified,false);
 assert.throws(()=>verifyExecutedOsAdvisories({...execution},options),/SCAN_AUTH/);
 assert.throws(()=>verifyExecutedOsAdvisories(execution,{...options,nowMs:nowMs+86400000}),/STALE/);
 assert.throws(()=>verifyExecutedOsAdvisories(execution,{...options,envelope:scannerSigner.envelope('os-advisory',{...execution.report,packages:[]})}),/SIGNED_BINDING/);
 const incomplete=await run([]);assert.throws(()=>verifyExecutedOsAdvisories(incomplete.execution,incomplete.options),/OS_COVERAGE/);
 const unqualified=await run([{name:'libc6',version:'2.36-9',architecture:'amd64',status:'scanned',advisories:[]}]);assert.throws(()=>verifyExecutedOsAdvisories(unqualified.execution,unqualified.options),/OS_COVERAGE/);
});
