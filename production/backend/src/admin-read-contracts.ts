// These contracts describe the existing read payloads, not new permissions or
// DB commands. Preserve additional fields until each producer is fully audited.
const string = {type:'string'};
const integer = {type:'integer'};
const boolean = {type:'boolean'};
const nullableString = {type:'string',nullable:true};
const array = (items:Record<string,unknown>) => ({type:'array',items});
const object = (properties:Record<string,unknown>, required=Object.keys(properties)) =>
  ({type:'object',properties,required,additionalProperties:true});
const items = (row:Record<string,unknown>) => object({items:array(row)});

// The existing global error handler returns exactly these two fields.
// Only explicit status codes are declared, not a guessed success payload.
export const apiErrorResponse = {
  type:'object',required:['code','requestId'],
  properties:{code:string,requestId:string},additionalProperties:false,
};
const errors = Object.fromEntries([400,401,403,404,409,422,429,500,503]
  .map(status=>[status,apiErrorResponse]));
const read = (success:Record<string,unknown>) => ({200:success,...errors});

export const adminReadResponses = {
  countries:read(items(object({id:string,iso2:string,iso3:string,name:string,phone_code:nullableString}))),
  categories:read(items(object({id:string,code:string,name:string,parent_id:nullableString}))),
  me:read(object({id:string,accountType:string,partyId:nullableString,
    permissions:array(string),canReopenRegistrations:boolean})),
  // Migration 037 staff_approval_queue; app.ts removes requested_at.
  approvals:read(items(object({id:string,subject_type:string,status:string,
    current_step_id:nullableString,assigned_to:nullableString,version:integer}))),
  // Migration 043 staff_rejected_registrations.
  rejectedRegistrations:read(items(object({id:string,application_type:string,
    status:{type:'string',enum:['rejected']},version:integer,current_revision:integer,
    display_name:nullableString,decision_reason:nullableString}))),
  reviewers:read({type:'object',required:['items','hasMore'],properties:{items:array({
    type:'object',required:['id','email'],properties:{id:{type:'string',
      pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'},email:string}
  }),hasMore:boolean}}),
};
