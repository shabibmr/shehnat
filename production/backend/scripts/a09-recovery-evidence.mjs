/** Offline recovery evidence gate. No database connections or operational authorization. */
import {createConfiguredEvidenceAuthenticator} from './a09-authenticated-evidence.mjs';
const check=(v,c)=>{if(!v)throw Error(c)};
const hash=v=>typeof v==='string'&&/^[a-f0-9]{64}$/.test(v);
const sha=v=>typeof v==='string'&&/^[a-f0-9]{40}$/.test(v);
const ms=v=>Number.isSafeInteger(v)&&v>=0;
const flags=['distinct_clusters','distinct_role_oids','security_equivalent','business_equivalent','actual_restricted_login','wrong_password_rejected','tamper_rejected','occupied_target_rejected','acl_mutations_detected','business_mutation_detected','clusters_stopped'];
export function verifyRecoveryEvidence({records,envelopes,policy,nowMs,maxAgeMs}){
 check(policy&&sha(policy.revision)&&hash(policy.scriptSha256)&&ms(nowMs)&&ms(maxAgeMs)&&maxAgeMs>0&&maxAgeMs<=604800000,'RECOVERY_POLICY');
 check(Array.isArray(records)&&records.length===2&&Array.isArray(envelopes)&&envelopes.length===2,'RECOVERY_MATRIX');
 const majors=new Set(),runs=new Set();
 const authenticate=createConfiguredEvidenceAuthenticator(policy);
 for(let i=0;i<records.length;i++){
  const record=records[i],envelope=envelopes[i];
  // Recovery reports reuse the reproduction evidence purpose, explicitly scoped
  // by signed format and script identity. No unsigned evidence is credited.
  authenticate({kind:'reproduction',record,envelope,keyFingerprint:policy.keyFingerprints?.[i],nowMs});
  const r=JSON.parse(Buffer.from(envelope.payload,'base64url').toString('utf8')).record;
  check(r.format==='shehnat-a09-recovery-v1'&&r.revision===policy.revision&&r.scriptSha256===policy.scriptSha256,'RECOVERY_BINDING');
  check(typeof r.runId==='string'&&/^[1-9][0-9]{0,19}$/.test(r.runId)&&!runs.has(r.runId),'RECOVERY_RUN');
  check(ms(r.finishedAtMs)&&r.finishedAtMs<=nowMs&&nowMs-r.finishedAtMs<=maxAgeMs,'RECOVERY_FRESHNESS');
  check(r.scope==='synthetic-disposable'&&r.result&&[17,18].includes(r.result.postgres_major)&&!majors.has(r.result.postgres_major),'RECOVERY_MATRIX');
  check(flags.every(k=>r.result[k]===true),'RECOVERY_CHECKS');
  majors.add(r.result.postgres_major);runs.add(r.runId);
 }
 return {format:'shehnat-a09-recovery-evidence-v1',postgresMajors:[17,18],signedSyntheticMatrixVerified:true,actualRunnerVerified:false,fullSchemaRestoreVerified:false,operatorRecoveryAccepted:false,productionReady:false};
}
