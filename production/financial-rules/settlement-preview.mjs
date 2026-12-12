// Internal draft calculation only. No authorization, persistence or financial execution.
import {createHash} from 'node:crypto';
import {calculate} from './calculator.mjs';
const cents=(v)=>{if(typeof v!=='string'||!/^(0|[1-9][0-9]*)$/.test(v)||v.length>19||BigInt(v)>9223372036854775807n)throw Error('invalid cents');return BigInt(v)};
const uuid=v=>{if(typeof v!=='string'||!(/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/).test(v))throw Error('invalid identity');return v};
const ordered=(items,convert)=>{if(!Array.isArray(items))throw Error('invalid inputs');const ids=new Set();return items.map(row=>{const id=uuid(row.id);if(ids.has(id))throw Error('duplicate input');ids.add(id);return {id,...convert(row)}}).sort((a,b)=>a.id<b.id?-1:a.id>b.id?1:0)};
const total=items=>items.reduce((sum,r)=>sum+cents(r.amountCents),0n);
export function previewSettlement(input){
 const listingId=uuid(input.listingId),listingVersionId=uuid(input.listingVersionId),ruleVersionId=uuid(input.ruleVersionId);
 if(input.listingStatus!=='live'||input.shareholderListing!==false||input.unresolvedObligations!==false||input.hasRefunds!==false||input.ruleStatus!=='approved')throw Error('settlement prerequisites not met');
 const shipments=ordered(input.shipments,r=>{if(!['sold','written_off'].includes(r.disposition)||r.reconciled!==true)throw Error('unresolved shipment');return {disposition:r.disposition,reconciled:true}});
 if(!shipments.length)throw Error('no shipments');
 const contributions=ordered(input.contributions,r=>{cents(r.amountCents);return {source:r.source,amountCents:r.amountCents,ledgerTransactionId:uuid(r.ledgerTransactionId)}});
 const receiptOrPayment=r=>{const shipmentId=uuid(r.shipmentId);if(!shipments.some(s=>s.id===shipmentId)||r.reconciled!==true)throw Error('unreconciled movement');cents(r.amountCents);if(cents(r.amountCents)===0n)throw Error('zero movement');return {shipmentId,amountCents:r.amountCents,ledgerTransactionId:uuid(r.ledgerTransactionId),reconciled:true}};
 const receipts=ordered(input.receipts,receiptOrPayment),payments=ordered(input.payments,receiptOrPayment);
 if(shipments.some(s=>s.disposition==='sold'&&!receipts.some(r=>r.shipmentId===s.id)))throw Error('sold shipment has no confirmed receipt');
 const transactions=[...contributions,...receipts,...payments].map(r=>r.ledgerTransactionId);
 if(new Set(transactions).size!==transactions.length)throw Error('reused ledger transaction');
 const escrow=cents(input.escrowCents);
 const snapshot={listingId,listingVersionId,ruleVersionId,ruleStatus:'approved',listingStatus:'live',shareholderListing:false,unresolvedObligations:false,hasRefunds:false,poolPctMillionths:input.poolPctMillionths,escrowCents:escrow.toString(),shipments,contributions,receipts,payments};
 const calculation=calculate({receiptsCents:total(receipts).toString(),paidCostCents:total(payments).toString(),poolPctMillionths:input.poolPctMillionths,contributions:contributions.map(r=>({id:r.id,source:r.source,capitalCents:r.amountCents})),shareholderListing:false});
 if(cents(calculation.escrow)!==escrow)throw Error('escrow reconciliation mismatch');
 // The approved-rule flag is caller-supplied evidence, not approval or authority.
 // Existing draft fee/rounding assumptions are explicitly non-executable.
 return {status:'preview_only',executionEnabled:false,calculationVersion:'reference-draft-v1',inputHash:createHash('sha256').update(JSON.stringify(snapshot)).digest('hex'),snapshot,calculation};
}
