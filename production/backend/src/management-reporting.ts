import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
const counts={type:'object',additionalProperties:{type:'string',pattern:'^[0-9]+$'}};
export function registerManagementReporting(app:FastifyInstance,pool:Pool,verify:Verify){
 app.get('/api/v1/staff/reports/management-overview',{schema:{security:[{bearerAuth:[]}],response:{200:{type:'object',additionalProperties:false,required:['listingStatuses','applicationStatuses','liveShipmentSteps','asOf'],properties:{listingStatuses:counts,applicationStatuses:counts,liveShipmentSteps:counts,asOf:{type:'string',format:'date-time'}}}}}},async(req,reply)=>{
  reply.header('Cache-Control','no-store');
  const a=await actor(req,pool,verify);
  if(a.account_type!=='staff')throw new ApiError(403,'forbidden');
  try{const r=await pool.query('SELECT public.management_overview($1) result',[a.id]);return r.rows[0].result}catch(e){if((e as {code?:string}).code==='42501')throw new ApiError(403,'forbidden');throw e}
 });
}
