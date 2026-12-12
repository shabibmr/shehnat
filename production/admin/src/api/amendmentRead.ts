import {request} from './client';

const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
function invalid():never {throw Error('Invalid shipment amendment response');}
function obj(v:unknown):Record<string,unknown>{if(!v||typeof v!=='object'||Array.isArray(v))return invalid();return v as Record<string,unknown>;}
function text(v:unknown){if(typeof v!=='string')return invalid();return v;}
function id(v:unknown){const s=text(v);if(!uuid.test(s))return invalid();return s;}
function integer(v:unknown){if(typeof v!=='number'||!Number.isSafeInteger(v)||v<0)return invalid();return v;}
function bool(v:unknown){if(typeof v!=='boolean')return invalid();return v;}
function date(v:unknown){if(v===null)return null;const s=text(v);if(!Number.isFinite(Date.parse(s)))return invalid();return s;}
function optionalText(v:unknown){return v===null?null:text(v);}
function optionalRevision(v:unknown){return v===null?null:integer(v);}
function list(v:unknown,max?:number){if(!Array.isArray(v)||(max!==undefined&&v.length>max))return invalid();return v as unknown[];}
function cents(v:unknown){const s=text(v);if(!/^\d+$/.test(s))return invalid();return s;}
export function decodeSnapshot(v:unknown){
 const steps=list(obj(v).steps).map(x=>{const s=obj(x);return {id:id(s.id),name:text(s.name),sequence:integer(s.sequenceNo),owner:text(s.ownerKind),assignee:s.ownerUserId===null?null:id(s.ownerUserId),duration:integer(s.durationDays),stageId:id(s.stageId),verificationRequired:bool(s.verificationRequired),costCents:cents(s.costCents),requiredDocuments:list(s.requiredDocuments).map(text)};});
 if(new Set(steps.map(s=>s.id)).size!==steps.length||new Set(steps.map(s=>s.sequence)).size!==steps.length)return invalid();
 return steps;
}
export type SnapshotStep=ReturnType<typeof decodeSnapshot>[number];
export function snapshotTotal(steps:SnapshotStep[]){return steps.reduce((sum,s)=>sum+BigInt(s.costCents),0n).toString();}
export function decodeAmendmentItem(v:unknown){
 const a=obj(v),before=decodeSnapshot(a.before_snapshot),after=decodeSnapshot(a.after_snapshot),changesCost=bool(a.changes_cost);
 if(changesCost!==(snapshotTotal(before)!==snapshotTotal(after)))return invalid();
 return {id:id(a.id),kind:text(a.kind),status:text(a.status),version:integer(a.version),baseRevision:integer(a.base_revision),appliedRevision:optionalRevision(a.applied_revision),changesCost,reason:text(a.reason),decisionReason:optionalText(a.decision_reason),createdAt:date(a.created_at),evidenceId:id(a.evidence_version_id),reviewerId:a.reviewer_id===null?null:id(a.reviewer_id),financeId:a.finance_id===null?null:id(a.finance_id),before,after};
}
export function decodeAmendmentRead(v:unknown,shipmentId:string){
 const o=obj(v);if(id(o.shipmentId)!==shipmentId)return invalid();
 const schedule=o.schedule===null?null:obj(o.schedule);
 const plan=list(obj(o.effectivePlan).steps).map(x=>{const s=obj(x);return {id:id(s.id),name:text(s.name),sequence:integer(s.sequenceNo),owner:text(s.ownerKind),assignee:s.ownerUserId===null?null:id(s.ownerUserId),duration:integer(s.durationDays),costCents:cents(s.costCents),requiredDocuments:list(s.requiredDocuments).map(text)};});
 const deadlines=list(o.stepSchedule).map(x=>{const s=obj(x);return {stepId:id(s.stepId),plannedEndAt:date(s.plannedEndAt),startedAt:date(s.startedAt),expectedEndAt:date(s.expectedEndAt),late:bool(s.late)};});
 if(new Set(plan.map(x=>x.id)).size!==plan.length||new Set(deadlines.map(x=>x.stepId)).size!==deadlines.length||deadlines.some(x=>!plan.some(s=>s.id===x.stepId)))return invalid();
 return {planRevision:integer(o.planRevision),effectiveCycleDays:integer(o.effectiveCycleDays),operationsTakeover:bool(o.operationsTakeover),executionEnabled:bool(o.executionEnabled),schedule:schedule?{fundedAt:date(schedule.fundedAt),expectedAt:date(schedule.revisedExpectedAt),late:bool(schedule.late)}:null,plan,deadlines,
 items:list(o.items,100).map(decodeAmendmentItem),
 incidents:list(o.incidents,100).map(x=>{const a=obj(x);return {id:id(a.id),kind:text(a.incident_kind),outcome:optionalText(a.proposed_outcome),status:text(a.status),version:integer(a.version),reason:text(a.reason),decisionReason:optionalText(a.decision_reason),createdAt:date(a.created_at)};}),
 hasMore:bool(o.hasMore),incidentsHasMore:bool(o.incidentsHasMore)};
}
export async function readShipmentAmendments(shipmentId:string,offset:number){
 if(!uuid.test(shipmentId)||!Number.isSafeInteger(offset)||offset<0||offset>100000)return invalid();
 return decodeAmendmentRead(await request<unknown>('GET',`/api/v1/shipments/${shipmentId}/amendments?offset=${offset}`),shipmentId);
}
