import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
const count={type:'string',pattern:'^[0-9]+$'};
const counts={type:'object',additionalProperties:count};
const asOf={type:'string',format:'date-time'};
const schema=(properties:Record<string,unknown>)=>({security:[{bearerAuth:[]}],response:{200:{type:'object',additionalProperties:false,required:Object.keys(properties),properties}}});
export function registerDomainReporting(app:FastifyInstance,pool:Pool,verify:Verify){
 const definitions=[
 {path:'/api/v1/staff/reports/operations-overview',query:'SELECT public.staff_operations_overview($1) result',schema:schema({liveListings:count,shipmentStages:counts,expenseStatuses:counts,amendmentAware:{type:'boolean'},asOf})},
 {path:'/api/v1/staff/reports/compliance-overview',query:'SELECT public.staff_compliance_overview($1) result',schema:schema({kycStatuses:counts,registrationStatuses:counts,activeRestrictions:count,asOf})}];
 for(const d of definitions)app.get(d.path,{schema:d.schema},async(req,reply)=>{
  reply.header('Cache-Control','no-store');
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'forbidden');
  try{const r=await pool.query(d.query,[a.id]);return r.rows[0].result}catch(e){if((e as {code?:string}).code==='42501')throw new ApiError(403,'forbidden');throw e}
 });
}
