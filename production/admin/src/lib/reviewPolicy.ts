import {usdToCents} from './format';
import type {DecisionAction,ShareholderReview} from '../api/endpoints';
export function exposureDecision(defaultCents:string|null|undefined,canOverride:boolean,override:boolean,input:string,tradingVerified:boolean,reason:string){
 const valid=(v:string|null|undefined):v is string=>typeof v==='string'&&/^[0-9]{1,18}$/.test(v)&&BigInt(v)>0n;
 if(!tradingVerified)return {error:'Verify trading evidence before approving.'};
 if(override){
  if(!canOverride)return {error:'Only the owner can override exposure.'};
  const cents=usdToCents(input);
  if(!valid(cents))return {error:'Enter a positive exposure limit within the allowed range.'};
  if(!reason.trim()||reason.trim().length>1000)return {error:'An override reason is required (maximum 1000 characters).'};
  return {exposureLimitCents:cents};
 }
 if(!valid(defaultCents))return {error:'The platform exposure limit is not configured.'};
 return {exposureLimitCents:defaultCents};
}
export function decisionNeedsReason(action:DecisionAction,override=false){return action!=='approve'||override;}
export function validReviewerSelection(items:{id:string}[],selected:string,current:string|null){return selected!==current&&items.some(x=>x.id===selected);}

// The transport contract requires all these fields, but the UI guard must
// still reject older or malformed responses that omit approval-critical data.
// Keep the generated type strict and explicitly model the defensive boundary.
type UntrustedApprovalFields = 'shareholderListing'|'financialRulesReady'|'independentApprover'|'standInCents';
type ShareholderApprovalInput =
 Pick<ShareholderReview,'version'|'waiverRequested'|'buyerPartyId'|'managerShareholder'|'financialExecutionEnabled'|'buyerEligible'> &
 {[K in UntrustedApprovalFields]?: ShareholderReview[K]|undefined};

/** UI guard only; the server still enforces authorization, eligibility and posting. */
export function shareholderApprovalError(review:ShareholderApprovalInput|undefined,version:number|undefined,unavailable:boolean):string|undefined{
 if(unavailable||!review||version===undefined||review.version!==version||typeof review.shareholderListing!=='boolean')
  return 'Reload and verify the current Shareholder review before approval.';
 if((review.shareholderListing||review.waiverRequested||review.buyerPartyId||review.managerShareholder)&&(!review.financialExecutionEnabled||review.financialRulesReady!==true))
  return 'Shareholder release gates or approved rule terms are unavailable.';
 if(review.buyerPartyId&&!review.buyerEligible)return 'Selected Shareholder Buyer is no longer eligible.';
 if(review.waiverRequested){
  if(!review.shareholderListing||!review.buyerPartyId||typeof review.standInCents!=='string'||!/^[1-9][0-9]*$/.test(review.standInCents))
   return 'An eligible Shareholder Buyer and approved exact-cent stand-in are required.';
  if(review.independentApprover!==true)return 'The waiver authorizer cannot approve this Listing.';
 }
 return undefined;
}
