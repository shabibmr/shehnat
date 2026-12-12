import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {apiErrorResponse} from './admin-read-contracts.js';
const string={type:'string'},nullableString={type:'string',nullable:true};
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const version={type:'integer',minimum:1,maximum:2147483647};
const cents={type:'string',pattern:'^[0-9]{1,18}$'},nullableCents={...cents,nullable:true};
const object=(properties:Record<string,unknown>,required=Object.keys(properties))=>({type:'object',properties,required,additionalProperties:false});
const response=(properties:Record<string,unknown>)=>({200:object(properties),...Object.fromEntries([400,401,403,404,409,422,429,500,503].map(s=>[s,apiErrorResponse]))});
const page=(item:Record<string,unknown>)=>response({items:{type:'array',items:object(item)},hasMore:{type:'boolean'},nextCursor:{...uuid,nullable:true}});
const directory=page({party_id:uuid,trading_name:nullableString,exposure_limit_cents:nullableCents,profile_version:version,role_status:string,role_version:version});
const history=page({id:uuid,actor_id:uuid,created_at:string,kind:{type:'string',enum:['initial_approval','amendment']},previous_cents:nullableCents,new_cents:cents,profile_version:{...version,nullable:true},reason:nullableString,exposure_source:nullableString});
const changed=response({partyId:uuid,exposureLimitCents:cents,profileVersion:version,roleVersion:version});
const security=[{bearerAuth:[]}];
const querystring=object({cursor:uuid,limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'}},[]);
const params=object({id:uuid});
interface PageQuery{cursor?:string;limit?:string}
interface Exposure{profileVersion:number;roleVersion:number;exposureLimitCents:string;reason:string}
function mapError(e:unknown):never{
 const code=(e as {code?:string}).code;
 if(code==='42501')throw new ApiError(403,'forbidden');if(code==='P0002')throw new ApiError(404,'not_found');
 if(code==='40001'||code==='40P01'||code==='55P03')throw new ApiError(409,'stale_version');if(code==='22023')throw new ApiError(400,'invalid_request');if(code==='23514')throw new ApiError(422,'broker_lifecycle_blocked');throw e;
}
export function registerAdminDealBrokers(app:FastifyInstance,pool:Pool,verify:Verify){
 app.get<{Querystring:PageQuery}>('/api/v1/staff/deal-brokers',{schema:{security,response:directory,querystring}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');reply.header('Cache-Control','no-store');
  try{return (await pool.query('SELECT public.owner_deal_broker_directory($1,$2,$3) result',[a.id,req.query.cursor??null,Number(req.query.limit??100)])).rows[0].result;}catch(e){return mapError(e);}
 });
 app.get<{Params:{id:string};Querystring:PageQuery}>('/api/v1/staff/deal-brokers/:id/exposure-history',{schema:{security,response:history,params,querystring}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');reply.header('Cache-Control','no-store');
  try{return (await pool.query('SELECT public.owner_deal_broker_exposure_history($1,$2,$3,$4) result',[a.id,req.params.id,req.query.cursor??null,Number(req.query.limit??100)])).rows[0].result;}catch(e){return mapError(e);}
 });
 app.patch<{Params:{id:string};Body:Exposure}>('/api/v1/staff/deal-brokers/:id/exposure',{schema:{security,response:changed,params,body:object({profileVersion:version,roleVersion:version,exposureLimitCents:cents,reason:{type:'string',minLength:1,maxLength:1000}})}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');reply.header('Cache-Control','no-store');const b=req.body;
  if(!b.reason.trim()||!/[1-9]/.test(b.exposureLimitCents))throw new ApiError(400,'invalid_request');
  try{return await tx(pool,async c=>(await c.query('SELECT public.owner_deal_broker_exposure_change($1,$2,$3,$4,$5,$6) result',[a.id,req.params.id,b.profileVersion,b.roleVersion,b.exposureLimitCents,b.reason])).rows[0].result);}catch(e){return mapError(e);}
 });
 app.patch<{Params:{id:string};Body:{profileVersion:number;roleVersion:number;status:string;reason:string}}>('/api/v1/staff/deal-brokers/:id/status',{schema:{security,params,body:object({profileVersion:version,roleVersion:version,status:{type:'string',enum:['active','suspended']},reason:{type:'string',minLength:1,maxLength:1000}}),response:response({partyId:uuid,status:{type:'string',enum:['active','suspended']},profileVersion:version,roleVersion:version})}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');reply.header('Cache-Control','no-store');const b=req.body;
  if(!b.reason.trim())throw new ApiError(400,'invalid_request');
  try{return await tx(pool,async c=>(await c.query('SELECT public.owner_deal_broker_status($1,$2,$3,$4,$5,$6) result',[a.id,req.params.id,b.profileVersion,b.roleVersion,b.status,b.reason])).rows[0].result);}catch(e){return mapError(e);}
 });
}
