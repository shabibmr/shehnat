import {request,requestBlob} from './client';
export const uuid=(value:string)=>/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(value);
const id=(value:string)=>{if(!uuid(value))throw new Error('Invalid record ID');return value};
export interface OverrunQuote {quoteDigest?:string;shipmentId?:string;canPropose?:boolean;listingId:string;listingVersionId:string;expenseId:string;expenseVersion:number;amountCents:string;budgetExcessCents:string;proceedsCents:string;shortfallCents:string;availableCapitalCents:string;executionEnabled:boolean}
export interface OverrunItem {id:string;expense_id:string;shipment_id:string;can_decide:boolean;version:number;status:string;amount_cents:string;budget_excess_cents:string;proceeds_cents:string;shortfall_cents:string;reason:string;evidence_version_id:string;decision_reason:string|null;contribution_id:string|null;journal_id:string|null}
export interface OverrunSummary {listingId:string;originalTargetCents:string;initialCapitalCents:string;overrunCapitalCents:string;totalNetCapitalCents:string;reconciliationStatus:string;expectedEscrowCents:string;actualEscrowCents:string;items:OverrunItem[];hasMore:boolean;executionEnabled:boolean}
export interface ExpenseList {items:{id:string;description:string;status:string;version:number;actual_amount_cents:string|null}[];hasMore:boolean}
export type OverrunAction='approve'|'reject'|'cancel'|'execute';
export interface Proposal {quoteDigest:string;expenseVersion:number;reason:string;documentVersionId:string}
export interface Result {id:string;status:string;version:number;shortfallCents:string;replayed:boolean;contributionId?:string;journalId?:string}
export interface RecoveryCommand {id:string;kind:'proposal'|'decision';target_id:string;payload:Record<string,unknown>;created_at:string;outcome:(Result|{id:string;status:'abandoned';reason:string;version:number;replayed:boolean})|null;completed_at:string|null;version:number}
export const overrun={
 abandon:(commandId:string,version:number,reason:string)=>request<{id:string;status:string;version:number;replayed:boolean}>('POST','/api/v1/staff/overrun/commands/'+id(commandId)+'/abandon',{version,reason}),
 commands:(offset=0)=>request<{items:RecoveryCommand[];hasMore:boolean}>('GET','/api/v1/staff/overrun/commands?offset='+offset),
 prepare:(key:string,kind:'proposal'|'decision',targetId:string,payload:Proposal|{version:number;action:OverrunAction;reason:string})=>request<{id:string;outcome:Result|null}>('POST','/api/v1/staff/overrun/commands',{key,kind,targetId,payload}),
 run:(commandId:string)=>request<Result>('POST','/api/v1/staff/overrun/commands/'+id(commandId)+'/run'),

 capabilities:()=>request<{operations:boolean;finance:boolean}>('GET','/api/v1/staff/overrun/capabilities'),
 discovery:(offset=0)=>request<{items:{listing_id:string;listing_name:string;listing_number:string;shipment_id:string;shipment_name:string}[];hasMore:boolean}>('GET','/api/v1/staff/overrun/discovery?offset='+offset),
 expenses:(shipment:string)=>request<ExpenseList>('GET','/api/v1/shipments/'+id(shipment)+'/expenses'),
 quote:(expense:string)=>request<OverrunQuote>('GET','/api/v1/expenses/'+id(expense)+'/overrun-quote'),
 summary:(listing:string,offset=0)=>request<OverrunSummary>('GET','/api/v1/listings/'+id(listing)+'/overrun-requests?offset='+offset),
 propose:(expense:string,body:Proposal,key:string)=>request<Result>('POST','/api/v1/staff/expenses/'+id(expense)+'/overrun-requests',body,key),
 decide:(item:string,version:number,action:OverrunAction,reason:string)=>request<Result>('POST','/api/v1/staff/overrun-requests/'+id(item)+'/decision',{version,action,reason}),
 upload:(shipment:string,body:{filename:string;mimeType:string;base64:string})=>request<{documentVersionId:string;scanStatus:string}>('POST','/api/v1/shipments/'+id(shipment)+'/sale-evidence',{...body,documentType:'proceeds_evidence'}),
 evidence:(shipment:string,doc:string)=>requestBlob('/api/v1/shipments/'+id(shipment)+'/sale-evidence/'+id(doc))
};
export function allowedActions(status:string,gate:boolean,finance:boolean):OverrunAction[]{
 if(!finance)return [];
 return status==='proposed'?(gate?['approve','reject','cancel']:['reject','cancel']):status==='approved'?(gate?['execute','cancel']:['cancel']):[];
}
