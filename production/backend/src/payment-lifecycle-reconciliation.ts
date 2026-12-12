import type {Pool} from 'pg';
import {readPaymentDiagnostic} from './payment-diagnostic-read.js';
import {classifyPaymentEvidence,type PaymentRequestSnapshot} from './payment-provider-port.js';
/** Operator-only read snapshot; never transitions request, webhook or journal state. */
export async function reconcilePaymentLifecycle(pool:Pick<Pool,'connect'>,diagnosticId:string){
 const c=await pool.connect();let broken=false;
 try{
  await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
  const {event}=await readPaymentDiagnostic(c,diagnosticId);
  const q=await c.query<PaymentRequestSnapshot&{id:string;version:number;expired:boolean}>(`SELECT id,provider_code "providerCode",merchant_reference "merchantReference",currency_code "currency",amount_cents::text "amountCents",status,version,coalesce(expires_at<=transaction_timestamp(),false) expired FROM public.payment_requests WHERE merchant_reference=$1`,[event.merchantReference]);
  const t=await c.query<{id:string;request_id:string;amount_cents:string;fee_cents:string;currency_code:string;status:string;ledger_transaction_id:string|null}>(`SELECT id,payment_request_id request_id,amount_cents::text,fee_cents::text,currency_code,status,ledger_transaction_id FROM public.payment_transactions WHERE provider_code=$1 AND provider_transaction_ref=$2`,[event.providerCode,event.transactionRef]);
  const w=await c.query<{payload_hash:string;status:string;signature_verified:boolean;payment_transaction_id:string|null}>(`SELECT payload_hash,status,signature_verified,payment_transaction_id FROM public.payment_webhook_events WHERE provider_code=$1 AND provider_event_id=$2`,[event.providerCode,event.eventId]);
  if([q,t,w].some(x=>x.rows.length>1))throw Error('ambiguous payment records');
  const request=q.rows[0]??null,transaction=t.rows[0]??null,webhook=w.rows[0]??null;
  const classification=classifyPaymentEvidence(event,request,null);
  const reasons=[...classification.reasons];
  if(transaction&&(!request||transaction.request_id!==request.id||transaction.amount_cents!==event.amountCents||transaction.fee_cents!==event.feeCents||transaction.currency_code!==event.currency))reasons.push('transaction_mismatch');
  if(webhook&&(webhook.payload_hash!==event.payloadHash||webhook.signature_verified!==true||(webhook.payment_transaction_id!==null&&webhook.payment_transaction_id!==transaction?.id)))reasons.push('webhook_mismatch');
  if(request?.expired===true)reasons.push('request_expired');
  if(transaction?.status==='failed'&&event.outcome==='confirmed')reasons.push('transaction_outcome_conflict');
  if((transaction?.status==='confirmed'||transaction?.status==='credited')&&event.outcome!=='confirmed')reasons.push('transaction_outcome_conflict');
  if(webhook?.status==='processed'&&(!transaction||webhook.payment_transaction_id!==transaction.id))reasons.push('processed_webhook_binding_missing');
  if(!webhook)reasons.push('webhook_not_recorded');
  if(!transaction)reasons.push('transaction_not_recorded');
  if(transaction?.status==='credited'||request?.status==='credited')reasons.push('existing_credit_requires_ledger_review');
  await c.query('COMMIT');
  return {diagnosticId,requestId:request?.id??null,requestVersion:request?.version??null,requestStatus:request?.status??null,transactionId:transaction?.id??null,transactionStatus:transaction?.status??null,webhookStatus:webhook?.status??null,reasons,sourceAttested:false as const,externalFinalityVerified:false as const,creditEnabled:false as const,payoutEnabled:false as const};
 }catch(e){try{await c.query('ROLLBACK')}catch{broken=true}throw e}finally{c.release(broken)}
}
