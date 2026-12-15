/** Authenticated OS advisory reports, not scanner execution or provider trust.
 * Expected scanner identity and digests must originate outside the evidence.
 */
import {createConfiguredEvidenceAuthenticator,verifyAuthenticatedSupplyChain} from './a09-authenticated-evidence.mjs';
import {parseDpkgInventory} from './installed-artifact-inventory.mjs';
const check=(ok,code)=>{if(!ok)throw Error(code)};
const hex=v=>typeof v==='string'&&/^[a-f0-9]{64}$/.test(v);
const id=v=>typeof v==='string'&&/^[A-Za-z0-9_.-]{1,80}$/.test(v);
const key=p=>JSON.stringify([p.name,p.version,p.architecture]);
function time(v){
 check(typeof v==='string'&&/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$/.test(v),'OS_TIMESTAMP');
 const n=Date.parse(v);check(Number.isFinite(n)&&new Date(n).toISOString()===v,'OS_TIMESTAMP');return n;
}
export function verifyAuthenticatedOsAdvisories({supplyChain,report,envelope,scannerPolicy,nowMs,maxAgeMs}){
 check(scannerPolicy&&id(scannerPolicy.scannerId)&&hex(scannerPolicy.scannerSha256)&&hex(scannerPolicy.advisoryDbSha256),'OS_POLICY');
 check(Number.isSafeInteger(nowMs)&&nowMs>=0&&Number.isSafeInteger(maxAgeMs)&&maxAgeMs>0&&maxAgeMs<=86400000,'OS_AGE_POLICY');
 // Accept data from the signed canonical bytes only, not mutable caller objects.
 const signer=createConfiguredEvidenceAuthenticator(scannerPolicy)({kind:'os-advisory',record:report,envelope,keyFingerprint:scannerPolicy.keyFingerprint,nowMs});
 const record=JSON.parse(Buffer.from(envelope.payload,'base64url').toString('utf8')).record;
 const base=verifyAuthenticatedSupplyChain({...supplyChain,input:{...supplyChain.input,now:nowMs,maxAgeMs}});
 check([base.auditSigner,base.reproductionSigner].every(s=>s.signerId!==signer.signerId&&s.spkiSha256!==signer.spkiSha256),'OS_SIGNER_SEPARATION');
 check(record.format==='shehnat-os-advisories-v1'&&record.scannerId===scannerPolicy.scannerId&&record.scannerSha256===scannerPolicy.scannerSha256&&record.advisoryDbSha256===scannerPolicy.advisoryDbSha256,'OS_SCANNER_IDENTITY');
 for(const k of ['revision','artifactSha256','lockSha256','inventorySha256'])check(record[k]===base[k],'OS_BINDING');
 const collected=time(record.collectedAt),dbAt=time(record.advisoryDbCollectedAt);
 check(dbAt<=collected&&collected<=nowMs&&nowMs-dbAt<=maxAgeMs,'OS_STALE');
 check(record.complete===true&&record.exitCode===0&&Array.isArray(record.packages),'OS_INCOMPLETE');
 const expected=new Set(parseDpkgInventory(supplyChain.input.osOutput).components.map(key));
 check(record.packages.length===expected.size,'OS_COVERAGE');
 for(const row of record.packages){
  check(row&&expected.delete(key(row)),'OS_COVERAGE');
  check(row.status==='scanned'&&Array.isArray(row.advisories),'OS_INCOMPLETE');
  check(row.advisories.length===0,'OS_ADVISORIES_PRESENT');
 }
 check(expected.size===0,'OS_COVERAGE');
 return {...base,format:'shehnat-a09-authenticated-os-advisories',osAdvisorySignatureVerified:true,reportedOsCoverageVerified:true,configuredScannerIdentityVerified:true,osAdvisorySigner:signer,osSecurityScanVerified:false,scannerExecutionVerified:false,advisoryOriginVerified:false,provenanceVerified:false,releaseCertified:false};
}
