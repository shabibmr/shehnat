import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {apiErrorResponse} from './admin-read-contracts.js';
import {decodeTemplateSnapshot,prepareTemplateDraft,decodeTemplateOptions,bindTemplateReceipt} from './configuration-template-draft.js';
import {decodeCommandOutcome} from './configuration-command-outcome.js';
const security=[{bearerAuth:[]}];
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const ver={type:'integer',minimum:1,maximum:2147483647};
const str=(max:number)=>({type:'string',minLength:1,maxLength:max});
const object=(properties:Record<string,unknown>)=>({type:'object',additionalProperties:false,properties,required:Object.keys(properties)});
const nullable=(schema:Record<string,unknown>)=>({...schema,nullable:true});
const kind={type:'string',enum:['workflow','step']};
const code={type:'string',pattern:'^[a-z][a-z0-9_-]{0,79}$'};
const bool={type:'boolean'};
const workflowItem=object({sequence:ver,name:str(150),roleId:uuid,permissionId:uuid,requiredApprovals:{type:'integer',minimum:1,maximum:20},makerChecker:bool,allowOwnerOverride:bool});
const stepItem=object({sequence:ver,name:str(150),plannedDurationDays:{type:'integer',minimum:0,maximum:2147483647},stageId:nullable(uuid),verificationRequired:bool});
const itemSchema={oneOf:[workflowItem,stepItem]};
const snapshot=object({kind,id:uuid,code,revision:ver,name:str(150),status:{type:'string',enum:['draft','published','retired']},subjectType:nullable(str(80)),items:{type:'array',maxItems:100,items:itemSchema},publicationAuthority:{type:'boolean',enum:[false]}});
const optionResponse=object({rolePermissions:{type:'array',maxItems:5000,items:object({roleId:uuid,roleName:str(100),permissionId:uuid,permissionName:str(150)})},stages:{type:'array',maxItems:5,items:object({id:uuid,number:{type:'integer',minimum:1,maximum:5},name:str(150)})},subjects:{type:'array',maxItems:100,items:str(80)},publicationAuthority:{type:'boolean',enum:[false]}});
const command=object({requestId:uuid,kind,code,name:str(150),subjectType:nullable(str(80)),expected:nullable(snapshot),items:{type:'array',minItems:1,maxItems:100,items:itemSchema},reason:str(1000)});
const responses={200:snapshot,...Object.fromEntries([400,401,403,404,409,429,500,503].map(status=>[status,apiErrorResponse]))};
function fail(e:unknown):never{switch((e as {code?:string})?.code){case '42501':throw new ApiError(403,'forbidden');case 'P0002':throw new ApiError(404,'not_found');case '40001':throw new ApiError(409,'stale_version');case '23505':throw new ApiError(409,'configuration_request_conflict');case '22023':case '22P02':case '23514':case '23503':throw new ApiError(400,'invalid_request');default:throw e}}
export function registerConfigurationTemplates(app:FastifyInstance,pool:Pool,verify:Verify){
 const root='/api/v1/staff/configuration/templates';
 app.get(root+'/options',{schema:{security,response:{...responses,200:optionResponse}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);staff(a,'settings.manage');
  try{return decodeTemplateOptions((await pool.query('SELECT public.configuration_candidate_template_options($1) result',[a.id])).rows[0].result);}catch(e){fail(e)}
 });
 app.get<{Params:{kind:'workflow'|'step';id:string}}>(root+'/:kind/:id',{schema:{security,params:object({kind,id:uuid}),response:responses}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);staff(a,'settings.manage');
  try{const v=decodeTemplateSnapshot((await pool.query('SELECT public.configuration_candidate_template_read($1,$2,$3) result',[a.id,req.params.kind,req.params.id])).rows[0].result);
   if(v.kind!==req.params.kind||v.id!==req.params.id.toLowerCase())throw Error('unbound configuration template snapshot');return v;}catch(e){fail(e)}
 });
 app.post<{Body:unknown}>(root+'/drafts',{schema:{security,body:command,response:responses}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);staff(a,'settings.manage');
  let c:ReturnType<typeof prepareTemplateDraft>;
  try{c=prepareTemplateDraft(req.body);}catch{throw new ApiError(400,'invalid_request')}
  return tx(pool,async db=>{try{
   // pg treats JS arrays as SQL arrays; serialize explicitly for jsonb.
   const r=(await db.query('SELECT public.configuration_candidate_template_save($1,$2,$3,$4,$5,$6,$7::jsonb,$8::jsonb,$9) result',[a.id,c.requestId,c.kind,c.code,c.name,c.subjectType,c.expected===null?null:JSON.stringify(c.expected),JSON.stringify(c.items),c.reason])).rows[0].result;
   return bindTemplateReceipt(c,r);
  }catch(e){fail(e)}});
 });
 // Read-only exact-command outcome lookup; never creates a draft.
 app.post<{Body:unknown}>(root+'/reconcile',{schema:{security,body:command,response:{...responses,200:object({state:{type:'string',enum:['recorded','not_observed']},receipt:nullable(snapshot),publicationAuthority:{type:'boolean',enum:[false]}})}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);staff(a,'settings.manage');
  let c:ReturnType<typeof prepareTemplateDraft>;
  try{c=prepareTemplateDraft(req.body);}catch{throw new ApiError(400,'invalid_request')}
  try{const raw=(await pool.query('SELECT public.configuration_candidate_template_outcome($1,$2,$3,$4,$5,$6,$7::jsonb,$8::jsonb,$9) result',[a.id,c.requestId,c.kind,c.code,c.name,c.subjectType,c.expected===null?null:JSON.stringify(c.expected),JSON.stringify(c.items),c.reason])).rows[0].result;
   return {...decodeCommandOutcome(raw,r=>bindTemplateReceipt(c,r)),publicationAuthority:false};
  }catch(e){fail(e)}
 });
 // No publication, retirement or change of existing execution records.
}
