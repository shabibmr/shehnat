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
export async function verifyPaymentEvidence(providerCode:string,raw:Uint8Array,headers:Readonly<Record<string,string>>,providers:ReadonlyMap<string,PaymentProviderVerifier>,signal:AbortSignal):Promise<PaymentEvidence>{
 if(!code.test(providerCode)||!(raw instanceof Uint8Array)||raw.byteLength===0||raw.byteLength>1048576)throw Error('invalid payment envelope');
 const provider=providers.get(providerCode);if(!provider||provider.providerCode!==providerCode)throw Error('payment provider not configured');
 // Snapshot exact bytes, don't reserialize incoming JSON.
 const bytes=Buffer.from(raw),payloadHash=createHash('sha256').update(bytes).digest('hex');
 signal.throwIfAborted();
 let event:VerifiedPaymentEvent;
 try{event=await provider.verify(bytes,{...headers},signal)}catch{throw Error('payment verification failed')}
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
