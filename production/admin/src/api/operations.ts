import {captureApiSession,request} from './client';
import {overrun} from './overrun';
import type {paths} from './schema';
import type {ShipmentStep} from './endpoints';
import {readShipmentAmendments,type decodeAmendmentRead} from './amendmentRead';
type Command=paths['/api/v1/shipments/{id}/execution']['post']['requestBody']['content']['application/json'];
export type Evidence=NonNullable<Command['evidence']>;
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
 // Migration 065 deliberately preserves the original plan fields and projects
 // effective_* values separately. Never fall back to the original owner,
 // assignment or sequence: an explicitly cleared assignment is null.
 const steps=list(o.steps).map(x=>{const s=obj(x);return {id:str(s.id),sequence:int(s.effective_sequence_no),name:str(s.name),owner:str(s.effective_owner_kind),ownerUser:nullable(s.effective_owner_user_id),status:str(s.status),verification:bool(s.verification_required),completedBy:nullable(s.completed_by)};});
 if(new Set(steps.map(s=>s.id)).size!==steps.length||new Set(steps.map(s=>s.sequence)).size!==steps.length)throw Error('Invalid shipment execution steps');
 const version=int(o.version);
 const history=list(o.history).map(x=>{const h=obj(x);const event={id:str(h.id),stepId:nullable(h.step_id),actorId:nullable(h.actor_id),action:str(h.action),version:int(h.version),createdAt:str(h.created_at)};
  if(!event.id||event.actorId===''||!event.action||event.version<1||event.version>version||!Number.isFinite(Date.parse(event.createdAt)))throw Error('Invalid shipment execution history');
  return event;
 });
 // The server orders immutable events by execution version. Keep historical
 // removed Step IDs, but do not silently accept repeated or reversed events.
 if(new Set(history.map(h=>h.id)).size!==history.length||history.some((h,i)=>i>0&&h.version<=history[i-1]!.version))throw Error('Invalid shipment execution history');
 return {shipmentId:id,version,planRevision:int(o.planRevision),operationsTakeover:bool(o.operationsTakeover),derivedStage:o.derivedStage===null?null:int(o.derivedStage),steps,history};
}
export function decodeExpenses(v:unknown){const o=obj(v);return {hasMore:bool(o.hasMore),executionEnabled:bool(o.executionEnabled),paidCents:cents(o.paidCents),items:list(o.items).map(x=>{const e=obj(x);return {id:str(e.id),kind:str(e.expense_kind),description:str(e.description),status:str(e.status),version:int(e.version),planned:cents(e.planned_amount_cents),actual:cents(e.actual_amount_cents),paid:cents(e.paid_cents),journal:nullable(e.ledger_transaction_id),createdAt:str(e.created_at)};})};}
export type Execution=ReturnType<typeof decodeExecution>;
export type Action=Command['action'];
export type TransitionIntent={action:Action;version:number;planRevision:number;stepId?:string};
type PlanProjection=Pick<ReturnType<typeof decodeAmendmentRead>,'planRevision'|'plan'>;
type Requirements=ShipmentStep['requirements'];
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export function completionEvidence(requirements:ShipmentStep['requirements']|undefined,values:Record<string,string>):Evidence|null{
 if(!requirements||requirements.length>30||new Set(requirements.map(x=>x.document_type)).size!==requirements.length)return null;
 const out:Evidence=[];
 for(const r of requirements){const raw=Object.hasOwn(values,r.document_type)?values[r.document_type]:undefined;if(raw!==undefined&&typeof raw!=='string')return null;const id=(raw??'').trim();if(!id){if(r.required)return null;continue;}if(!uuid.test(id)||out.some(x=>x.documentVersionId.toLowerCase()===id.toLowerCase()))return null;out.push({documentType:r.document_type,documentVersionId:id});}
 return out;
}
// Required documents are authoritative in the current effective plan, including
// Steps introduced after initial approval. Original optional requirements remain
// available for original Steps; a disagreement in required documents fails closed.
export function matchingEffectivePlan(d:Execution|undefined,projection:PlanProjection|undefined):boolean{
 return !!(d&&projection&&projection.planRevision===d.planRevision&&projection.plan.length===d.steps.length&&projection.plan.every(p=>d.steps.some(s=>s.id===p.id&&s.sequence===p.sequence&&s.owner===p.owner&&s.ownerUser===p.assignee)));
}
export function effectiveCompletionRequirements(d:Execution|undefined,projection:PlanProjection|undefined,stepId:string|undefined,original:Requirements|undefined):Requirements|undefined{
 if(!d||!projection||!stepId||!matchingEffectivePlan(d,projection)||!d.steps.some(x=>x.id===stepId))return undefined;
 const step=projection.plan.find(x=>x.id===stepId);if(!step)return undefined;
 const required=step.requiredDocuments;
 if(required.length>30||new Set(required).size!==required.length||required.some(x=>!x.trim()||x.length>100))return undefined;
 if(original&&(original.some(x=>x.required&&!required.includes(x.document_type))||required.some(x=>!original.some(r=>r.required&&r.document_type===x))))return undefined;
 const result:Requirements=[...required.map(document_type=>({document_type,required:true})),...(original??[]).filter(x=>!x.required&&!required.includes(x.document_type))];
 if(result.length>30||new Set(result.map(x=>x.document_type)).size!==result.length)return undefined;
 return result;
}
export function canConfirmTransition(d:Execution|undefined,actorId:string,intent:TransitionIntent|null,canOperate:boolean,refreshing:boolean,evidence:Evidence|null|undefined):boolean{
 return !!(d&&intent&&canOperate&&!refreshing&&intent.version===d.version&&intent.planRevision===d.planRevision&&allowedAction(d,actorId,intent.stepId)===intent.action&&(intent.action!=='complete'||evidence!=null));
}
export function allowedAction(d:Execution,actorId:string,stepId?:string):Action|null{
 if(!stepId)return d.version===0?'activate':null;
 if(d.version===0)return null;
 const s=d.steps.find(x=>x.id===stepId);if(!s)return null;
 const ownsStep=(s.owner==='operations'&&(s.ownerUser===null||s.ownerUser===actorId))||(s.owner==='manager'&&d.operationsTakeover);
 if(s.status==='pending'&&ownsStep&&d.steps.every(x=>x.sequence>=s.sequence||x.status==='verified'||x.status==='skipped'||(x.status==='done'&&!x.verification)))return 'start';
 if(s.status==='in_progress'&&ownsStep)return 'complete';
 if(s.status==='done'&&s.verification&&s.completedBy&&s.completedBy!==actorId)return 'verify';
 return null;
}
// The SQL receipt in migrations 056/065 is bound to the shipment and the
// next execution version. A malformed or foreign receipt is not success.
export function decodeExecutionReceipt(v:unknown,shipmentId:string,previousVersion:number){
 const o=obj(v),version=int(o.version),derivedStage=o.derivedStage===null?null:int(o.derivedStage);
 if(str(o.shipmentId)!==shipmentId||!Number.isSafeInteger(previousVersion)||previousVersion<0||version!==previousVersion+1)throw Error('Unrecognized shipment transition receipt; refresh before retry');
 return {shipmentId,version,derivedStage};
}
export function expensePageCursor(page:ReturnType<typeof decodeExpenses>):string|undefined{
 if(!page.hasMore||page.items.length!==100||new Set(page.items.map(x=>x.id)).size!==page.items.length)return undefined;
 const last=page.items.at(-1)?.id;return last&&uuid.test(last)?last:undefined;
}
export const operations={
 execution:async(id:string)=>decodeExecution(await request<unknown>('GET',`/api/v1/shipments/${id}/execution`),id),
 expenses:async(id:string,after?:string)=>{
  if(after!==undefined&&!uuid.test(after))throw Error('Invalid expense cursor');
  const result=decodeExpenses(await request<unknown>('GET','/api/v1/shipments/'+id+'/expenses'+(after?'?after='+after:'')));
  if(new Set(result.items.map(x=>x.id)).size!==result.items.length||after&&result.items.some(x=>x.id===after))throw Error('Invalid expense page');
  return result;
 },
 act:async(id:string,version:number,action:Action,stepId?:string,evidence?:Evidence)=>{const body:Command={version,action,...(stepId?{stepId}:{}),...(action==='complete'&&evidence?{evidence}:{})};return decodeExecutionReceipt(await request<unknown>('POST',`/api/v1/shipments/${id}/execution`,body),id,version);},
};

// Re-read current authorization and both projections immediately before the
// versioned command. SQL remains the authority for funding, evidence, gates
// and concurrency; never retry a failed or ambiguous transition automatically.
export async function executeReviewedTransition(shipmentId:string,actorId:string,intent:TransitionIntent,original:Requirements|undefined,values:Record<string,string>,reviewedEvidence:Evidence|null|undefined){
 if(!uuid.test(shipmentId))throw Error('Invalid shipment');
 const ensure=captureApiSession();
 const [execution,plan,capability]=await Promise.all([operations.execution(shipmentId),readShipmentAmendments(shipmentId,0),overrun.capabilities()]);
 ensure();
 const freshEvidence=intent.action==='complete'?completionEvidence(effectiveCompletionRequirements(execution,plan,intent.stepId,original),values):undefined;
 if(!matchingEffectivePlan(execution,plan)||!canConfirmTransition(execution,actorId,intent,capability.operations===true,false,freshEvidence)||JSON.stringify(freshEvidence)!==JSON.stringify(reviewedEvidence))throw Error('Shipment review changed; review the current state before submitting.');
 const receipt=await operations.act(shipmentId,intent.version,intent.action,intent.stepId,freshEvidence??undefined);
 ensure();
 return receipt;
}
