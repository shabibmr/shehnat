import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,staff,ApiError,type Verify} from './auth.js';
import {apiErrorResponse} from './admin-read-contracts.js';
const string={type:'string'},nullableString={type:'string',nullable:true};
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const object=(properties:Record<string,unknown>,required=Object.keys(properties))=>({type:'object',properties,required,additionalProperties:false});
const errors=Object.fromEntries([400,401,403,409,429,500,503].map(status=>[status,apiErrorResponse]));
const response={200:object({items:{type:'array',items:object({id:uuid,subject_type:string,status:string,current_step_id:uuid,assigned_to:nullableString,version:{type:'integer'},requested_at:string,step_name:string,applicant_name:nullableString})},hasMore:{type:'boolean'},nextCursor:{...object({requestedAt:string,id:uuid}),nullable:true}}),...errors};
const types=['identity_kyc','investor_registration','manager_registration','kyc_renewal','listing_review','treasury_funding'];
const assignments=['all','mine','unassigned','other'];
const querystring=object({type:{type:'string',enum:types},assignment:{type:'string',enum:assignments},afterAt:{type:'string',format:'date-time',maxLength:40},afterId:uuid,limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'}},[]);
interface Query{type?:string;assignment?:string;afterAt?:string;afterId?:string;limit?:string}
export function registerAdminQueue(app:FastifyInstance,pool:Pool,verify:Verify){
 app.get<{Querystring:Query}>('/api/v1/staff/approval-queue',{schema:{security:[{bearerAuth:[]}],querystring,response}},async(req,reply)=>{
  const a=await actor(req,pool,verify);staff(a,'application.review');reply.header('Cache-Control','no-store');
  const q=req.query;
  if(Boolean(q.afterAt)!==Boolean(q.afterId))throw new ApiError(400,'invalid_request');
  try{return (await pool.query('SELECT public.staff_approval_queue_page($1,$2,$3,$4,$5,$6) result',[a.id,q.type??null,q.assignment??'all',q.afterAt??null,q.afterId??null,Number(q.limit??100)])).rows[0].result;}
  catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023'||code==='22007'||code==='22008')throw new ApiError(400,'invalid_request');throw e;}
 });
}
