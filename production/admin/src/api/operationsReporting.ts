import {request} from './client';
import {validRange} from './financialOverview';
import type {paths} from './schema';
type Overview=paths['/api/v1/staff/reports/operations-overview']['get']['responses'][200]['content']['application/json'];
type Activity=paths['/api/v1/staff/reports/operations-activity']['get']['responses'][200]['content']['application/json'];
const invalid=():never=>{throw Error('Invalid operations report');};
const obj=(v:unknown):Record<string,unknown>=>v&&typeof v==='object'&&!Array.isArray(v)?v as Record<string,unknown>:invalid();
const count=(v:unknown):string=>typeof v==='string'&&/^\d+$/.test(v)?v:invalid();
const counts=(v:unknown)=>Object.fromEntries(Object.entries(obj(v)).map(([k,x])=>[k,count(x)]));
const timestamp=(v:unknown):string=>typeof v==='string'&&Number.isFinite(Date.parse(v))?v:invalid();
export function decodeOperationsOverview(v:unknown):Overview{
 const o=obj(v);if(typeof o.amendmentAware!=='boolean')return invalid();
 return {liveListings:count(o.liveListings),shipmentStages:counts(o.shipmentStages),expenseStatuses:counts(o.expenseStatuses),amendmentAware:o.amendmentAware,asOf:timestamp(o.asOf)};
}
export function decodeOperationsActivity(v:unknown):Activity{
 const o=obj(v);if(o.amendmentAware!==true||o.dateBasis!=='created_at_utc'||o.effectiveStepBasis!=='current_approved_shipments_created_in_window')return invalid();
 return {amendmentAware:true,dateBasis:'created_at_utc',effectiveStepBasis:'current_approved_shipments_created_in_window',asOf:timestamp(o.asOf),executionActions:counts(o.executionActions),expenseCurrentStatuses:counts(o.expenseCurrentStatuses),amendmentActions:counts(o.amendmentActions),incidentActions:counts(o.incidentActions),effectiveStepCurrentStatuses:counts(o.effectiveStepCurrentStatuses)};
}
export const operationsReporting={
 overview:async()=>decodeOperationsOverview(await request<unknown>('GET','/api/v1/staff/reports/operations-overview')),
 activity:async(from:string,until:string)=>{if(!validRange(from,until))return invalid();return decodeOperationsActivity(await request<unknown>('GET','/api/v1/staff/reports/operations-activity?'+new URLSearchParams({from,until})));},
};
