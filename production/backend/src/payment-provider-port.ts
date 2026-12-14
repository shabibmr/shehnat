import {createHash} from 'node:crypto';
export type VerifiedPaymentEvent={providerCode:string;eventId:string;transactionRef:string;merchantReference:string;currency:string;amountCents:string;feeCents:string|null;outcome:'confirmed'|'failed'|'pending'|'unknown'};
export interface PaymentProviderVerifier {
 readonly providerCode:string;
 /** Provider-specific implementation must authenticate exact raw bytes, signature,
  * timestamp/replay window and trusted environment before returning normalized evidence. */
 verify(raw:Uint8Array,headers:Readonly<Record<string,string>>,signal:AbortSignal):Promise<VerifiedPaymentEvent>;
}
const reference=/^[A-Za-z0-9_.:-]{1,200}$/;
const code=/^[a-z][a-z0-9_]{0,49}$/;
const amount=(s:unknown,positive:boolean)=>typeof s==='string'&&/^(0|[1-9][0-9]{0,18})$/.test(s)&&BigInt(s)<=9223372036854775807n&&(!positive||BigInt(s)>0n);
export type PaymentEvidence=VerifiedPaymentEvent&{payloadHash:string;executionEnabled:false};
/** Enforce an operator diagnostic deadline even if an adapter ignores cancellation.
 * No external mutation is permitted through this read/verify port. */
async function boundedProviderCall<T>(signal:AbortSignal,call:(signal:AbortSignal)=>Promise<T>):Promise<T>{
 signal.throwIfAborted();
 const deadline=new AbortController();
 const combined=AbortSignal.any([signal,deadline.signal]);
 let onAbort:()=>void=()=>{};
 const timeout=setTimeout(()=>deadline.abort(Error('provider deadline exceeded')),10000);
 try{
  const cancellation=new Promise<never>((_,reject)=>{onAbort=()=>reject(Error('provider call interrupted'));combined.addEventListener('abort',onAbort,{once:true});if(combined.aborted)onAbort()});
  return await Promise.race([Promise.resolve().then(()=>{combined.throwIfAborted();return call(combined)}),cancellation]);
 }finally{clearTimeout(timeout);combined.removeEventListener('abort',onAbort)}
}

export async function verifyPaymentEvidence(providerCode:string,raw:Uint8Array,headers:Readonly<Record<string,string>>,providers:ReadonlyMap<string,PaymentProviderVerifier>,signal:AbortSignal):Promise<PaymentEvidence>{
 if(typeof providerCode!=='string'||!code.test(providerCode)||!(raw instanceof Uint8Array)||raw.byteLength===0||raw.byteLength>1048576)throw Error('invalid payment envelope');
 const provider=providers.get(providerCode);if(!provider||provider.providerCode!==providerCode)throw Error('payment provider not configured');
 // Reject ambiguous header names and unbounded values before crossing the verifier boundary.
 if(!headers||typeof headers!=='object'||Array.isArray(headers))throw Error('invalid payment headers');
 const entries=Object.entries(headers),names=new Set<string>();let headerBytes=0;
 if(entries.length>64)throw Error('invalid payment headers');
 for(const [name,value] of entries){const lower=name.toLowerCase();if(!/^[!#$%&'*+.^_`|~0-9A-Za-z-]{1,128}$/.test(name)||names.has(lower)||typeof value!=='string'||/[\r\n\x00]/.test(value)||Buffer.byteLength(value,'utf8')>8192)throw Error('invalid payment headers');names.add(lower);headerBytes+=Buffer.byteLength(name)+Buffer.byteLength(value);if(headerBytes>32768)throw Error('invalid payment headers')}
 // Snapshot exact bytes, don't reserialize incoming JSON.
 const bytes=Buffer.from(raw),payloadHash=createHash('sha256').update(bytes).digest('hex');
 signal.throwIfAborted();
 let event:VerifiedPaymentEvent;
 try{event=await boundedProviderCall(signal,active=>provider.verify(bytes,Object.fromEntries(entries),active))}catch{throw Error('payment verification failed')}
 signal.throwIfAborted();
 if(createHash('sha256').update(bytes).digest('hex')!==payloadHash)throw Error('payment payload changed');
 if(!event||event.providerCode!==providerCode||![event.eventId,event.transactionRef,event.merchantReference].every(v=>typeof v==='string'&&reference.test(v))||event.currency!=='USD'||!amount(event.amountCents,true)||(event.feeCents!==null&&!amount(event.feeCents,false))||!['confirmed','failed','pending','unknown'].includes(event.outcome))throw Error('invalid payment evidence');
 // Select allowlisted metadata; never pass raw payload, signature, headers or credentials.
 return {providerCode,eventId:event.eventId,transactionRef:event.transactionRef,merchantReference:event.merchantReference,currency:event.currency,amountCents:event.amountCents,feeCents:event.feeCents,outcome:event.outcome,payloadHash,executionEnabled:false};
}
/** Revalidate normalized data at storage/classification boundaries. A valid shape is not a provider signature. */
export function assertPaymentEvidence(event:PaymentEvidence){
 if(!event||event.executionEnabled!==false||typeof event.providerCode!=='string'||!code.test(event.providerCode)||![event.eventId,event.transactionRef,event.merchantReference].every(v=>typeof v==='string'&&reference.test(v))||event.currency!=='USD'||!amount(event.amountCents,true)||(event.feeCents!==null&&!amount(event.feeCents,false))||!['confirmed','failed','pending','unknown'].includes(event.outcome)||typeof event.payloadHash!=='string'||!/^[0-9a-f]{64}$/.test(event.payloadHash))throw Error('invalid payment evidence');
}
export type PaymentRequestSnapshot={providerCode:string;merchantReference:string;currency:string;amountCents:string;status:string};
export function classifyPaymentEvidence(event:PaymentEvidence,request:PaymentRequestSnapshot|null,prior:PaymentEvidence|null){
 assertPaymentEvidence(event);
 let disposition:'replay'|'conflict'|'review'|'confirmed_evidence_only'='review';
 const reasons:string[]=[];
 if(prior){
  assertPaymentEvidence(prior);
  if(prior.providerCode===event.providerCode&&prior.eventId===event.eventId&&prior.payloadHash===event.payloadHash&&prior.transactionRef===event.transactionRef&&prior.merchantReference===event.merchantReference&&prior.currency===event.currency&&prior.amountCents===event.amountCents&&prior.feeCents===event.feeCents&&prior.outcome===event.outcome)disposition='replay';
  else{disposition='conflict';reasons.push('event_identity_or_payload_conflict')}
 }else if(!request)reasons.push('request_missing');
 else{
  if(request.providerCode!==event.providerCode||request.merchantReference!==event.merchantReference||request.currency!==event.currency)reasons.push('request_identity_mismatch');
  if(!amount(request.amountCents,true)||request.amountCents!==event.amountCents)reasons.push('amount_mismatch');
  if(!['pending','processing'].includes(request.status))reasons.push('request_state_requires_review');
  if(event.outcome!=='confirmed')reasons.push('provider_confirmation_missing');
  if(event.feeCents===null||event.feeCents!=='0')reasons.push('fee_policy_requires_review');
  if(reasons.length===0)disposition='confirmed_evidence_only';
 }
 return {disposition,reasons,creditEnabled:false,payoutEnabled:false,externalFinalityVerified:false};
}

export type PaymentLookupIdentity={providerCode:string;transactionRef:string;merchantReference:string};
export type PaymentLookupResult={status:'found';event:VerifiedPaymentEvent}|{status:'not_found'|'unknown'};
export interface PaymentLookupProvider{
 readonly providerCode:string;
 /** Must use authenticated provider lookup in the configured trusted environment. */
 lookup(identity:PaymentLookupIdentity,signal:AbortSignal):Promise<PaymentLookupResult>;
}
/** Compare provider lookup to existing evidence without treating a lookup as credit authorization.
 * Missing or unavailable results do not imply payment failure or permission to retry a charge.
 */
export async function comparePaymentLookup(evidence:PaymentEvidence,providers:ReadonlyMap<string,PaymentLookupProvider>,signal:AbortSignal){
 // Bind the diagnostic to the verified evidence present when the lookup starts.
 // A caller may update its own object while the asynchronous adapter is in flight.
 const baseline=Object.freeze({...evidence});
 assertPaymentEvidence(baseline);
 const provider=providers.get(baseline.providerCode);
 const base={creditEnabled:false as const,payoutEnabled:false as const,externalFinalityVerified:false as const};
 if(!provider||provider.providerCode!==baseline.providerCode)return {...base,disposition:'unavailable' as const,reasons:['provider_not_configured']};
 signal.throwIfAborted();
 let result:PaymentLookupResult;
 try{result=await boundedProviderCall(signal,active=>provider.lookup({providerCode:baseline.providerCode,transactionRef:baseline.transactionRef,merchantReference:baseline.merchantReference},active))}catch{return {...base,disposition:'unavailable' as const,reasons:['provider_lookup_failed']}};
 signal.throwIfAborted();
 if(result?.status==='not_found'||result?.status==='unknown')return {...base,disposition:'unresolved' as const,reasons:['provider_outcome_unresolved']};
 if(result?.status!=='found'||!result.event)return {...base,disposition:'unresolved' as const,reasons:['invalid_provider_lookup']};
 const e=result.event;
 try{assertPaymentEvidence({...e,payloadHash:baseline.payloadHash,executionEnabled:false})}catch{return {...base,disposition:'unresolved' as const,reasons:['invalid_provider_lookup']}};
 const reasons:string[]=[];
 if(e.providerCode!==baseline.providerCode||e.transactionRef!==baseline.transactionRef||e.merchantReference!==baseline.merchantReference||e.currency!==baseline.currency)reasons.push('provider_identity_mismatch');
 if(e.amountCents!==baseline.amountCents)reasons.push('provider_amount_mismatch');
 if(e.feeCents!==baseline.feeCents)reasons.push('provider_fee_mismatch');
 if(e.outcome!==baseline.outcome||e.outcome!=='confirmed')reasons.push('provider_outcome_requires_review');
 return {...base,disposition:reasons.length?'review' as const:'matched_evidence_only' as const,reasons};
}
