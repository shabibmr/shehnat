import {usdToCents} from './format';
import type {DecisionAction} from '../api/endpoints';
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
