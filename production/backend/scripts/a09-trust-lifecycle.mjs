/** Offline, externally configured key lifecycle policy. Revocation fails closed at verification time. */
import {createHash,createPublicKey} from 'node:crypto';
import {authenticateRecord} from './a09-authenticated-evidence.mjs';
const kinds=new Set(['audit','reproduction','os-advisory','artifact-provenance','monitoring-observation','alert-receipt','recovery']);
const check=(ok,code)=>{if(!ok)throw Error(code)};
const ms=v=>Number.isSafeInteger(v)&&v>=0;
const id=v=>typeof v==='string'&&/^[A-Za-z0-9_-]{1,80}$/.test(v);
const digest=v=>typeof v==='string'&&/^[a-f0-9]{64}$/.test(v);
export function createEvidenceTrustPolicy(entries){
 check(Array.isArray(entries)&&entries.length>0&&entries.length<=100,'TRUST_ENTRIES');
 const keys=new Map();
 for(const e of entries){
  check(e&&e.anchor&&id(e.anchor.signerId)&&digest(e.anchor.spkiSha256)&&typeof e.anchor.publicKeyPem==='string'&&e.anchor.publicKeyPem.length<=4096,'TRUST_ENTRY');
  check(/^-----BEGIN PUBLIC KEY-----\r?\n[\s\S]+\r?\n-----END PUBLIC KEY-----\s*$/.test(e.anchor.publicKeyPem),'TRUST_KEY');
  const key=createPublicKey(e.anchor.publicKeyPem);
  check(key.asymmetricKeyType==='ed25519'&&createHash('sha256').update(key.export({type:'spki',format:'der'})).digest('hex')===e.anchor.spkiSha256,'TRUST_KEY');
  check(ms(e.validFromMs)&&ms(e.validUntilMs)&&e.validFromMs<e.validUntilMs&&(e.revokedAtMs===null||ms(e.revokedAtMs)),'TRUST_PERIOD');
  check(Array.isArray(e.kinds)&&e.kinds.length>0&&new Set(e.kinds).size===e.kinds.length&&e.kinds.every(k=>kinds.has(k)),'TRUST_PURPOSE');
  check(!keys.has(e.anchor.spkiSha256),'TRUST_DUPLICATE');
  keys.set(e.anchor.spkiSha256,{anchor:{signerId:e.anchor.signerId,publicKeyPem:e.anchor.publicKeyPem,spkiSha256:e.anchor.spkiSha256},validFromMs:e.validFromMs,validUntilMs:e.validUntilMs,revokedAtMs:e.revokedAtMs,kinds:new Set(e.kinds)});
 }
 return {authenticate({kind,record,envelope,keyFingerprint,nowMs}){
  check(ms(nowMs),'TRUST_CLOCK');
  const e=keys.get(keyFingerprint);
  check(e,'TRUST_UNKNOWN_KEY');
  check(e.kinds.has(kind),'TRUST_PURPOSE');
  check(e.revokedAtMs===null||nowMs<e.revokedAtMs,'TRUST_REVOKED');
  check(nowMs>=e.validFromMs&&nowMs<e.validUntilMs,'TRUST_EXPIRED');
  return {...authenticateRecord({kind,record,envelope,anchor:e.anchor}),configuredKeyLifecycleVerified:true,externalRevocationSourceVerified:false};
 }};
}
