import {test} from 'node:test';
import assert from 'node:assert/strict';
import {generateKeyPairSync,createHash,sign} from 'node:crypto';
import {verifyRecoveryEvidence} from '../scripts/a09-recovery-evidence.mjs';
const canonical=v=>Array.isArray(v)?v.map(canonical):v!==null&&typeof v==='object'?Object.fromEntries(Object.keys(v).sort().map(k=>[k,canonical(v[k])])):v;
function fixture(){
 const {publicKey,privateKey}=generateKeyPairSync('ed25519');
 const anchor={signerId:'recovery',publicKeyPem:publicKey.export({type:'spki',format:'pem'}),spkiSha256:createHash('sha256').update(publicKey.export({type:'spki',format:'der'})).digest('hex')};
 const policy={anchor,revision:'a'.repeat(40),scriptSha256:'b'.repeat(64)};
 const records=[17,18].map((postgres_major,i)=>({format:'shehnat-a09-recovery-v1',revision:policy.revision,scriptSha256:policy.scriptSha256,runId:String(i+1),finishedAtMs:100,scope:'synthetic-disposable',result:{postgres_major,distinct_clusters:true,distinct_role_oids:true,security_equivalent:true,business_equivalent:true,actual_restricted_login:true,wrong_password_rejected:true,tamper_rejected:true,occupied_target_rejected:true,acl_mutations_detected:true,business_mutation_detected:true,clusters_stopped:true}}));
 const args=(kind='recovery')=>({records,policy,nowMs:110,maxAgeMs:20,envelopes:records.map(record=>{const payload=Buffer.from(JSON.stringify(canonical({format:'shehnat-a09-signed-evidence-v1',kind,signerId:anchor.signerId,record})));return {payload:payload.toString('base64url'),signature:sign(null,payload,privateKey).toString('base64url')}})});
 return {records,policy,args};
}
test('a09 recovery verifies signed synthetic matrix without operational claims',()=>{const r=verifyRecoveryEvidence(fixture().args());assert.equal(r.signedSyntheticMatrixVerified,true);assert.equal(r.fullSchemaRestoreVerified,false);assert.equal(r.operatorRecoveryAccepted,false);assert.equal(r.productionReady,false)});
test('a09 recovery rejects duplicate major and run',()=>{const f=fixture();f.records[1].result.postgres_major=17;assert.throws(()=>verifyRecoveryEvidence(f.args()),/RECOVERY_MATRIX/);f.records[1].result.postgres_major=18;f.records[1].runId='1';assert.throws(()=>verifyRecoveryEvidence(f.args()),/RECOVERY_RUN/)});
test('a09 recovery rejects stale and substituted signed evidence',()=>{const f=fixture();f.records[0].finishedAtMs=89;assert.throws(()=>verifyRecoveryEvidence(f.args()),/RECOVERY_FRESHNESS/);f.records[0].finishedAtMs=100;f.records[0].scriptSha256='c'.repeat(64);assert.throws(()=>verifyRecoveryEvidence(f.args()),/RECOVERY_BINDING/)});
test('a09 recovery rejects failed restricted login and cleanup',()=>{const f=fixture();for(const k of ['actual_restricted_login','clusters_stopped']){f.records[0].result[k]=false;assert.throws(()=>verifyRecoveryEvidence(f.args()),/RECOVERY_CHECKS/);f.records[0].result[k]=true}});
test('a09 recovery rejects tampering and invalid lifecycle without fallback',()=>{const f=fixture(),a=f.args();a.records[0].result.security_equivalent=false;assert.throws(()=>verifyRecoveryEvidence(a),/SIGNED_BINDING/);f.records[0].result.security_equivalent=true;f.policy.trustEntries=null;assert.throws(()=>verifyRecoveryEvidence(f.args()),/TRUST_ENTRIES/)});

test('a09 recovery rejects reproduction signature even with the same pinned key',()=>{
 const f=fixture();assert.throws(()=>verifyRecoveryEvidence(f.args('reproduction')),/SIGNED_BINDING/);
});
test('a09 recovery lifecycle requires explicit recovery purpose and never falls back',()=>{
 const f=fixture(),anchor=f.policy.anchor,entry={anchor,kinds:['recovery'],validFromMs:0,validUntilMs:200,revokedAtMs:null};
 Object.assign(f.policy,{trustEntries:[entry],keyFingerprints:[anchor.spkiSha256,anchor.spkiSha256]});
 assert.equal(verifyRecoveryEvidence(f.args()).signedSyntheticMatrixVerified,true);
 entry.kinds=['reproduction'];assert.throws(()=>verifyRecoveryEvidence(f.args()),/TRUST_PURPOSE/);
 entry.kinds=['recovery'];entry.revokedAtMs=110;assert.throws(()=>verifyRecoveryEvidence(f.args()),/TRUST_REVOKED/);
 entry.revokedAtMs=null;entry.validUntilMs=110;assert.throws(()=>verifyRecoveryEvidence(f.args()),/TRUST_EXPIRED/);
 entry.validUntilMs=200;f.policy.keyFingerprints[1]='0'.repeat(64);assert.throws(()=>verifyRecoveryEvidence(f.args()),/TRUST_UNKNOWN_KEY/);
});
test('a09 recovery rejects future evidence and signed scope substitution',()=>{
 const f=fixture();f.records[0].finishedAtMs=111;assert.throws(()=>verifyRecoveryEvidence(f.args()),/RECOVERY_FRESHNESS/);
 f.records[0].finishedAtMs=100;f.records[0].scope='full-schema';assert.throws(()=>verifyRecoveryEvidence(f.args()),/RECOVERY_MATRIX/);
});
