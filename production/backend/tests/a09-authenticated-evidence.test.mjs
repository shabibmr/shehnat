import {test} from 'node:test';
import assert from 'node:assert/strict';
import {generateKeyPairSync,createHash,sign} from 'node:crypto';
import {authenticateRecord,verifyAuthenticatedSupplyChain} from '../scripts/a09-authenticated-evidence.mjs';
const canonical=v=>Array.isArray(v)?v.map(canonical):v!==null&&typeof v==='object'?Object.fromEntries(Object.keys(v).sort().map(k=>[k,canonical(v[k])])):v;
function identity(signerId){
 const {publicKey,privateKey}=generateKeyPairSync('ed25519');
 return {privateKey,anchor:{signerId,publicKeyPem:publicKey.export({type:'spki',format:'pem'}),spkiSha256:createHash('sha256').update(publicKey.export({type:'spki',format:'der'})).digest('hex')}};
}
function envelope(who,kind,record){
 const payload=Buffer.from(JSON.stringify(canonical({format:'shehnat-a09-signed-evidence-v1',kind,signerId:who.anchor.signerId,record})));
 return {payload:payload.toString('base64url'),signature:sign(null,payload,who.privateKey).toString('base64url')};
}
const record={revision:'a'.repeat(40),artifactSha256:'b'.repeat(64),inventorySha256:'c'.repeat(64),lockSha256:'d'.repeat(64),collectedAt:'2026-12-15T00:00:00.000Z'};
test('a09 authenticates exact record with configured Ed25519 trust anchor',()=>{
 const who=identity('audit');const result=authenticateRecord({kind:'audit',record,envelope:envelope(who,'audit',record),anchor:who.anchor});
 assert.equal(result.signerId,'audit');assert.equal(result.spkiSha256,who.anchor.spkiSha256);assert.match(result.payloadSha256,/^[a-f0-9]{64}$/);
});
test('a09 rejects attacker key and wrong trust fingerprint',()=>{
 const trusted=identity('audit'),attacker=identity('audit'),env=envelope(attacker,'audit',record);
 assert.throws(()=>authenticateRecord({kind:'audit',record,envelope:env,anchor:trusted.anchor}),/SIGNATURE/);
 assert.throws(()=>authenticateRecord({kind:'audit',record,envelope:env,anchor:{...attacker.anchor,spkiSha256:'0'.repeat(64)}}),/TRUST_KEY/);
});
test('a09 rejects changed artifact, revision, inventory, lock and timestamp',()=>{
 const who=identity('audit'),env=envelope(who,'audit',record);
 for(const k of Object.keys(record))assert.throws(()=>authenticateRecord({kind:'audit',record:{...record,[k]:'changed'},envelope:env,anchor:who.anchor}),/SIGNED_BINDING/);
});
test('a09 rejects role and signer relabeling',()=>{
 const who=identity('audit'),env=envelope(who,'audit',record);
 assert.throws(()=>authenticateRecord({kind:'reproduction',record,envelope:env,anchor:who.anchor}),/SIGNED_BINDING/);
 assert.throws(()=>authenticateRecord({kind:'audit',record,envelope:env,anchor:{...who.anchor,signerId:'other'}}),/SIGNED_BINDING/);
});
test('a09 rejects tampered bytes, malformed encoding and embedded trust',()=>{
 const who=identity('audit'),env=envelope(who,'audit',record);
 const payload=Buffer.from(env.payload,'base64url');payload[0]^=1;
 for(const bad of [{...env,payload:payload.toString('base64url')},{...env,signature:Buffer.alloc(64).toString('base64url')}])assert.throws(()=>authenticateRecord({kind:'audit',record,envelope:bad,anchor:who.anchor}),/SIGNATURE/);
 assert.throws(()=>authenticateRecord({kind:'audit',record,envelope:{...env,payload:env.payload+'='},anchor:who.anchor}),/ENCODING/);
 assert.throws(()=>authenticateRecord({kind:'audit',record,envelope:{...env,key:who.anchor},anchor:who.anchor}),/ENVELOPE/);
});
test('a09 rejects same key across evidence roles',()=>{
 const who=identity('audit'),other={...who,anchor:{...who.anchor,signerId:'builder'}};
 assert.throws(()=>verifyAuthenticatedSupplyChain({input:{audit:record,reproduction:record},envelopes:{audit:envelope(who,'audit',record),reproduction:envelope(other,'reproduction',record)},trustPolicy:{audit:who.anchor,reproduction:other.anchor}}),/SIGNER_SEPARATION/);
});
test('a09 signatures cannot bypass local consistency checks',()=>{
 const a=identity('audit'),b=identity('builder');
 assert.throws(()=>verifyAuthenticatedSupplyChain({input:{audit:record,reproduction:record},envelopes:{audit:envelope(a,'audit',record),reproduction:envelope(b,'reproduction',record)},trustPolicy:{audit:a.anchor,reproduction:b.anchor}}),/EXPECTED_IDENTITY/);
});

import {mkdtempSync,mkdirSync,writeFileSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {collectInventoryDigest} from '../scripts/a09-supply-chain-evidence.mjs';
function signedFixture(t){
 const root=mkdtempSync(join(tmpdir(),'a09-signed-'));t.after(()=>rmSync(root,{recursive:true,force:true}));
 const manifest={name:'fixture',version:'1.0.0',dependencies:{alpha:'1.0.0'}};
 const lock=JSON.stringify({name:manifest.name,version:manifest.version,lockfileVersion:3,requires:true,packages:{'':manifest,'node_modules/alpha':{version:'1.0.0',resolved:'https://registry.npmjs.org/alpha/-/alpha-1.0.0.tgz',integrity:'sha512-'+Buffer.alloc(64).toString('base64')}}});
 mkdirSync(join(root,'node_modules/alpha'),{recursive:true});
 writeFileSync(join(root,'package.json'),JSON.stringify(manifest));
 writeFileSync(join(root,'package-lock.json'),lock);
 writeFileSync(join(root,'node_modules/alpha/package.json'),JSON.stringify({name:'alpha',version:'1.0.0'}));
 writeFileSync(join(root,'node_modules/alpha/index.js'),'export {};');
 const artifactPath=join(root,'artifact.tar'),artifact='synthetic artifact';
 writeFileSync(artifactPath,artifact);
 const sha=v=>createHash('sha256').update(v).digest('hex');
 const now=Date.parse('2026-12-15T00:00:00.000Z'),osOutput='libc6:amd64\t2.36-9\tamd64\tinstalled\n';
 const common={revision:'a'.repeat(40),artifactSha256:sha(artifact),lockSha256:sha(lock),inventorySha256:collectInventoryDigest(root,osOutput),collectedAt:new Date(now-1000).toISOString()};
 const input={root,artifactPath,now,osOutput,expectedRevision:common.revision,expectedArtifactSha256:common.artifactSha256,expectedLockSha256:common.lockSha256,audit:{...common,document:{auditReportVersion:2,metadata:{vulnerabilities:{info:0,low:0,moderate:0,high:0,critical:0,total:0}},vulnerabilities:{}},exitCode:0},reproduction:{...common,originalBuildId:'build-1',buildId:'build-2'}};
 const a=identity('audit'),b=identity('builder');
 return {input,args:()=>({input,envelopes:{audit:envelope(a,'audit',input.audit),reproduction:envelope(b,'reproduction',input.reproduction)},trustPolicy:{audit:a.anchor,reproduction:b.anchor}})};
}
test('a09 full signed fixture verifies actual local artifact lock and inventory without release claims',t=>{
 const f=signedFixture(t),r=verifyAuthenticatedSupplyChain(f.args());
 for(const k of ['auditSignatureVerified','reproductionSignatureVerified','artifactDigestVerified','lockDigestVerified','localNpmInventoryVerified','configuredSignerSeparationVerified'])assert.equal(r[k],true);
 for(const k of ['trustedTimestampVerified','independentBuildVerified','provenanceVerified','releaseCertified','persistentReplayPreventionVerified','osSecurityScanVerified'])assert.equal(r[k],false);
 assert.equal(r.replayMode,'read-only-reverification');
});
test('a09 correctly signed stale and future records fail freshness',t=>{
 const f=signedFixture(t);
 for(const kind of ['audit','reproduction']){
  const prior=f.input[kind].collectedAt;
  for(const ms of [f.input.now-86400001,f.input.now+1]){
   f.input[kind].collectedAt=new Date(ms).toISOString();
   assert.throws(()=>verifyAuthenticatedSupplyChain(f.args()),/EVIDENCE_STALE/);
  }
  f.input[kind].collectedAt=prior;
 }
});
test('a09 repeated read-only verification rechecks freshness and actual bytes',t=>{
 const f=signedFixture(t),args=f.args();
 assert.deepEqual(verifyAuthenticatedSupplyChain(args),verifyAuthenticatedSupplyChain(args));
 f.input.now+=86400000;
 assert.throws(()=>verifyAuthenticatedSupplyChain(args),/EVIDENCE_STALE/);
 f.input.now-=86400000;
 writeFileSync(f.input.artifactPath,'changed');
 assert.throws(()=>verifyAuthenticatedSupplyChain(args),/ARTIFACT_DIGEST/);
});
test('a09 signed fixture rejects locally changed installed package',t=>{
 const f=signedFixture(t),args=f.args();
 writeFileSync(join(f.input.root,'node_modules/alpha/index.js'),'changed');
 assert.throws(()=>verifyAuthenticatedSupplyChain(args),/AUDIT_INVENTORY/);
});
test('a09 rejects accessors and serialization hooks without invoking them',()=>{
 const who=identity('audit'),env=envelope(who,'audit',record);
 let invoked=false;
 const hostile={...record,get extra(){invoked=true;return 1}};
 assert.throws(()=>authenticateRecord({kind:'audit',record:hostile,envelope:env,anchor:who.anchor}),/RECORD_JSON/);
 assert.equal(invoked,false);
 assert.throws(()=>authenticateRecord({kind:'audit',record:{...record,toJSON(){invoked=true;return record}},envelope:env,anchor:who.anchor}),/RECORD_JSON/);
 assert.equal(invoked,false);
});

import {verifyAuthenticatedOsAdvisories} from '../scripts/a09-os-advisory-evidence.mjs';
function osFixture(t){
 const f=signedFixture(t),scanner=identity('os-scanner');
 const scannerPolicy={anchor:scanner.anchor,scannerId:'fixture-scanner',scannerSha256:'e'.repeat(64),advisoryDbSha256:'f'.repeat(64)};
 const {revision,artifactSha256,lockSha256,inventorySha256,collectedAt}=f.input.audit;
 const report={format:'shehnat-os-advisories-v1',scannerId:scannerPolicy.scannerId,scannerSha256:scannerPolicy.scannerSha256,advisoryDbSha256:scannerPolicy.advisoryDbSha256,revision,artifactSha256,lockSha256,inventorySha256,collectedAt,advisoryDbCollectedAt:collectedAt,complete:true,exitCode:0,packages:[{name:'libc6:amd64',version:'2.36-9',architecture:'amd64',status:'scanned',advisories:[]}]};
 return {f,report,scannerPolicy,args:()=>({supplyChain:f.args(),report,envelope:envelope(scanner,'os-advisory',report),scannerPolicy,nowMs:f.input.now,maxAgeMs:86400000})};
}
test('a09 authenticates full reported OS coverage without claiming scanner execution',t=>{
 const x=osFixture(t),r=verifyAuthenticatedOsAdvisories(x.args());
 assert.equal(r.osAdvisorySignatureVerified,true);assert.equal(r.reportedOsCoverageVerified,true);
 for(const k of ['scannerExecutionVerified','osSecurityScanVerified','advisoryOriginVerified','provenanceVerified','releaseCertified'])assert.equal(r[k],false);
});
test('a09 rejects signed OS scanner and advisory database substitutions',t=>{
 const x=osFixture(t);
 for(const k of ['scannerId','scannerSha256','advisoryDbSha256']){
  const old=x.report[k];x.report[k]='wrong';
  assert.throws(()=>verifyAuthenticatedOsAdvisories(x.args()),/OS_SCANNER_IDENTITY/);x.report[k]=old;
 }
});
test('a09 rejects signed OS incomplete coverage and wrong installed version',t=>{
 const x=osFixture(t),row=x.report.packages[0];
 for(const rows of [[],[row,row],[{...row,version:'wrong'}]]){
  x.report.packages=rows;assert.throws(()=>verifyAuthenticatedOsAdvisories(x.args()),/OS_COVERAGE/);
 }
 x.report.packages=[{...row,status:'unknown'}];assert.throws(()=>verifyAuthenticatedOsAdvisories(x.args()),/OS_INCOMPLETE/);
});
test('a09 rejects signed OS advisories and failed scans',t=>{
 const x=osFixture(t);x.report.packages[0].advisories=['CVE-fixture'];
 assert.throws(()=>verifyAuthenticatedOsAdvisories(x.args()),/OS_ADVISORIES_PRESENT/);
 x.report.packages[0].advisories=[];x.report.exitCode=1;
 assert.throws(()=>verifyAuthenticatedOsAdvisories(x.args()),/OS_INCOMPLETE/);
});
test('a09 rejects signed stale OS advisory database and future scan',t=>{
 const x=osFixture(t);x.report.advisoryDbCollectedAt=new Date(x.f.input.now-86400001).toISOString();
 assert.throws(()=>verifyAuthenticatedOsAdvisories(x.args()),/OS_STALE/);
 x.report.advisoryDbCollectedAt=x.report.collectedAt;x.report.collectedAt=new Date(x.f.input.now+1).toISOString();
 assert.throws(()=>verifyAuthenticatedOsAdvisories(x.args()),/OS_STALE/);
});
test('a09 rejects OS report for different artifact even when validly signed',t=>{
 const x=osFixture(t);x.report.artifactSha256='0'.repeat(64);
 assert.throws(()=>verifyAuthenticatedOsAdvisories(x.args()),/OS_BINDING/);
});

import {verifyArtifactProvenance} from '../scripts/a09-artifact-provenance.mjs';
function provenanceFixture(t){
 const f=signedFixture(t),builder=identity('provenance'),workflowFile=join(f.input.root,'build.yml');
 const workflow='name: synthetic build\n';writeFileSync(workflowFile,workflow);
 const policy={anchor:builder.anchor,repository:'shabibmr/shehnat',workflowPath:'.github/workflows/build.yml',workflowRevision:'b'.repeat(40),workflowSha256:createHash('sha256').update(workflow).digest('hex'),sourceRevision:f.input.expectedRevision,runId:'123456',runAttempt:'1',builderImageSha256:'e'.repeat(64)};
 const {anchor,...fields}=policy;
 const record={...fields,format:'shehnat-artifact-provenance-v1',artifactSha256:f.input.expectedArtifactSha256,lockSha256:f.input.expectedLockSha256,inventorySha256:f.input.audit.inventorySha256,collectedAt:f.input.audit.collectedAt};
 return {f,record,policy,workflowFile,args:()=>({supplyChain:f.args(),record,envelope:envelope(builder,'artifact-provenance',record),policy,workflowFile,nowMs:f.input.now,maxAgeMs:86400000})};
}
test('a09 signed provenance binds exact configured workflow source run and local bytes',t=>{
 const x=provenanceFixture(t),r=verifyArtifactProvenance(x.args());
 for(const k of ['provenanceSignatureVerified','configuredWorkflowIdentityVerified','localWorkflowDigestVerified','configuredSourceIdentityVerified','reportedBuilderImageDigestBound'])assert.equal(r[k],true);
 for(const k of ['ciProviderRunVerified','sourceCheckoutVerified','builderImageVerified','immutablePinsVerified','provenanceVerified','releaseCertified'])assert.equal(r[k],false);
});
test('a09 signed provenance rejects substituted repository workflow revision run and image',t=>{
 const x=provenanceFixture(t);
 for(const k of ['repository','workflowPath','workflowRevision','workflowSha256','sourceRevision','runId','runAttempt','builderImageSha256']){
  const old=x.record[k];x.record[k]='wrong';
  assert.throws(()=>verifyArtifactProvenance(x.args()),/PROVENANCE_IDENTITY/);x.record[k]=old;
 }
});
test('a09 signed provenance rejects changed artifact lock and inventory',t=>{
 const x=provenanceFixture(t);
 for(const k of ['artifactSha256','lockSha256','inventorySha256']){
  const old=x.record[k];x.record[k]='0'.repeat(64);
  assert.throws(()=>verifyArtifactProvenance(x.args()),/PROVENANCE_BINDING/);x.record[k]=old;
 }
});
test('a09 provenance rejects changed workflow bytes',t=>{
 const x=provenanceFixture(t);writeFileSync(x.workflowFile,'changed');
 assert.throws(()=>verifyArtifactProvenance(x.args()),/WORKFLOW_DIGEST/);
});
test('a09 provenance rejects signed stale or future build evidence',t=>{
 const x=provenanceFixture(t);
 for(const ms of [x.f.input.now-86400001,x.f.input.now+1]){
  x.record.collectedAt=new Date(ms).toISOString();
  assert.throws(()=>verifyArtifactProvenance(x.args()),/PROVENANCE_TIME/);
 }
});
test('a09 provenance rejects mutable source references even if signed',t=>{
 const x=provenanceFixture(t);x.policy.workflowRevision='main';x.record.workflowRevision='main';
 assert.throws(()=>verifyArtifactProvenance(x.args()),/PROVENANCE_POLICY/);
});

const lifecycleEntry=(anchor,kind,now,overrides={})=>({anchor,kinds:[kind],validFromMs:now-10000,validUntilMs:now+10000,revokedAtMs:null,...overrides});
function lifecycleSupply(args){
 const {audit,reproduction}=args.trustPolicy,now=args.input.now;
 return {...args,trustPolicy:{...args.trustPolicy,trustEntries:[lifecycleEntry(audit,'audit',now),lifecycleEntry(reproduction,'reproduction',now)],keyFingerprints:{audit:audit.spkiSha256,reproduction:reproduction.spkiSha256}}};
}
test('a09 audit and reproduction lifecycle verifies full fixture and fails closed despite valid pins',t=>{
 const args=lifecycleSupply(signedFixture(t).args()),r=verifyAuthenticatedSupplyChain(args);
 assert.equal(r.auditSigner.configuredKeyLifecycleVerified,true);assert.equal(r.reproductionSigner.configuredKeyLifecycleVerified,true);
 for(const i of [0,1]){
  const entry=args.trustPolicy.trustEntries[i];
  for(const [overrides,error] of [[{revokedAtMs:args.input.now},/TRUST_REVOKED/],[{validUntilMs:args.input.now},/TRUST_EXPIRED/],[{kinds:['alert-receipt']},/TRUST_PURPOSE/]]){
   args.trustPolicy.trustEntries[i]={...entry,...overrides};assert.throws(()=>verifyAuthenticatedSupplyChain(args),error);
  }
  args.trustPolicy.trustEntries[i]=entry;
 }
 args.trustPolicy.keyFingerprints.audit='0'.repeat(64);assert.throws(()=>verifyAuthenticatedSupplyChain(args),/TRUST_UNKNOWN_KEY/);
 args.trustPolicy.trustEntries=null;assert.throws(()=>verifyAuthenticatedSupplyChain(args),/TRUST_ENTRIES/);
});
test('a09 lifecycle audit rotation and signer separation remain enforced',t=>{
 const args=lifecycleSupply(signedFixture(t).args()),next=identity('audit'),now=args.input.now;
 args.trustPolicy.trustEntries.push(lifecycleEntry(next.anchor,'audit',now));
 args.trustPolicy.keyFingerprints.audit=next.anchor.spkiSha256;args.envelopes.audit=envelope(next,'audit',args.input.audit);
 assert.equal(verifyAuthenticatedSupplyChain(args).auditSigner.spkiSha256,next.anchor.spkiSha256);
 const other=identity('builder');args.trustPolicy.trustEntries.push(lifecycleEntry(other.anchor,'audit',now));
 args.trustPolicy.keyFingerprints.audit=other.anchor.spkiSha256;args.envelopes.audit=envelope(other,'audit',args.input.audit);
 assert.throws(()=>verifyAuthenticatedSupplyChain(args),/SIGNER_SEPARATION/);
});
test('a09 OS advisory lifecycle forbids pinned fallback',t=>{
 const x=osFixture(t),args=x.args(),anchor=args.scannerPolicy.anchor;
 args.supplyChain=lifecycleSupply(args.supplyChain);
 Object.assign(args.scannerPolicy,{trustEntries:[lifecycleEntry(anchor,'os-advisory',args.nowMs)],keyFingerprint:anchor.spkiSha256});
 assert.equal(verifyAuthenticatedOsAdvisories(args).osAdvisorySigner.configuredKeyLifecycleVerified,true);
 args.scannerPolicy.trustEntries[0].revokedAtMs=args.nowMs;assert.throws(()=>verifyAuthenticatedOsAdvisories(args),/TRUST_REVOKED/);
});
test('a09 artifact provenance lifecycle forbids pinned fallback',t=>{
 const x=provenanceFixture(t),args=x.args(),anchor=args.policy.anchor;
 args.supplyChain=lifecycleSupply(args.supplyChain);
 Object.assign(args.policy,{trustEntries:[lifecycleEntry(anchor,'artifact-provenance',args.nowMs)],keyFingerprint:anchor.spkiSha256});
 assert.equal(verifyArtifactProvenance(args).provenanceSigner.configuredKeyLifecycleVerified,true);
 args.policy.trustEntries[0].validUntilMs=args.nowMs;assert.throws(()=>verifyArtifactProvenance(args),/TRUST_EXPIRED/);
});
