import {test} from 'node:test';
import assert from 'node:assert/strict';
import {generateKeyPairSync,createHash,sign} from 'node:crypto';
import {createEvidenceTrustPolicy} from '../scripts/a09-trust-lifecycle.mjs';
const canonical=v=>Array.isArray(v)?v.map(canonical):v!==null&&typeof v==='object'?Object.fromEntries(Object.keys(v).sort().map(k=>[k,canonical(v[k])])):v;
function fixture(validFromMs=10,validUntilMs=100,revokedAtMs=null,kinds=['audit']){
 const {publicKey,privateKey}=generateKeyPairSync('ed25519');
 const anchor={signerId:'operator',publicKeyPem:publicKey.export({type:'spki',format:'pem'}),spkiSha256:createHash('sha256').update(publicKey.export({type:'spki',format:'der'})).digest('hex')};
 return {entry:{anchor,validFromMs,validUntilMs,revokedAtMs,kinds},args(nowMs=50,kind='audit'){
  const record={revision:'a'.repeat(40)};
  const payload=Buffer.from(JSON.stringify(canonical({format:'shehnat-a09-signed-evidence-v1',kind,signerId:anchor.signerId,record})));
  return {kind,record,envelope:{payload:payload.toString('base64url'),signature:sign(null,payload,privateKey).toString('base64url')},keyFingerprint:anchor.spkiSha256,nowMs};
 }};
}
test('a09 trust lifecycle supports overlapping rotation and rejects retired keys',()=>{
 const old=fixture(10,60),next=fixture(40,100),p=createEvidenceTrustPolicy([old.entry,next.entry]);
 assert.equal(p.authenticate(old.args()).configuredKeyLifecycleVerified,true);
 assert.equal(p.authenticate(next.args()).externalRevocationSourceVerified,false);
 assert.throws(()=>p.authenticate(old.args(60)),/TRUST_EXPIRED/);
 assert.throws(()=>p.authenticate(next.args(39)),/TRUST_EXPIRED/);
});
test('a09 trust lifecycle rejects revoked key even for previously signed records',()=>{
 const f=fixture(10,100,50),p=createEvidenceTrustPolicy([f.entry]),args=f.args(49);
 p.authenticate(args);
 assert.throws(()=>p.authenticate({...args,nowMs:50}),/TRUST_REVOKED/);
});
test('a09 trust lifecycle rejects unauthorized purpose and unknown key',()=>{
 const f=fixture(),other=fixture(),p=createEvidenceTrustPolicy([f.entry]);
 assert.throws(()=>p.authenticate(f.args(50,'reproduction')),/TRUST_PURPOSE/);
 assert.throws(()=>p.authenticate(other.args()),/TRUST_UNKNOWN_KEY/);
 assert.throws(()=>p.authenticate({...other.args(),keyFingerprint:f.entry.anchor.spkiSha256}),/SIGNATURE/);
});
test('a09 trust lifecycle snapshots configuration and rejects duplicate keys',()=>{
 const f=fixture(),p=createEvidenceTrustPolicy([f.entry]);
 assert.throws(()=>createEvidenceTrustPolicy([f.entry,f.entry]),/TRUST_DUPLICATE/);
 f.entry.kinds.push('reproduction');f.entry.validUntilMs=1000;
 assert.throws(()=>p.authenticate(f.args(50,'reproduction')),/TRUST_PURPOSE/);
 assert.throws(()=>p.authenticate(f.args(100)),/TRUST_EXPIRED/);
});
test('a09 trust lifecycle rejects invalid fingerprint or time policy',()=>{
 const f=fixture();
 assert.throws(()=>createEvidenceTrustPolicy([{...f.entry,anchor:{...f.entry.anchor,spkiSha256:'0'.repeat(64)}}]),/TRUST_KEY/);
 assert.throws(()=>createEvidenceTrustPolicy([{...f.entry,validUntilMs:10}]),/TRUST_PERIOD/);
 assert.throws(()=>createEvidenceTrustPolicy([f.entry]).authenticate(f.args(-1)),/TRUST_CLOCK/);
});
