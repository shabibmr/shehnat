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
// Validate authoritative SQL receipts before returning them or committing a write.
const corrupt=():never=>{throw new ApiError(503,'staff_projection_unavailable')};
function record(value:unknown):Record<string,unknown>{
 if(!value||typeof value!=='object'||Array.isArray(value))return corrupt();
 return value as Record<string,unknown>;
}
function resultRow(r:{rowCount:number|null;rows:{result:unknown}[]}){
 if(r.rowCount!==1||r.rows.length!==1)return corrupt();
 return record(r.rows[0].result);
}
function validId(value:unknown):value is string{return typeof value==='string'&&new RegExp(uuid.pattern).test(value)}
function sameId(value:unknown,expected:string){return validId(value)&&value.toLowerCase()===expected.toLowerCase()}
function name(value:unknown):value is string|null{return value===null||typeof value==='string'}
function roleList(value:unknown):value is string[]{return Array.isArray(value)&&value.every(x=>typeof x==='string'&&x.length>0)&&new Set(value).size===value.length}
function version(value:unknown):value is number{return typeof value==='number'&&Number.isInteger(value)&&value>=1&&value<=2147483647}
function identityProjection(value:Record<string,unknown>,actorId:string){
 if(!sameId(value.id,actorId)||typeof value.email!=='string'||!name(value.displayName)||!roleList(value.roles))return corrupt();
 return {id:value.id,email:value.email,displayName:value.displayName,roles:value.roles};
}
function directoryProjection(value:Record<string,unknown>,after:string|undefined,limit:number){
 if(!Array.isArray(value.items)||value.items.length>limit||typeof value.hasMore!=='boolean')return corrupt();
 let previous=after?.toLowerCase();
 const items=value.items.map(raw=>{
  const item=record(raw);
  if(!validId(item.id)||typeof item.email!=='string'||!name(item.display_name)||typeof item.status!=='string'||!version(item.version)||!roleList(item.roles))return corrupt();
  const id=item.id.toLowerCase();
  if(previous!==undefined&&id<=previous)return corrupt();
  previous=id;
  return {id:item.id,email:item.email,display_name:item.display_name,status:item.status,version:item.version,roles:item.roles};
 });
 if(value.hasMore?(items.length!==limit||!sameId(value.nextCursor,items[items.length-1].id)):value.nextCursor!==null)return corrupt();
 return {items,hasMore:value.hasMore,nextCursor:value.nextCursor};
}
function manageProjection(value:Record<string,unknown>,target:string,prior:number){
 if(!sameId(value.id,target)||!version(value.version)||value.version!==prior+1)return corrupt();
 return {id:value.id,version:value.version};
}
export function registerAdminIam(app:FastifyInstance,pool:Pool,verify:Verify){
 app.get('/api/v1/staff/identity',{schema:{security,response:identity}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');
  reply.header('Cache-Control','no-store');
  try{return identityProjection(resultRow(await pool.query('SELECT public.staff_self_identity($1) result',[a.id])),a.id);}catch(e){return mapError(e);}
 });
 app.get<{Querystring:{after?:string;limit?:string}}>('/api/v1/staff/directory',{schema:{security,response:directory,querystring:object({after:uuid,limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'}},[])}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');
  reply.header('Cache-Control','no-store');
  // The SQL function verifies current owner membership; the browser cannot grant it.
  try{const limit=Number(req.query.limit??100);return directoryProjection(resultRow(await pool.query('SELECT public.owner_staff_directory($1,$2,$3) result',[a.id,req.query.after??null,limit])),req.query.after,limit);}catch(e){return mapError(e);}
 });
 app.patch<{Params:{id:string};Body:{version:number;action:string;value:string;reason:string}}>('/api/v1/staff/directory/:id',{schema:{security,params:object({id:uuid}),body:object({version:{type:'integer',minimum:1,maximum:2147483647},action:{type:'string',enum:['display_name','status','grant_role','revoke_role']},value:{type:'string',minLength:1,maxLength:200},reason:{type:'string',minLength:1,maxLength:1000}}),response:{200:object({id:uuid,version:{type:'integer'}}),...errors}}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');
  reply.header('Cache-Control','no-store');const b=req.body;
  try{return await tx(pool,async c=>manageProjection(resultRow(await c.query('SELECT public.owner_staff_manage($1,$2,$3,$4,$5,$6) result',[a.id,req.params.id,b.version,b.action,b.value,b.reason])),req.params.id,b.version));}catch(e){return mapError(e);}
 });
 // Provisioning and arbitrary identity binding remain operator-only.
}
