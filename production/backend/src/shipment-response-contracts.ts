// Shared Admin/Broker shipment responses. Effective producers: SQL migrations
// 005, 056, 057 and 065. These schemas describe existing wire payloads; no
// authorization, execution gate, ledger command or SQL behavior changes.
import {apiErrorResponse} from './admin-read-contracts.js';

const text={type:'string'}, integer={type:'integer'}, flag={type:'boolean'};
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const nullableText={...text,nullable:true}, nullableId={...uuid,nullable:true}, nullableInt={...integer,nullable:true};
const cents={type:'string',pattern:'^[0-9]+$'};
const array=(items:Record<string,unknown>)=>({type:'array',items});
const object=(properties:Record<string,unknown>,required=Object.keys(properties))=>
 ({type:'object',properties,required,additionalProperties:true});
const errors=Object.fromEntries([400,401,403,404,409,422,429,500,503].map(status=>[status,apiErrorResponse]));
const read=(schema:Record<string,unknown>)=>({200:schema,...errors});
const owner={type:'string',enum:['manager','operations']};
const schedule={...object({originalCycleDays:integer,effectiveCycleDays:integer,fundedAt:nullableText,
 revisedExpectedAt:nullableText,late:flag}),nullable:true};
const stepSchedule=array(object({stepId:uuid,plannedEndAt:nullableText,startedAt:nullableText,
 expectedEndAt:nullableText,late:flag}));
const common={shipmentId:uuid,planRevision:integer,effectiveCycleDays:integer,operationsTakeover:flag,schedule,stepSchedule};
// shipment_execution_read returns to_jsonb(shipment_effective_steps), not
// merely the subset decoded by Admin. Keep both the original and effective
// fields, including nullable ownership and historical metadata. The legacy
// raw row's numeric bigint cost fields remain JSON numbers for compatibility;
// use amendment snapshots' exact string cents for financial calculations.
// Additional fields survive serialization; never truncate another consumer.
const stepRow=object({
 id:uuid,shipment_id:uuid,template_item_id:nullableId,sequence_no:integer,name:text,
 owner_kind:owner,owner_user_id:nullableId,planned_duration_days:integer,
 planned_cost_cents:integer,stage_id:nullableId,verification_required:flag,status:text,
 completed_by:nullableId,completed_at:nullableText,verified_by:nullableId,verified_at:nullableText,
 skip_reason:nullableText,created_at:text,amendment_origin_id:nullableId,
 effective_duration_days:integer,effective_owner_kind:owner,effective_sequence_no:integer,
 effective_stage_id:nullableId,effective_cost_cents:integer,effective_owner_user_id:nullableId
});
// The platform itself opens a fully funded shipment: that row has no actor.
const historyRow=object({id:uuid,shipment_id:uuid,step_id:nullableId,actor_id:nullableId,
 action:text,version:integer,created_at:text});
const snapshotStep=object({id:uuid,sequenceNo:integer,ownerKind:owner,ownerUserId:nullableId,
 name:text,verificationRequired:flag,requiredDocuments:array(text),durationDays:integer,
 stageId:nullableId,costCents:cents});
const snapshot=object({steps:array(snapshotStep)});
const changeRow=object({id:uuid,reason:text,before_snapshot:snapshot,after_snapshot:snapshot,
 changes_cost:flag,created_at:text,kind:text,status:text,version:integer,base_revision:integer,
 applied_revision:nullableInt,evidence_version_id:uuid,reviewer_id:nullableId,finance_id:nullableId,
 decision_reason:nullableText});
const incidentRow=object({id:uuid,incident_kind:text,proposed_outcome:nullableText,reason:text,
 evidence_version_id:uuid,status:text,version:integer,created_at:text,decision_reason:nullableText});
const receipt={id:uuid,status:text,version:integer,replayed:flag};
const replay=object({...receipt,replayed:{type:'boolean',enum:[true]}});
const proposed=(status:string,extra:Record<string,unknown>={})=>object({...receipt,
 status:{type:'string',enum:[status]},version:{type:'integer',enum:[1]},replayed:{type:'boolean',enum:[false]},...extra});
const proposal=(status:string,extra:Record<string,unknown>={})=>({200:replay,201:proposed(status,extra),...errors});

export const shipmentResponses={
 executionRead:read(object({...common,version:integer,derivedStage:nullableInt,steps:array(stepRow),history:array(historyRow)})),
 executionCommand:read(object({shipmentId:uuid,version:integer,derivedStage:nullableInt})),
 amendmentRead:read(object({...common,effectivePlan:snapshot,items:array(changeRow),hasMore:flag,
   incidents:array(incidentRow),incidentsHasMore:flag,executionEnabled:flag})),
 amendmentProposal:proposal('proposed',{financeRequired:flag}),
 incidentProposal:proposal('reported'),
 expenseProposal:proposal('proposed'),
};
