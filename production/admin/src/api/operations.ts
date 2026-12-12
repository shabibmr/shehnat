import {request} from './client';
type RecordValue=Record<string,unknown>;
function obj(v:unknown):RecordValue{if(!v||typeof v!=='object'||Array.isArray(v))throw Error('Invalid shipment response');return v as RecordValue;}
function str(v:unknown):string{if(typeof v!=='string')throw Error('Invalid shipment response');return v;}
function nullable(v:unknown):string|null{return v===null?null:str(v);}
function int(v:unknown):number{if(typeof v!=='number'||!Number.isSafeInteger(v)||v<0)throw Error('Invalid shipment response');return v;}
function bool(v:unknown):boolean{if(typeof v!=='boolean')throw Error('Invalid shipment response');return v;}
function list(v:unknown):unknown[]{if(!Array.isArray(v))throw Error('Invalid shipment response');return v;}
function cents(v:unknown):string|null{if(v===null)return null;const value=str(v);if(!/^\d+$/.test(value))throw Error('Invalid expense amount');return value;}
export function decodeExecution(v:unknown,id:string){
 const o=obj(v);if(str(o.shipmentId)!==id)throw Error('Unexpected shipment');
 return {shipmentId:id,version:int(o.version),derivedStage:o.derivedStage===null?null:int(o.derivedStage),steps:list(o.steps).map(x=>{const s=obj(x);return {id:str(s.id),sequence:int(s.sequence_no),name:str(s.name),owner:str(s.owner_kind),ownerUser:nullable(s.owner_user_id),status:str(s.status),verification:bool(s.verification_required),completedBy:nullable(s.completed_by)};}),history:list(o.history).map(x=>{const h=obj(x);return {id:str(h.id),stepId:nullable(h.step_id),actorId:str(h.actor_id),action:str(h.action),version:int(h.version),createdAt:str(h.created_at)};})};
}
export function decodeExpenses(v:unknown){const o=obj(v);return {hasMore:bool(o.hasMore),executionEnabled:bool(o.executionEnabled),paidCents:cents(o.paidCents),items:list(o.items).map(x=>{const e=obj(x);return {id:str(e.id),kind:str(e.expense_kind),description:str(e.description),status:str(e.status),version:int(e.version),planned:cents(e.planned_amount_cents),actual:cents(e.actual_amount_cents),paid:cents(e.paid_cents),journal:nullable(e.ledger_transaction_id),createdAt:str(e.created_at)};})};}
type Execution=ReturnType<typeof decodeExecution>;
export type Action='activate'|'start'|'verify';
export function allowedAction(d:Execution,actorId:string,stepId?:string):Action|null{
 if(!stepId)return d.version===0?'activate':null;
 if(d.version===0)return null;
 const s=d.steps.find(x=>x.id===stepId);if(!s)return null;
 if(s.status==='pending'&&s.owner==='operations'&&(!s.ownerUser||s.ownerUser===actorId)&&d.steps.every(x=>x.sequence>=s.sequence||x.status==='verified'||(x.status==='done'&&!x.verification)))return 'start';
 if(s.status==='done'&&s.verification&&s.completedBy&&s.completedBy!==actorId)return 'verify';
 return null;
}
export const operations={
 execution:async(id:string)=>decodeExecution(await request<unknown>('GET',`/api/v1/shipments/${id}/execution`),id),
 expenses:async(id:string)=>decodeExpenses(await request<unknown>('GET',`/api/v1/shipments/${id}/expenses`)),
 act:(id:string,version:number,action:Action,stepId?:string)=>request<unknown>('POST',`/api/v1/shipments/${id}/execution`,{version,action,...(stepId?{stepId}:{})}),
};
