import {ApiError,captureApiSession,request} from '../api/client';
import type {paths} from '../api/schema';
type Body=paths['/api/v1/staff/listing-reviews/{id}/terms-offer']['post']['requestBody']['content']['application/json'];
export function termsOfferBody(version:number,manager:string,investor:string,minimum:string,reason:string):Body|null{
 if(!Number.isSafeInteger(version)||version<1||version>2147483647||!/^\d{2}$/.test(manager)||!/^\d{2}$/.test(investor))return null;
 const managerCapitalPct=Number(manager),investorProfitPct=Number(investor);
 if(managerCapitalPct<20||managerCapitalPct>90||investorProfitPct<40||investorProfitPct>95)return null;
 const m=/^(\d{1,8})(?:\.(\d{1,2}))?$/.exec(minimum.trim());
 if(!m)return null;
 const cents=BigInt(m[1]!)*100n+BigInt((m[2]??'').padEnd(2,'0'));
 if(cents<1n||cents>9999999999n||!reason.trim()||reason.trim().length>1000)return null;
 return {version,managerCapitalPct,investorProfitPct,minimumInvestmentCents:cents.toString(),reason:reason.trim()};
}

type Receipt=paths['/api/v1/staff/listing-reviews/{id}/terms-offer']['post']['responses'][200]['content']['application/json'];
const uuid=(v:unknown):v is string=>typeof v==='string'&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
const record=(v:unknown):v is Record<string,unknown>=>!!v&&typeof v==='object'&&!Array.isArray(v);
const timestamp=(v:unknown):v is string=>typeof v==='string'&&Number.isFinite(Date.parse(v));

export class TermsOfferReceiptError extends Error {
 constructor(){super('Revised terms receipt could not be verified');}
}

// Migration 035 returns the immutable offer with the exact submitted terms.
// A malformed or mismatched 2xx response is not a successful acknowledgement.
export function decodeTermsOfferReceipt(value:unknown,reviewId:string,body:Body):Receipt {
 if(!record(value)||!uuid(value.id)||!uuid(value.approval_request_id)||value.approval_request_id.toLowerCase()!==reviewId.toLowerCase()||
  !uuid(value.listing_version_id)||!uuid(value.proposed_by)||value.manager_capital_pct!==body.managerCapitalPct||
  value.investor_profit_pct!==body.investorProfitPct||value.minimum_investment_cents!==body.minimumInvestmentCents||
  value.reason!==body.reason||!timestamp(value.created_at)||!timestamp(value.expires_at)||
  Date.parse(value.expires_at)<=Date.parse(value.created_at))throw new TermsOfferReceiptError();
 return {id:value.id,approval_request_id:value.approval_request_id,listing_version_id:value.listing_version_id,proposed_by:value.proposed_by,
  manager_capital_pct:body.managerCapitalPct,investor_profit_pct:body.investorProfitPct,minimum_investment_cents:body.minimumInvestmentCents,
  reason:body.reason,created_at:value.created_at,expires_at:value.expires_at};
}

type Confirmation={key:string;assertSession:()=>void};
const offerKey=(id:string,body:Body)=>JSON.stringify([id,body.version,body.managerCapitalPct,body.investorProfitPct,body.minimumInvestmentCents,body.reason]);
export function confirmTermsOffer(id:string,body:Body):Confirmation{
 return {key:offerKey(id,body),assertSession:captureApiSession()};
}
export function matchesTermsOfferConfirmation(confirmation:Confirmation|null,id:string,body:Body|null):boolean{
 return !!confirmation&&!!body&&confirmation.key===offerKey(id,body);
}
export async function submitConfirmedTermsOffer(id:string,body:Body,confirmation:Confirmation|null):Promise<Receipt>{
 if(!confirmation||!matchesTermsOfferConfirmation(confirmation,id,body)||!uuid(id))throw new ApiError(409,'stale_version');
 confirmation.assertSession();
 const receipt=await request<unknown>('POST','/api/v1/staff/listing-reviews/'+encodeURIComponent(id)+'/terms-offer',body);
 confirmation.assertSession();
 return decodeTermsOfferReceipt(receipt,id,body);
}
