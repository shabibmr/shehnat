import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const money={type:'string',pattern:'^-?[0-9]+$'},nullableMoney={anyOf:[money,{type:'null'}]};
const no={type:'boolean',enum:[false]},date={type:'string',format:'date-time'};
const obj=(properties:Record<string,unknown>)=>({type:'object',additionalProperties:false,required:Object.keys(properties),properties});
const evidence=obj({listingId:uuid,listingVersionId:uuid,listingVersion:{type:'integer'},listingStatus:{type:'string'},capitalCents:money,refundCents:money,receiptCents:money,expenseCents:money,escrowCents:nullableMoney,financialRuleVersionId:uuid,ruleStatus:{type:'string'},executionEnabled:no,eligibleForApproval:no,coverage:{type:'string',enum:['aggregate_diagnostic_only']}});
const item=obj({id:uuid,listingVersionId:uuid,revision:{type:'integer',minimum:1},capturedAt:date,evidenceHash:{type:'string',pattern:'^[0-9a-f]{64}$'},evidence,reviewDisposition:{anyOf:[{type:'string',enum:['examined','needs_correction']},{type:'null'}]}});
export function registerSettlementDiagnostics(app:FastifyInstance,pool:Pool,verify:Verify){
 app.get<{Params:{id:string};Querystring:{before?:string;limit?:string}}>('/api/v1/staff/listings/:id/settlement-diagnostics',{schema:{security:[{bearerAuth:[]}],params:obj({id:uuid}),querystring:{type:'object',additionalProperties:false,properties:{before:{type:'string',pattern:'^[1-9][0-9]{0,9}$'},limit:{type:'string',pattern:'^([1-9]|[1-4][0-9]|50)$'}}},response:{200:obj({items:{type:'array',items:item},nextBefore:{anyOf:[{type:'integer'},{type:'null'}]},executionEnabled:no,eligibleForApproval:no})}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'forbidden');
  const before=req.query.before===undefined?null:Number(req.query.before);if(before!==null&&before>2147483647)throw new ApiError(400,'invalid_request');
  try{const r=await pool.query('SELECT public.staff_settlement_diagnostics($1,$2,$3,$4) result',[a.id,req.params.id,before,Number(req.query.limit??50)]);return r.rows[0].result}catch(e){if((e as {code?:string}).code==='42501')throw new ApiError(403,'forbidden');throw e}
 });
}
