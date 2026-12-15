import {test} from 'node:test';
import assert from 'node:assert/strict';
import {mkdtempSync,mkdirSync,writeFileSync,rmSync,symlinkSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createHash} from 'node:crypto';
import {verifySupplyChain,collectInventoryDigest} from '../scripts/a09-supply-chain-evidence.mjs';
const sha=b=>createHash('sha256').update(b).digest('hex');
function fixture(t){
 const root=mkdtempSync(join(tmpdir(),'a09-evidence-'));t.after(()=>rmSync(root,{recursive:true,force:true}));
 const manifest={name:'fixture',version:'1.0.0',dependencies:{alpha:'1.0.0'}};
 const lock=JSON.stringify({name:manifest.name,version:manifest.version,lockfileVersion:3,requires:true,packages:{'':manifest,'node_modules/alpha':{version:'1.0.0',resolved:'https://registry.npmjs.org/alpha/-/alpha-1.0.0.tgz',integrity:'sha512-'+Buffer.alloc(64).toString('base64')}}});
 mkdirSync(join(root,'node_modules/alpha'),{recursive:true});
 writeFileSync(join(root,'package.json'),JSON.stringify(manifest));writeFileSync(join(root,'package-lock.json'),lock);
 writeFileSync(join(root,'node_modules/alpha/package.json'),JSON.stringify({name:'alpha',version:'1.0.0'}));writeFileSync(join(root,'node_modules/alpha/index.js'),'export {};');
 const artifactPath=join(root,'artifact.tar');writeFileSync(artifactPath,'synthetic artifact');
 const now=Date.parse('2026-12-15T00:00:00.000Z'),osOutput='libc6:amd64\t2.36-9\tamd64\tinstalled\n';
 const identity={revision:'a'.repeat(40),artifactSha256:sha('synthetic artifact'),lockSha256:sha(lock)};
 const record={...identity,collectedAt:new Date(now-1000).toISOString(),inventorySha256:collectInventoryDigest(root,osOutput)};
 const document={auditReportVersion:2,metadata:{vulnerabilities:{info:0,low:0,moderate:0,high:0,critical:0,total:0}},vulnerabilities:{}};
 return {root,artifactPath,now,osOutput,expectedRevision:identity.revision,expectedArtifactSha256:identity.artifactSha256,expectedLockSha256:identity.lockSha256,audit:{...record,document,exitCode:0},reproduction:{...record,originalBuildId:'build-1',buildId:'build-2'}};
}
test('consistent evidence binds local bytes without claiming trusted provenance',t=>{
 const f=fixture(t),r=verifySupplyChain(f);
 assert.equal(r.npmCount,1);assert.equal(r.osCount,1);assert.equal(r.artifactDigestVerified,true);
 for(const k of ['artifactExtractionBindingVerified','revisionProvenanceVerified','independentBuildVerified','advisoryOriginVerified','osSecurityScanVerified','immutablePinsVerified','provenanceVerified','releaseCertified'])assert.equal(r[k],false);
 assert.deepEqual(r,verifySupplyChain(f));
});
test('artifact and lock mutations fail',t=>{
 const f=fixture(t);writeFileSync(f.artifactPath,'tampered');
 assert.throws(()=>verifySupplyChain(f),/ARTIFACT_DIGEST/);
 writeFileSync(f.artifactPath,'synthetic artifact');writeFileSync(join(f.root,'package-lock.json'),'{}');
 assert.throws(()=>verifySupplyChain(f),/LOCK_DIGEST/);
});
test('installed package and OS changes invalidate evidence',t=>{
 const f=fixture(t);writeFileSync(join(f.root,'node_modules/alpha/index.js'),'changed');
 assert.throws(()=>verifySupplyChain(f),/AUDIT_INVENTORY/);
 writeFileSync(join(f.root,'node_modules/alpha/index.js'),'export {};');
 assert.throws(()=>verifySupplyChain({...f,osOutput:f.osOutput.replace('2.36-9','2.36-10')}),/AUDIT_INVENTORY/);
});
test('evidence revision, artifact, lock and missing records fail closed',t=>{
 const f=fixture(t);
 for(const [key,value] of [['revision','b'.repeat(40)],['artifactSha256','b'.repeat(64)],['lockSha256','b'.repeat(64)]])assert.throws(()=>verifySupplyChain({...f,audit:{...f.audit,[key]:value}}),/EVIDENCE_BINDING/);
 assert.throws(()=>verifySupplyChain({...f,audit:null}),/EVIDENCE_BINDING/);
 assert.throws(()=>verifySupplyChain({...f,reproduction:null}),/EVIDENCE_BINDING/);
});
test('stale, future and malformed timestamps rejected',t=>{
 const f=fixture(t);
 for(const date of [new Date(f.now-86400001).toISOString(),new Date(f.now+1).toISOString()])assert.throws(()=>verifySupplyChain({...f,audit:{...f.audit,collectedAt:date}}),/EVIDENCE_STALE/);
 assert.throws(()=>verifySupplyChain({...f,audit:{...f.audit,collectedAt:'2026-02-30T00:00:00.000Z'}}),/BAD_TIMESTAMP/);
});
test('malformed audit and advisory findings rejected',t=>{
 const f=fixture(t);assert.throws(()=>verifySupplyChain({...f,audit:{...f.audit,document:{}}}),/audit unavailable/);
 f.audit.document.metadata.vulnerabilities.high=1;f.audit.document.metadata.vulnerabilities.total=1;
 f.audit.document.vulnerabilities.alpha={severity:'high'};f.audit.exitCode=1;
 assert.throws(()=>verifySupplyChain(f),/ADVISORIES_PRESENT/);
});
test('reported reproduction must use another build ID and same inventory',t=>{
 const f=fixture(t);
 assert.throws(()=>verifySupplyChain({...f,reproduction:{...f.reproduction,buildId:'build-1'}}),/BUILD_IDENTITY/);
 assert.throws(()=>verifySupplyChain({...f,reproduction:{...f.reproduction,inventorySha256:'0'.repeat(64)}}),/REPRODUCTION_INVENTORY/);
});
test('symlink artifact rejected',t=>{
 const f=fixture(t),link=join(f.root,'link.tar');symlinkSync(f.artifactPath,link);
 assert.throws(()=>verifySupplyChain({...f,artifactPath:link}),/UNSAFE_INPUT/);
});
