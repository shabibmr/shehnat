#!/usr/bin/env node
/** Offline evidence consistency verifier. Not a signature or attestation verifier. */
import {createHash} from 'node:crypto';
import {readFileSync,lstatSync} from 'node:fs';
import {resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {inspectLockfile,inspectAuditResult} from './dependency-preflight.mjs';
import {inspectInstalledArtifacts,parseDpkgInventory} from './installed-artifact-inventory.mjs';

const hash=b=>createHash('sha256').update(b).digest('hex');
const hex=v=>typeof v==='string'&&/^[0-9a-f]{64}$/.test(v);
const commit=v=>typeof v==='string'&&/^[0-9a-f]{40}$/.test(v);
const object=v=>v!==null&&typeof v==='object'&&!Array.isArray(v);
const check=(ok,code)=>{if(!ok)throw new Error(code)};
const sorted=v=>Array.isArray(v)?v.map(sorted):object(v)?Object.fromEntries(Object.keys(v).sort().map(k=>[k,sorted(v[k])])):v;
const fingerprint=v=>hash(JSON.stringify(sorted(v)));
const safeInt=v=>Number.isSafeInteger(v)&&v>=0;
function regular(path){
 const st=lstatSync(path);
 check(st.isFile()&&!st.isSymbolicLink(),'UNSAFE_INPUT');
 return readFileSync(path);
}
function inventoryIdentity(npm,os,lockSha256){
 check(npm.format==='shehnat-installed-npm-inventory'&&npm.mode==='runtime'&&npm.lockSha256===lockSha256,'NPM_IDENTITY');
 check(Array.isArray(npm.components)&&npm.components.length===npm.componentCount&&npm.componentCount>0,'NPM_EMPTY');
 check(os.format==='shehnat-dpkg-installed-inventory'&&Array.isArray(os.components)&&os.components.length===os.componentCount&&os.componentCount>0,'OS_EMPTY');
 for(const c of npm.components)check(hex(c.contentSha256)&&safeInt(c.fileCount)&&c.fileCount>0&&safeInt(c.byteCount),'NPM_CONTENT');
 return fingerprint({npm,os});
}
function timestamp(v){
 check(typeof v==='string'&&/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$/.test(v),'BAD_TIMESTAMP');
 const ms=Date.parse(v);
 check(Number.isFinite(ms)&&new Date(ms).toISOString()===v,'BAD_TIMESTAMP');
 return ms;
}
function binding(record,identity,now,maxAge){
 check(object(record)&&record.artifactSha256===identity.artifactSha256&&record.revision===identity.revision&&record.lockSha256===identity.lockSha256,'EVIDENCE_BINDING');
 const at=timestamp(record.collectedAt);
 check(at<=now&&now-at<=maxAge,'EVIDENCE_STALE');
 return at;
}
/**
 * Reads actual local artifact bytes and extracted npm installation. OS inventory,
 * audit and second-build records are supplied by the caller, not authenticated.
 * A matching record proves consistency only, never trusted builder provenance.
 */
export function verifySupplyChain({root,artifactPath,expectedRevision,expectedArtifactSha256,expectedLockSha256,osOutput,audit,reproduction,now=Date.now(),maxAgeMs=86400000}){
 check(commit(expectedRevision)&&hex(expectedArtifactSha256)&&hex(expectedLockSha256),'EXPECTED_IDENTITY');
 check(safeInt(now)&&safeInt(maxAgeMs)&&maxAgeMs>0&&maxAgeMs<=604800000,'AGE_POLICY');
 const manifest=JSON.parse(regular(resolve(root,'package.json')).toString('utf8'));
 const lockBytes=regular(resolve(root,'package-lock.json'));
 const lockSha256=hash(lockBytes);
 check(lockSha256===expectedLockSha256,'LOCK_DIGEST');
 check(inspectLockfile(manifest,JSON.parse(lockBytes.toString('utf8'))).errors.length===0,'LOCK_INVALID');
 const artifactSha256=hash(regular(artifactPath));
 check(artifactSha256===expectedArtifactSha256,'ARTIFACT_DIGEST');
 const identity={revision:expectedRevision,artifactSha256,lockSha256};
 const npm=inspectInstalledArtifacts(root,manifest,lockBytes,{runtimeOnly:true});
 const os=parseDpkgInventory(osOutput);
 const inventorySha256=inventoryIdentity(npm,os,lockSha256);
 binding(audit,identity,now,maxAgeMs);
 check(audit.inventorySha256===inventorySha256,'AUDIT_INVENTORY');
 const result=inspectAuditResult(audit.document,audit.exitCode);
 check(result.passed,'ADVISORIES_PRESENT');
 binding(reproduction,identity,now,maxAgeMs);
 check(reproduction.inventorySha256===inventorySha256,'REPRODUCTION_INVENTORY');
 check(typeof reproduction.buildId==='string'&&/^[A-Za-z0-9_-]{1,80}$/.test(reproduction.buildId)&&typeof reproduction.originalBuildId==='string'&&/^[A-Za-z0-9_-]{1,80}$/.test(reproduction.originalBuildId)&&reproduction.buildId!==reproduction.originalBuildId,'BUILD_IDENTITY');
 return {format:'shehnat-a09-supply-chain-consistency',formatVersion:1,...identity,inventorySha256,npmCount:npm.componentCount,osCount:os.componentCount,advisoryCounts:result.counts,artifactDigestVerified:true,lockDigestVerified:true,localNpmInventoryVerified:true,reportedOsInventoryConsistent:true,reportedReproductionConsistent:true,reportedAdvisoryEvidenceConsistent:true,artifactExtractionBindingVerified:false,revisionProvenanceVerified:false,independentBuildVerified:false,advisoryOriginVerified:false,osSecurityScanVerified:false,immutablePinsVerified:false,provenanceVerified:false,releaseCertified:false};
}
export function collectInventoryDigest(root,osOutput){
 const manifest=JSON.parse(regular(resolve(root,'package.json')).toString('utf8'));
 const lockBytes=regular(resolve(root,'package-lock.json'));
 return inventoryIdentity(inspectInstalledArtifacts(root,manifest,lockBytes,{runtimeOnly:true}),parseDpkgInventory(osOutput),hash(lockBytes));
}
if(process.argv[1]&&import.meta.url===pathToFileURL(resolve(process.argv[1])).href){
 try{
  check(process.argv.length===3,'ARGUMENTS');
  const cfg=JSON.parse(regular(process.argv[2]).toString('utf8'));
  // Do not let an evidence document override the clock or freshness policy.
  console.log(JSON.stringify(verifySupplyChain({root:cfg.root,artifactPath:cfg.artifactPath,expectedRevision:cfg.expectedRevision,expectedArtifactSha256:cfg.expectedArtifactSha256,expectedLockSha256:cfg.expectedLockSha256,osOutput:regular(cfg.osInventoryPath).toString('utf8'),audit:JSON.parse(regular(cfg.auditPath).toString('utf8')),reproduction:JSON.parse(regular(cfg.reproductionPath).toString('utf8'))}),null,2));
 }catch{console.error('A09 supply-chain evidence unavailable or inconsistent');process.exitCode=1}
}
