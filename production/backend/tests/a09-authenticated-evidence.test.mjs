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
