import type {Pool} from 'pg';
import {assertPaymentEvidence,type PaymentEvidence} from './payment-provider-port.js';
/** Operator-only import of non-attested normalized evidence, never a credit or payout. */
export async function importPaymentDiagnostic(pool:Pick<Pool,'query'>,actorId:string,event:PaymentEvidence){
 assertPaymentEvidence(event);
 if(typeof actorId!=='string'||!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(actorId))throw Error('invalid actor');
 const {rows}=await pool.query<{result:unknown}>('SELECT public.import_payment_diagnostic($1,$2,$3,$4,$5,$6::bigint,$7::bigint,$8,$9) result',[actorId,event.providerCode,event.eventId,event.transactionRef,event.merchantReference,event.amountCents,event.feeCents,event.outcome,event.payloadHash]);
 const r=rows[0]?.result;
 if(rows.length!==1||!r||typeof r!=='object'||!('id' in r)||typeof r.id!=='string'||!('replayed' in r)||typeof r.replayed!=='boolean'||!('reasons' in r)||!Array.isArray(r.reasons)||!r.reasons.every(x=>typeof x==='string')||!('sourceAttested' in r)||r.sourceAttested!==false||!('creditEnabled' in r)||r.creditEnabled!==false||!('payoutEnabled' in r)||r.payoutEnabled!==false)throw Error('invalid payment diagnostic receipt');
 return r;
}
