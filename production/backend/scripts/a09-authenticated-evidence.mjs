/** Offline authentication of evidence records; trust policy must be supplied separately.
 * No assertion of actual independent builders, trusted timestamps, or release readiness.
 */
import {createHash,createPublicKey,verify} from 'node:crypto';
import {createEvidenceTrustPolicy} from './a09-trust-lifecycle.mjs';
import {verifySupplyChain} from './a09-supply-chain-evidence.mjs';

const hash=b=>createHash('sha256').update(b).digest('hex');
const hex=v=>typeof v==='string'&&/^[a-f0-9]{64}$/.test(v);
const id=v=>typeof v==='string'&&/^[A-Za-z0-9_-]{1,80}$/.test(v);
const obj=v=>v!==null&&typeof v==='object'&&!Array.isArray(v);
const exact=(v,keys)=>obj(v)&&Object.keys(v).length===keys.length&&keys.every(k=>Object.hasOwn(v,k));
const require=(ok,code)=>{if(!ok)throw Error(code)};
const b64=(v,max)=>{
 require(typeof v==='string'&&v.length>0&&v.length<=max&&/^[A-Za-z0-9_-]+$/.test(v),'ENCODING');
 const b=Buffer.from(v,'base64url');
 require(b.toString('base64url')===v,'ENCODING');
 return b;
};
function canonical(v){
 if(Array.isArray(v))return v.map(canonical);
 if(obj(v))return Object.fromEntries(Object.keys(v).sort().map(k=>[k,canonical(v[k])]));
 return v;
}
// Restrict signed inputs to inert JSON data. Reject accessors, exotic
// prototypes, sparse arrays, non-finite numbers and serialization hooks.
function inert(v,depth=0){
 require(depth<=64,'RECORD_DEPTH');
 if(v===null||typeof v==='boolean'||typeof v==='string')return v;
 if(typeof v==='number'){require(Number.isFinite(v)&&(!Number.isInteger(v)||Number.isSafeInteger(v)),'RECORD_NUMBER');return v}
 require(typeof v==='object','RECORD_JSON');
 const proto=Object.getPrototypeOf(v);
 require(Array.isArray(v)?proto===Array.prototype:proto===Object.prototype||proto===null,'RECORD_JSON');
 const descriptors=Object.getOwnPropertyDescriptors(v);
 require(Reflect.ownKeys(descriptors).every(k=>typeof k==='string'),'RECORD_JSON');
 if(Array.isArray(v)){
  require(Object.keys(descriptors).length===v.length+1,'RECORD_JSON');
  return Array.from({length:v.length},(_,i)=>{
   const d=descriptors[String(i)];require(d&&Object.hasOwn(d,'value')&&d.enumerable,'RECORD_JSON');
   return inert(d.value,depth+1);
  });
 }
 return Object.fromEntries(Object.entries(descriptors).map(([k,d])=>{
  require(d.enumerable&&Object.hasOwn(d,'value')&&k!=='toJSON','RECORD_JSON');
  return [k,inert(d.value,depth+1)];
 }));
}
const bytes=v=>Buffer.from(JSON.stringify(canonical(inert(v))));
function trustAnchor(anchor){
 require(exact(anchor,['signerId','publicKeyPem','spkiSha256'])&&id(anchor.signerId)&&hex(anchor.spkiSha256)&&typeof anchor.publicKeyPem==='string'&&anchor.publicKeyPem.length<=4096,'TRUST_POLICY');
 // Do not accept a private key, certificate or algorithm substitution.
 require(/^-----BEGIN PUBLIC KEY-----\r?\n[\s\S]+\r?\n-----END PUBLIC KEY-----\s*$/.test(anchor.publicKeyPem),'TRUST_KEY');
 let key;
 try{key=createPublicKey(anchor.publicKeyPem)}catch{throw Error('TRUST_KEY')}
 require(key.asymmetricKeyType==='ed25519'&&hash(key.export({type:'spki',format:'der'}))===anchor.spkiSha256,'TRUST_KEY');
 return {key,signerId:anchor.signerId,spkiSha256:anchor.spkiSha256};
}
/** Signed bytes are canonical JSON of {format,kind,signerId,record}.
 * A record supplied outside the signed envelope must match byte-for-byte
 * after canonicalization. The policy is not taken from the envelope.
 */
export function authenticateRecord({kind,record,envelope,anchor}){
 require(kind==='audit'||kind==='reproduction'||kind==='os-advisory'||kind==='artifact-provenance'||kind==='monitoring-observation'||kind==='alert-receipt'||kind==='recovery','EVIDENCE_KIND');
 require(obj(record)&&exact(envelope,['payload','signature']),'ENVELOPE');
 const trusted=trustAnchor(anchor);
 const payload=b64(envelope.payload,8*1024*1024);
 const signature=b64(envelope.signature,128);
 require(signature.length===64&&verify(null,payload,trusted.key,signature),'SIGNATURE');
 const expected=bytes({format:'shehnat-a09-signed-evidence-v1',kind,signerId:trusted.signerId,record});
 require(payload.equals(expected),'SIGNED_BINDING');
 return {signerId:trusted.signerId,spkiSha256:trusted.spkiSha256,payloadSha256:hash(payload)};
}
/** Lifecycle configuration is external to signed evidence; explicit invalid configuration fails closed. */
export function createConfiguredEvidenceAuthenticator(policy){
 require(obj(policy),'TRUST_POLICY');
 if(Object.hasOwn(policy,'trustEntries')){
  const lifecycle=createEvidenceTrustPolicy(policy.trustEntries);
  return ({kind,record,envelope,keyFingerprint,nowMs})=>lifecycle.authenticate({kind,record,envelope,keyFingerprint,nowMs});
 }
 const anchor={...policy.anchor};
 return ({kind,record,envelope})=>authenticateRecord({kind,record,envelope,anchor});
}
export function verifyAuthenticatedSupplyChain({input,envelopes,trustPolicy}){
 require(obj(input)&&exact(envelopes,['audit','reproduction'])&&obj(trustPolicy)&&(Object.hasOwn(trustPolicy,'trustEntries')||exact(trustPolicy,['audit','reproduction'])),'AUTH_INPUT');
 const snapshot={...input,audit:inert(input.audit),reproduction:inert(input.reproduction)};
 const lifecycle=Object.hasOwn(trustPolicy,'trustEntries');
 const nowMs=input.now??Date.now();
 const authenticate=lifecycle?createConfiguredEvidenceAuthenticator(trustPolicy):null;
 const verifyKind=kind=> (authenticate??createConfiguredEvidenceAuthenticator({anchor:trustPolicy[kind]}))({kind,record:snapshot[kind],envelope:envelopes[kind],keyFingerprint:trustPolicy.keyFingerprints?.[kind],nowMs});
 const audit=verifyKind('audit');
 const reproduction=verifyKind('reproduction');
 require(audit.signerId!==reproduction.signerId&&audit.spkiSha256!==reproduction.spkiSha256,'SIGNER_SEPARATION');
 // Existing consistency verifier enforces exact artifact, lock, inventory,
 // freshness, build IDs and advisory checks using actual local bytes.
 const consistency=verifySupplyChain(snapshot);
 return {...consistency,format:'shehnat-a09-authenticated-evidence',auditSignatureVerified:true,reproductionSignatureVerified:true,configuredSignerSeparationVerified:true,auditSigner:audit,reproductionSigner:reproduction,
 trustedTimestampVerified:false,independentBuildVerified:false,provenanceVerified:false,releaseCertified:false,
 replayMode:'read-only-reverification',persistentReplayPreventionVerified:false};
}
