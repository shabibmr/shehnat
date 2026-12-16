import {request} from './client';
import {uuid} from './overrun';
import type {paths} from './schema';
type Report=paths['/api/v1/staff/listings/{id}/funding-reconciliation']['get']['responses'][200]['content']['application/json'];
const invalid=():never=>{throw Error('Invalid funding reconciliation');};
const amount=(v:unknown):string=>typeof v==='string'&&/^-?\d+$/.test(v)?v:invalid();
const count=(v:unknown):number=>typeof v==='number'&&Number.isSafeInteger(v)&&v>=0?v:invalid();
export function decodeFunding(v:unknown,listingId:string):Report{
 if(!v||typeof v!=='object'||Array.isArray(v)||!uuid(listingId))return invalid();
 const o=v as Record<string,unknown>;
 if(o.listingId!==listingId||typeof o.status!=='string'||o.fundingOnlyBalanceMatches!==null&&typeof o.fundingOnlyBalanceMatches!=='boolean')return invalid();
 const contributionCount=count(o.contributionCount),unmatchedContributionCount=count(o.unmatchedContributionCount);
 if(unmatchedContributionCount>contributionCount)return invalid();
 return {listingId,status:o.status,contributionCount,unmatchedContributionCount,netContributedCents:amount(o.netContributedCents),escrowBalanceCents:o.escrowBalanceCents===null?null:amount(o.escrowBalanceCents),fundingOnlyBalanceMatches:o.fundingOnlyBalanceMatches};
}
export async function readFunding(listingId:string){
 if(!uuid(listingId))return invalid();
 return decodeFunding(await request<unknown>('GET',`/api/v1/staff/listings/${listingId}/funding-reconciliation`),listingId);
}
