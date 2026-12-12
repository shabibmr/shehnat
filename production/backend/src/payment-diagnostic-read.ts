import type {Pool} from 'pg';
import {assertPaymentEvidence,comparePaymentLookup,type PaymentEvidence,type PaymentLookupProvider} from './payment-provider-port.js';
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
/** Operator connection only; no new runtime grants. Exact amounts and no raw provider bytes. */
export async function readPaymentDiagnostic(pool:Pick<Pool,'query'>,id:string){
 if(typeof id!=='string'||!uuid.test(id))throw Error('invalid diagnostic identity');
 const {rows}=await pool.query<PaymentEvidence&{id:string}>(`SELECT id,provider_code "providerCode",event_id "eventId",transaction_ref "transactionRef",merchant_reference "merchantReference",currency_code "currency",amount_cents::text "amountCents",fee_cents::text "feeCents",outcome,payload_hash "payloadHash",false "executionEnabled" FROM public.payment_diagnostic_evidence WHERE id=$1`,[id]);
 if(rows.length!==1||rows[0].id!==id)throw Error('diagnostic not found');
 const {id:_,...event}=rows[0];
 assertPaymentEvidence(event);
 return {id,event,sourceAttested:false as const};
}
export async function compareStoredPaymentDiagnostic(pool:Pick<Pool,'query'>,id:string,providers:ReadonlyMap<string,PaymentLookupProvider>,signal:AbortSignal){
 signal.throwIfAborted();
 const evidence=await readPaymentDiagnostic(pool,id);
 return {id:evidence.id,payloadHash:evidence.event.payloadHash,sourceAttested:false,...await comparePaymentLookup(evidence.event,providers,signal)};
}
