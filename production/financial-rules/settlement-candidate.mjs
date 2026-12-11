// Non-executable candidate derived from operator diagnostic records. No DB write or approval.
import {previewSettlement} from './settlement-preview.mjs';
export function buildSettlementCandidate(diagnostic){
 if(diagnostic?.executionEnabled!==false||diagnostic.eligibleForApproval!==false||!Array.isArray(diagnostic.blockers)||diagnostic.blockers.length!==0)throw Error('diagnostic blocked');
 const {listing,shipments,contributions,receipts,payments,pending}=diagnostic.snapshot;
 if(listing.rule_effective!==true||Object.values(pending).some(v=>v!==false))throw Error('unresolved rule or obligation');
 if([...contributions,...receipts,...payments].some(r=>r.journal_valid!==true))throw Error('source journal mismatch');
 if(contributions.some(r=>r.refunded!==false||r.listing_version_id!==listing.approved_version_id))throw Error('contribution mismatch');
 const movement=r=>({id:r.id,shipmentId:r.shipment_id,amountCents:r.amount_cents,ledgerTransactionId:r.ledger_transaction_id,reconciled:true});
 const result=previewSettlement({listingId:listing.id,listingVersionId:listing.approved_version_id,ruleVersionId:listing.financial_rule_version_id,listingStatus:listing.status,ruleStatus:listing.rule_status,shareholderListing:listing.shareholder_listing,hasRefunds:false,unresolvedObligations:false,poolPctMillionths:listing.pool_pct_millionths,escrowCents:listing.escrow_cents,
 shipments:shipments.map(r=>({id:r.id,disposition:r.has_confirmed_sale?'sold':'written_off',reconciled:r.derived_stage>=5&&r.unresolved_sale===false&&r.unresolved_expense===false&&((r.has_confirmed_sale===true)!==(r.has_executed_writeoff===true))})),
 contributions:contributions.map(r=>({id:r.id,source:r.source,amountCents:r.amount_cents,ledgerTransactionId:r.ledger_transaction_id})),receipts:receipts.map(movement),payments:payments.map(movement)});
 return {...result,eligibleForApproval:false,sourceDiagnosticHash:diagnostic.inputHash,policyStatus:'unapproved_reference_only'};
}
