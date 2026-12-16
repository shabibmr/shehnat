import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
const count={type:'string',pattern:'^[0-9]+$'},money={type:'string',pattern:'^-?[0-9]+$'},counts={type:'object',additionalProperties:count},asOf={type:'string',format:'date-time'};
const schema=(properties:Record<string,unknown>)=>({security:[{bearerAuth:[]}],response:{200:{type:'object',additionalProperties:false,required:Object.keys(properties),properties}}});
export function registerFinancialReporting(app:FastifyInstance,pool:Pool,verify:Verify){
 const routes=[
 {path:'/api/v1/staff/reports/treasury-overview',account:'staff',query:'SELECT public.staff_treasury_overview($1) result',schema:schema({treasuryBalanceCents:money,fundingStatuses:counts,proposedRequestCents:count,approvedRequestCents:count,grossExecutedContributionCents:count,asOf})},
 {path:'/api/v1/staff/reports/financial-overview',account:'staff',query:'SELECT public.staff_financial_overview($1) result',schema:schema({accountBalancesCents:{type:'object',additionalProperties:money},withdrawalStatuses:counts,reconciliationStatus:{type:'string',enum:['not_certified']},asOf})},
 {path:'/api/v1/me/reports/broker-overview',account:'customer',query:'SELECT public.own_broker_overview($1) result',schema:schema({listingStatuses:counts,liveShipmentStages:counts,amendmentAware:{type:'boolean'},asOf})}];
 for(const d of routes)app.get(d.path,{schema:d.schema},async(req,reply)=>{
  reply.header('Cache-Control','no-store');const a=await actor(req,pool,verify);
  if(a.account_type!==d.account)throw new ApiError(403,'forbidden');
  try{const r=await pool.query(d.query,[a.id]);return r.rows[0].result}catch(e){if((e as {code?:string}).code==='42501')throw new ApiError(403,'forbidden');throw e}
 });
}
