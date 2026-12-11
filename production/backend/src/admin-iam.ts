import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
import {apiErrorResponse} from './admin-read-contracts.js';
const string={type:'string'},nullableString={type:'string',nullable:true};
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const roles={type:'array',items:string};
const object=(properties:Record<string,unknown>,required=Object.keys(properties))=>({type:'object',properties,required,additionalProperties:false});
const errors=Object.fromEntries([400,401,403,409,429,500,503].map(status=>[status,apiErrorResponse]));
const identity={200:object({id:uuid,email:string,displayName:nullableString,roles}),...errors};
const directory={200:object({items:{type:'array',items:object({id:uuid,email:string,display_name:nullableString,status:string,version:{type:'integer'},roles})},hasMore:{type:'boolean'},nextCursor:{...uuid,nullable:true}}),...errors};
const security=[{bearerAuth:[]}];
function mapError(e:unknown):never{const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023')throw new ApiError(400,'invalid_request');throw e;}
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
 // Migration 047/074 management writes remain operator-only.
}
