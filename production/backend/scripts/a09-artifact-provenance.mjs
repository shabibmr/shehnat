/** Offline signed build identity verification; does not contact a CI provider. */
import {createHash} from 'node:crypto';
import {verifyGithubRunIdentity} from './a09-ci-provider-evidence.mjs';
import {readFileSync,openSync,closeSync,fstatSync,constants} from 'node:fs';
import {createConfiguredEvidenceAuthenticator,verifyAuthenticatedSupplyChain} from './a09-authenticated-evidence.mjs';
const check=(ok,code)=>{if(!ok)throw Error(code)};
const sha=v=>typeof v==='string'&&/^[a-f0-9]{40}$/.test(v);
const digest=v=>typeof v==='string'&&/^[a-f0-9]{64}$/.test(v);
const integerId=v=>typeof v==='string'&&/^[1-9][0-9]{0,19}$/.test(v);
const identityFields=['repository','workflowPath','workflowRevision','workflowSha256','sourceRevision','runId','runAttempt','builderImageSha256'];
function fileDigest(path){
 const fd=openSync(path,constants.O_RDONLY|constants.O_NOFOLLOW|constants.O_NONBLOCK);
 try{
  const st=fstatSync(fd);check(st.isFile()&&st.size>0&&st.size<=1048576,'WORKFLOW_FILE');
  return createHash('sha256').update(readFileSync(fd)).digest('hex');
 }finally{closeSync(fd)}
}
export function verifyArtifactProvenance({supplyChain,record,envelope,policy,workflowFile,nowMs,maxAgeMs}){
 check(policy&&typeof policy.repository==='string'&&/^[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/.test(policy.repository)&&typeof policy.workflowPath==='string'&&/^\.github\/workflows\/[A-Za-z0-9_-]+\.ya?ml$/.test(policy.workflowPath),'PROVENANCE_POLICY');
 check(sha(policy.workflowRevision)&&sha(policy.sourceRevision)&&digest(policy.workflowSha256)&&digest(policy.builderImageSha256)&&integerId(policy.runId)&&integerId(policy.runAttempt),'PROVENANCE_POLICY');
 check(Number.isSafeInteger(nowMs)&&nowMs>=0&&Number.isSafeInteger(maxAgeMs)&&maxAgeMs>0&&maxAgeMs<=86400000,'PROVENANCE_AGE');
 const signedEnvelope={payload:envelope?.payload,signature:envelope?.signature};
 const signer=createConfiguredEvidenceAuthenticator(policy)({kind:'artifact-provenance',record,envelope:signedEnvelope,keyFingerprint:policy.keyFingerprint,nowMs});
 const signed=JSON.parse(Buffer.from(signedEnvelope.payload,'base64url').toString('utf8')).record;
 const base=verifyAuthenticatedSupplyChain({...supplyChain,input:{...supplyChain.input,now:nowMs,maxAgeMs}});
 check([base.auditSigner,base.reproductionSigner].every(s=>s.signerId!==signer.signerId&&s.spkiSha256!==signer.spkiSha256),'PROVENANCE_SIGNER_SEPARATION');
 check(signed.format==='shehnat-artifact-provenance-v1'&&identityFields.every(k=>signed[k]===policy[k]),'PROVENANCE_IDENTITY');
 check(signed.sourceRevision===base.revision,'PROVENANCE_SOURCE');
 for(const k of ['artifactSha256','lockSha256','inventorySha256'])check(signed[k]===base[k],'PROVENANCE_BINDING');
 check(fileDigest(workflowFile)===policy.workflowSha256,'WORKFLOW_DIGEST');
 check(typeof signed.collectedAt==='string'&&/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$/.test(signed.collectedAt),'PROVENANCE_TIME');
 const at=Date.parse(signed.collectedAt);
 check(Number.isFinite(at)&&new Date(at).toISOString()===signed.collectedAt&&at<=nowMs&&nowMs-at<=maxAgeMs,'PROVENANCE_TIME');
 return {...base,format:'shehnat-a09-artifact-provenance-evidence',provenanceSigner:signer,provenanceSignatureVerified:true,configuredWorkflowIdentityVerified:true,localWorkflowDigestVerified:true,configuredSourceIdentityVerified:true,reportedBuilderImageDigestBound:true,ciProviderRunVerified:false,sourceCheckoutVerified:false,builderImageVerified:false,immutablePinsVerified:false,provenanceVerified:false,releaseCertified:false};
}

/** Requires independently read provider identity in addition to offline signed evidence.
 * A successful run is not an artifact attestation. Never promote release readiness here.
 */
export async function verifyArtifactProvenanceWithProvider(input,{token,timeoutMs=10000}={}){
 const offline=verifyArtifactProvenance(input);
 const {repository,runId,runAttempt,sourceRevision,workflowPath}=input.policy;
 const provider=await verifyGithubRunIdentity({repository,runId,runAttempt,sourceRevision,workflowPath,token,timeoutMs});
 return {...offline,providerRun:provider,ciProviderRunVerified:true,sourceCheckoutVerified:false,builderImageVerified:false,immutablePinsVerified:false,provenanceVerified:false,releaseCertified:false};
}
