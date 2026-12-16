import {request} from './client';
import type {paths} from './schema';
import {uuid} from './overrun';
type Treasury=paths['/api/v1/staff/reports/treasury-overview']['get']['responses'][200]['content']['application/json'];
type Financial=paths['/api/v1/staff/reports/financial-overview']['get']['responses'][200]['content']['application/json'];
type Activity=paths['/api/v1/staff/reports/treasury-activity']['get']['responses'][200]['content']['application/json'];
const invalid=():never=>{throw Error('Invalid financial report');};
const obj=(v:unknown):Record<string,unknown>=>v&&typeof v==='object'&&!Array.isArray(v)?v as Record<string,unknown>:invalid();
const money=(v:unknown,signed=false):string=>typeof v==='string'&&(signed?/^-?\d+$/:/^\d+$/).test(v)?v:invalid();
const timestamp=(v:unknown):string=>typeof v==='string'&&Number.isFinite(Date.parse(v))?v:invalid();
function amounts(v:unknown,signed=false){return Object.fromEntries(Object.entries(obj(v)).map(([k,x])=>[k,money(x,signed)]));}
export function decodeTreasury(v:unknown):Treasury{const o=obj(v);return {treasuryBalanceCents:money(o.treasuryBalanceCents,true),proposedRequestCents:money(o.proposedRequestCents),approvedRequestCents:money(o.approvedRequestCents),grossExecutedContributionCents:money(o.grossExecutedContributionCents),fundingStatuses:amounts(o.fundingStatuses),asOf:timestamp(o.asOf)};}
export function decodeFinancial(v:unknown):Financial{const o=obj(v);if(o.reconciliationStatus!=='not_certified')return invalid();return {accountBalancesCents:amounts(o.accountBalancesCents,true),withdrawalStatuses:amounts(o.withdrawalStatuses),reconciliationStatus:'not_certified',asOf:timestamp(o.asOf)};}
const day=(v:string)=>{if(!/^\d{4}-\d{2}-\d{2}$/.test(v)||v.startsWith('0000'))return NaN;const d=Date.parse(v+'T00:00:00Z');return Number.isFinite(d)&&new Date(d).toISOString().slice(0,10)===v?d:NaN;};
export function validRange(from:string,until:string){const n=(day(until)-day(from))/86400000;return n>0&&n<=366;}
export async function readTreasuryActivity(from:string,until:string,after:string|null){
 if(!validRange(from,until)||after!==null&&!uuid(after))return invalid();
 const q=new URLSearchParams({from,until,limit:'100'});if(after)q.set('after',after);
 const p=await request<Activity>('GET','/api/v1/staff/reports/treasury-activity?'+q);
 if(!Array.isArray(p.items)||p.items.length>100||p.dateBasis!=='created_at_utc'||p.statusBasis!=='current'||p.nextCursor!==null&&(!uuid(p.nextCursor)||p.nextCursor===after))return invalid();
 timestamp(p.asOf);for(const i of p.items){if(!uuid(i.id)||!uuid(i.listingId)||!['waiver_stand_in','overdue_fill','overrun_fill'].includes(i.requestType)||!['proposed','approved','rejected','executed','cancelled'].includes(i.status))return invalid();money(i.amountCents);timestamp(i.createdAt);}
 return p;
}
export const financialOverview={treasury:async()=>decodeTreasury(await request<unknown>('GET','/api/v1/staff/reports/treasury-overview')),financial:async()=>decodeFinancial(await request<unknown>('GET','/api/v1/staff/reports/financial-overview'))};
