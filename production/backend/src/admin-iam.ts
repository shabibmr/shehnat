import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {apiErrorResponse} from './admin-read-contracts.js';
const string={type:'string'},nullableString={type:'string',nullable:true};
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const roles={type:'array',items:string};
const object=(properties:Record<string,unknown>,required=Object.keys(properties))=>({type:'object',properties,required,additionalProperties:false});
const errors=Object.fromEntries([400,401,403,409,422,429,500,503].map(status=>[status,apiErrorResponse]));
const identity={200:object({id:uuid,email:string,displayName:nullableString,roles}),...errors};
const directory={200:object({items:{type:'array',items:object({id:uuid,email:string,display_name:nullableString,status:string,version:{type:'integer'},roles})},hasMore:{type:'boolean'},nextCursor:{...uuid,nullable:true}}),...errors};
const security=[{bearerAuth:[]}];
function mapError(e:unknown):never{const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023')throw new ApiError(400,'invalid_request');if(code==='40001'||code==='40P01')throw new ApiError(409,'stale_version');if(code==='23514')throw new ApiError(422,'staff_management_blocked');throw e;}
export function registerAdminIam(app:FastifyInstance,pool:Pool,verify:Verify){
 app.get('/api/v1/staff/identity',{schema:{security,response:identity}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');
  reply.header('Cache-Control','no-store');
  try{return (await pool.query('SELECT public.staff_self_identity($1) result',[a.id])).rows[0].result;}catch(e){return mapError(e);}
 });
 app.get<{Querystring:{after?:string;limit?:string}}>('/api/v1/staff/directory',{schema:{security,response:directory,querystring:object({after:uuid,limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'}},[])}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');
  reply.header('Cache-Control','no-store');
  // The SQL function verifies current owner membership; the browser cannot grant it.
  try{return (await pool.query('SELECT public.owner_staff_directory($1,$2,$3) result',[a.id,req.query.after??null,Number(req.query.limit??100)])).rows[0].result;}catch(e){return mapError(e);}
 });
 app.patch<{Params:{id:string};Body:{version:number;action:string;value:string;reason:string}}>('/api/v1/staff/directory/:id',{schema:{security,params:object({id:uuid}),body:object({version:{type:'integer',minimum:1,maximum:2147483647},action:{type:'string',enum:['display_name','status','grant_role','revoke_role']},value:{type:'string',minLength:1,maxLength:200},reason:{type:'string',minLength:1,maxLength:1000}}),response:{200:object({id:uuid,version:{type:'integer'}}),...errors}}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');
  reply.header('Cache-Control','no-store');const b=req.body;
  try{return await tx(pool,async c=>(await c.query('SELECT public.owner_staff_manage($1,$2,$3,$4,$5,$6) result',[a.id,req.params.id,b.version,b.action,b.value,b.reason])).rows[0].result);}catch(e){return mapError(e);}
 });
 // Provisioning and arbitrary identity binding remain operator-only.
}
