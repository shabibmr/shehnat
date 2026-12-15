import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,staff,ApiError,type Verify} from './auth.js';
import {apiErrorResponse} from './admin-read-contracts.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const string={type:'string'},bool={type:'boolean'},count={type:'string',pattern:'^[0-9]+$'},signed={type:'string',pattern:'^-?[0-9]+$'},version={type:'integer',minimum:1},date={type:'string',format:'date-time'};
const nullable=(x:Record<string,unknown>)=>({anyOf:[x,{type:'null'}]});
const obj=(properties:Record<string,unknown>)=>({type:'object',required:Object.keys(properties),additionalProperties:false,properties});
const arr=(items:Record<string,unknown>)=>({type:'array',items});
const response=(success:Record<string,unknown>)=>({200:success,...Object.fromEntries([400,401,403,404,409,422,429,500,503].map(n=>[n,apiErrorResponse]))});
const security=[{bearerAuth:[]}],params=obj({id:uuid}),querystring={type:'object',additionalProperties:false,properties:{offset:{type:'string',pattern:'^(?:0|[1-9][0-9]{0,4}|100000)$'}}};
const request=obj({id:uuid,version,listingVersion:version,status:{type:'string',enum:['proposed','approved','rejected','executed']},requestedBy:uuid,decidedBy:nullable(uuid),reason:string,decisionReason:nullable(string),createdAt:date,executedAt:nullable(date)});
const contribution=obj({contributionId:uuid,source:{type:'string',enum:['investor','manager','treasury']},sourceAccountId:uuid,amountCents:count,originalJournalId:uuid,originalMatched:bool,refundId:nullable(uuid),refundCents:nullable(count),refundJournalId:nullable(uuid),refundMatched:nullable(bool)});
export const adminBatch2ReadResponses={
 discovery:response(obj({items:arr(obj({listingId:uuid,listingNumber:string,listingName:string,listingStatus:string,requestStatus:nullable(string)})),hasMore:bool})),
 cancellation:response(obj({listingId:uuid,listingVersion:version,listingStatus:string,executionEnabled:bool,request:nullable(request),grossCents:count,refundedCents:count,escrowCents:nullable(signed),contributionCount:count,unmatchedCount:count,refundCount:count,actions:obj({propose:bool,approve:bool,reject:bool,execute:bool}),items:arr(contribution),hasMore:bool,asOf:date})),
 exposure:response(obj({grossContributionCents:count,refundCents:count,postedSettlementPrincipalCents:count,outstandingPrincipalCents:nullable(count),unmatchedCount:count,treasuryBalanceCents:nullable(signed),reserveBalanceCents:nullable(signed),coverage:{type:'string',enum:['recorded_principal_only_not_certified']},asOf:date})),
 overdue:response(obj({items:arr(obj({listingId:uuid,listingName:string,shipmentId:uuid,shipmentName:string,listingLate:bool,listingExpectedAt:nullable(date),lateStepCount:count,earliestLateStepAt:nullable(date)})),hasMore:bool,asOf:date,basis:{type:'string',enum:['server_effective_schedule']}})),
};
// Validate the existing migration 145 projection before serialization can coerce values.
export function validateTreasuryExposure(value:unknown){
 if(!value||typeof value!=='object'||Array.isArray(value))throw Error('invalid treasury exposure projection');
 const x=value as Record<string,unknown>;
 const cents=(v:unknown,allowSigned=false):bigint=>{
  if(typeof v!=='string'||!(allowSigned?/^(?:0|-?[1-9][0-9]*)$/:/^(?:0|[1-9][0-9]*)$/).test(v))throw Error('invalid treasury exposure projection');
  return BigInt(v);
 };
 const gross=cents(x.grossContributionCents),refund=cents(x.refundCents),settled=cents(x.postedSettlementPrincipalCents),bad=cents(x.unmatchedCount);
 const available=bad===0n&&gross>=refund+settled;
 if(available?(x.outstandingPrincipalCents===null||cents(x.outstandingPrincipalCents)!==gross-refund-settled):x.outstandingPrincipalCents!==null)
  throw Error('invalid treasury exposure projection');
 for(const balance of [x.treasuryBalanceCents,x.reserveBalanceCents])if(balance!==null)cents(balance,true);
 if(x.coverage!=='recorded_principal_only_not_certified'||typeof x.asOf!=='string'||!Number.isFinite(Date.parse(x.asOf)))throw Error('invalid treasury exposure projection');
 return x;
}
// Migration 145 emits a bounded, ordered server-effective schedule projection.
export function validateOperationsOverdue(value:unknown){
 const invalid=()=>{throw Error('invalid operations overdue projection')};
 const record=(v:unknown):Record<string,unknown>=>{
  if(!v||typeof v!=='object'||Array.isArray(v))return invalid();
  return v as Record<string,unknown>;
 };
 const timestamp=(v:unknown):number=>{
  if(typeof v!=='string'||!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?(?:Z|[+-]\d{2}:\d{2})$/.test(v)||!Number.isFinite(Date.parse(v)))return invalid();
  const y=Number(v.slice(0,4)),m=Number(v.slice(5,7)),d=Number(v.slice(8,10));
  const days=[31,y%4===0&&(y%100!==0||y%400===0)?29:28,31,30,31,30,31,31,30,31,30,31];
  if(y===0||m<1||m>12||d<1||d>days[m-1]||Number(v.slice(11,13))>23)return invalid();
  return Date.parse(v);
 };
 const page=record(value);
 const asOf=timestamp(page.asOf);
 if(page.basis!=='server_effective_schedule'||!Array.isArray(page.items)||page.items.length>100||
  typeof page.hasMore!=='boolean'||(page.hasMore&&page.items.length!==100))return invalid();
 let previous='';
 for(const item of page.items){
  const row=record(item);
  if(typeof row.listingId!=='string'||!new RegExp(uuid.pattern).test(row.listingId)||
   typeof row.shipmentId!=='string'||!new RegExp(uuid.pattern).test(row.shipmentId)||
   typeof row.listingName!=='string'||typeof row.shipmentName!=='string'||
   typeof row.listingLate!=='boolean'||typeof row.lateStepCount!=='string'||!/^(?:0|[1-9][0-9]*)$/.test(row.lateStepCount))return invalid();
  const key=row.listingId.toLowerCase()+':'+row.shipmentId.toLowerCase();
  const late=BigInt(row.lateStepCount);
  if(key<=previous||(!row.listingLate&&late===0n))return invalid();
  if(row.listingExpectedAt!==null)timestamp(row.listingExpectedAt);
  // Preserve server-defined late flags; do not infer lateness from client clocks.
  if(late===0n&&row.earliestLateStepAt!==null)return invalid();
  if(row.earliestLateStepAt!==null&&timestamp(row.earliestLateStepAt)>asOf)return invalid();
  previous=key;
 }
 return page;
}
export function registerAdminBatch2ReadModels(app:FastifyInstance,pool:Pool,verify:Verify){
 const routes=[
 {path:'/api/v1/staff/cancellations',schema:{security,querystring,response:adminBatch2ReadResponses.discovery},query:'SELECT public.staff_cancellation_discovery($1,$2) result',treasury:true,listing:false,offset:true},
 {path:'/api/v1/staff/listings/:id/cancellation',schema:{security,params,querystring,response:adminBatch2ReadResponses.cancellation},query:'SELECT public.staff_cancellation_review($1,$2,$3) result',treasury:true,listing:true,offset:true},
 {path:'/api/v1/staff/reports/treasury-exposure',schema:{security,response:adminBatch2ReadResponses.exposure},query:'SELECT public.staff_treasury_exposure($1) result',treasury:true,listing:false,offset:false},
 {path:'/api/v1/staff/reports/operations-overdue',schema:{security,querystring,response:adminBatch2ReadResponses.overdue},query:'SELECT public.staff_operations_overdue($1,$2) result',treasury:false,listing:false,offset:true}];
 for(const d of routes)app.get<{Params:{id?:string};Querystring:{offset?:string}}>(d.path,{schema:d.schema},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(d.treasury)staff(a,'treasury.manage');else if(a.account_type!=='staff')throw new ApiError(403,'staff_required');
  reply.header('Cache-Control','no-store');
  const args=[a.id,...(d.listing?[req.params.id]:[]),...(d.offset?[Number(req.query.offset??0)]:[])];
  try{const result=(await pool.query(d.query,args)).rows[0]?.result;return d.path==='/api/v1/staff/reports/treasury-exposure'?validateTreasuryExposure(result):d.path==='/api/v1/staff/reports/operations-overdue'?validateOperationsOverdue(result):result}catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='P0002')throw new ApiError(404,'not_found');if(code==='22023')throw new ApiError(400,'invalid_request');throw e}
 });
}
