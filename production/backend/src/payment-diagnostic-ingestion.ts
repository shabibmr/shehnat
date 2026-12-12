import type {Pool} from 'pg';
import {tx} from './db.js';
import {verifyPaymentEvidence,type PaymentProviderVerifier} from './payment-provider-port.js';
import {importPaymentDiagnostic} from './payment-diagnostic-operator.js';

/** Operator-only candidate ingestion. No provider is registered here and no public route
 * or grant is installed. A verified envelope remains non-attested diagnostic evidence.
 */
export async function ingestPaymentDiagnostic(pool:Pool,actorId:string,providerCode:string,raw:Uint8Array,headers:Readonly<Record<string,string>>,providers:ReadonlyMap<string,PaymentProviderVerifier>,signal:AbortSignal){
 if(typeof actorId!=='string'||!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(actorId))throw Error('invalid actor');
 // External verification must finish before acquiring a database transaction.
 const event=await verifyPaymentEvidence(providerCode,raw,headers,providers,signal);
 signal.throwIfAborted();
 const receipt=await tx(pool,async client=>{
  signal.throwIfAborted();
  const result=await importPaymentDiagnostic(client,actorId,event);
  signal.throwIfAborted();
  if(!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(result.id)||result.reasons.length>32)throw Error('invalid diagnostic receipt');
  return {id:result.id,replayed:result.replayed,reasons:[...result.reasons]};
 });
 return {...receipt,payloadHash:event.payloadHash,sourceAttested:false as const,creditEnabled:false as const,payoutEnabled:false as const};
}
