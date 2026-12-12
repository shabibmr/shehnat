import {request,requestBlob} from './client';
export const uuid=(value:string)=>/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(value);
const id=(value:string)=>{if(!uuid(value))throw new Error('Invalid record ID');return value};
import type {paths} from './schema';
type QuoteOperation=paths['/api/v1/expenses/{id}/overrun-quote']['get'];
type SummaryOperation=paths['/api/v1/listings/{id}/overrun-requests']['get'];
type CommandsOperation=paths['/api/v1/staff/overrun/commands']['get'];
type ProposalOperation=paths['/api/v1/staff/expenses/{id}/overrun-requests']['post'];
type DecisionOperation=paths['/api/v1/staff/overrun-requests/{id}/decision']['post'];
type PrepareOperation=paths['/api/v1/staff/overrun/commands']['post'];
type RunOperation=paths['/api/v1/staff/overrun/commands/{id}/run']['post'];
export type OverrunQuote=QuoteOperation['responses'][200]['content']['application/json'];
export type OverrunSummary=SummaryOperation['responses'][200]['content']['application/json'];
export type OverrunItem=OverrunSummary['items'][number];
export type ExpenseList=paths['/api/v1/shipments/{id}/expenses']['get']['responses'][200]['content']['application/json'];
export type OverrunAction=DecisionOperation['requestBody']['content']['application/json']['action'];
export type Proposal=ProposalOperation['requestBody']['content']['application/json'];
export type Result=RunOperation['responses'][200]['content']['application/json'];
type CommandsResponse=CommandsOperation['responses'][200]['content']['application/json'];
export type RecoveryCommand=CommandsResponse['items'][number];
type PrepareResponse=PrepareOperation['responses'][200]['content']['application/json'];
type AbandonResponse=paths['/api/v1/staff/overrun/commands/{id}/abandon']['post']['responses'][200]['content']['application/json'];
type Capabilities=paths['/api/v1/staff/overrun/capabilities']['get']['responses'][200]['content']['application/json'];
type Discovery=paths['/api/v1/staff/overrun/discovery']['get']['responses'][200]['content']['application/json'];
type UploadResponse=paths['/api/v1/shipments/{id}/sale-evidence']['post']['responses'][201]['content']['application/json'];
export const overrun={
 abandon:(commandId:string,version:number,reason:string)=>request<AbandonResponse>('POST','/api/v1/staff/overrun/commands/'+id(commandId)+'/abandon',{version,reason}),
 commands:(offset=0)=>request<CommandsResponse>('GET','/api/v1/staff/overrun/commands?offset='+offset),
 prepare:(key:string,kind:'proposal'|'decision',targetId:string,payload:Proposal|{version:number;action:OverrunAction;reason:string})=>request<PrepareResponse>('POST','/api/v1/staff/overrun/commands',{key,kind,targetId,payload}),
 run:(commandId:string)=>request<Result>('POST','/api/v1/staff/overrun/commands/'+id(commandId)+'/run'),

 capabilities:()=>request<Capabilities>('GET','/api/v1/staff/overrun/capabilities'),
 discovery:(offset=0)=>request<Discovery>('GET','/api/v1/staff/overrun/discovery?offset='+offset),
 expenses:(shipment:string)=>request<ExpenseList>('GET','/api/v1/shipments/'+id(shipment)+'/expenses'),
 quote:(expense:string)=>request<OverrunQuote>('GET','/api/v1/expenses/'+id(expense)+'/overrun-quote'),
 summary:(listing:string,offset=0)=>request<OverrunSummary>('GET','/api/v1/listings/'+id(listing)+'/overrun-requests?offset='+offset),
 propose:(expense:string,body:Proposal,key:string)=>request<ProposalOperation['responses'][200]['content']['application/json']|ProposalOperation['responses'][201]['content']['application/json']>('POST','/api/v1/staff/expenses/'+id(expense)+'/overrun-requests',body,key),
 decide:(item:string,version:number,action:OverrunAction,reason:string)=>request<DecisionOperation['responses'][200]['content']['application/json']>('POST','/api/v1/staff/overrun-requests/'+id(item)+'/decision',{version,action,reason}),
 upload:(shipment:string,body:{filename:string;mimeType:string;base64:string})=>request<UploadResponse>('POST','/api/v1/shipments/'+id(shipment)+'/sale-evidence',{...body,documentType:'proceeds_evidence'}),
 evidence:(shipment:string,doc:string)=>requestBlob('/api/v1/shipments/'+id(shipment)+'/sale-evidence/'+id(doc))
};
export function allowedActions(status:string,gate:boolean,finance:boolean):OverrunAction[]{
 if(!finance)return [];
 return status==='proposed'?(gate?['approve','reject','cancel']:['reject','cancel']):status==='approved'?(gate?['execute','cancel']:['cancel']):[];
}
