import type {CancellationAction,CancellationReview} from '../api/adminReviewModels';

// The restricted read model returns aggregate and page evidence from one statement.
// Reject contradictions, without treating a partial page as a complete audit.
export function validateCancellationEvidence(review:CancellationReview,offset:number):CancellationReview {
 const invalid=():never=>{throw Error('Inconsistent cancellation evidence');};
 if(!Number.isSafeInteger(offset)||offset<0||offset>100000)return invalid();
 const count=BigInt(review.contributionCount),remaining=count>BigInt(offset)?count-BigInt(offset):0n;
 const expected=remaining>100n?100n:remaining;
 if(BigInt(review.items.length)!==expected||review.hasMore!==(remaining>100n))return invalid();
 let gross=0n,refunds=0n,refundCount=0n,unmatched=0n;
 const journals=new Set<string>(),refundIds=new Set<string>();
 for(const row of review.items){
  const amount=BigInt(row.amountCents);
  if(amount<=0n||journals.has(row.originalJournalId))return invalid();
  journals.add(row.originalJournalId);gross+=amount;
  if(!row.originalMatched||row.refundId!==null&&row.refundMatched!==true)unmatched++;
  if(row.refundId!==null){
   if(row.refundCents===null||row.refundJournalId===null||refundIds.has(row.refundId)||journals.has(row.refundJournalId))return invalid();
   const refunded=BigInt(row.refundCents);
   if(refunded<=0n||row.refundMatched===true&&refunded!==amount)return invalid();
   refunds+=refunded;refundCount++;refundIds.add(row.refundId);journals.add(row.refundJournalId);
  }
 }
 const totals=[BigInt(review.grossCents),BigInt(review.refundedCents),BigInt(review.refundCount),BigInt(review.unmatchedCount)];
 const page=[gross,refunds,refundCount,unmatched];
 if(page.some((value,i)=>value>totals[i]!))return invalid();
 if(offset===0&&!review.hasMore&&page.some((value,i)=>value!==totals[i]!))return invalid();
 return review;
}

export function hasCompleteRefundEvidence(review:CancellationReview):boolean{
 return review.request?.status==='executed'&&review.request.executedAt!==null&&review.listingStatus==='cancelled'&&
 BigInt(review.refundedCents)===BigInt(review.grossCents)&&BigInt(review.refundCount)===BigInt(review.contributionCount)&&
 BigInt(review.unmatchedCount)===0n&&review.escrowCents!==null&&BigInt(review.escrowCents)===0n;
}

export type CancellationIntent={action:CancellationAction;listingId:string;listingVersion:number;requestId:string|null;requestVersion:number|null;priorRequestId?:string|null;reason:string};
// A fresh domain read can establish an exact outcome, not original HTTP or executor attribution.
export function observedCancellation(intent:CancellationIntent,review:CancellationReview,owner:string):boolean{
 const r=review.request;if(!r||review.listingId!==intent.listingId||r.listingVersion!==intent.listingVersion)return false;
 if(intent.action==='propose')return intent.priorRequestId!==undefined&&r.id!==intent.priorRequestId&&r.status==='proposed'&&r.version===1&&r.requestedBy===owner&&r.reason===intent.reason&&review.listingVersion===intent.listingVersion;
 if(r.id!==intent.requestId||r.version!==(intent.requestVersion??0)+1||r.requestedBy===owner)return false;
 if(intent.action==='approve'||intent.action==='reject')return r.status===(intent.action==='approve'?'approved':'rejected')&&r.decidedBy===owner&&r.decisionReason===intent.reason;
 return review.listingVersion===intent.listingVersion+1&&hasCompleteRefundEvidence(review);
}
