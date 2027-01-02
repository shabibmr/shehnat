import {randomUUID} from 'node:crypto';
import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {apiErrorResponse} from './admin-read-contracts.js';
import type {StaffLogins} from './firebase-accounts.js';
const string={type:'string'},nullableString={type:'string',nullable:true};
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const roles={type:'array',items:string};
const object=(properties:Record<string,unknown>,required=Object.keys(properties))=>({type:'object',properties,required,additionalProperties:false});
const errors=Object.fromEntries([400,401,403,409,422,429,500,503].map(status=>[status,apiErrorResponse]));
const identity={200:object({id:uuid,email:string,username:nullableString,displayName:nullableString,roles,roleNames:roles}),...errors};
// Ticks a custom role may hold. The database enforces the same list and which ticks need another.
const grantable=['application.review','application.approve','listing.review','listing.approve','bank.verify','treasury.manage','shipment.operate','staff.manage'];
const roleItem=object({id:uuid,code:string,name:string,system:{type:'boolean'},active:{type:'boolean'},version:{type:'integer'},permissions:roles,holders:{type:'integer'},canEdit:{type:'boolean'},canAssign:{type:'boolean'}});
const roleName={type:'string',minLength:1,maxLength:100},ticks={type:'array',items:{type:'string',enum:grantable},minItems:1,maxItems:grantable.length,uniqueItems:true};
const directory={200:object({items:{type:'array',items:object({id:uuid,email:string,username:nullableString,display_name:nullableString,status:string,version:{type:'integer'},roles,can_manage:{type:'boolean'}})},hasMore:{type:'boolean'},nextCursor:{...uuid,nullable:true}}),...errors};
const security=[{bearerAuth:[]}];
function mapError(e:unknown):never{const {code,message}=e as {code?:string;message?:string};if(code==='42501')throw new ApiError(403,'forbidden');if(code==='22023')throw new ApiError(400,'invalid_request');if(code==='40001'||code==='40P01')throw new ApiError(409,'stale_version');if(code==='23514')throw new ApiError(422,message==='manage_staff_conflict'?'manage_staff_conflict':'staff_management_blocked');if(code==='23505')throw new ApiError(409,'username_taken');throw e;}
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
 if(!sameId(value.id,actorId)||typeof value.email!=='string'||!name(value.username)||!name(value.displayName)||!roleList(value.roles)||!roleList(value.roleNames)||value.roleNames.length!==value.roles.length)return corrupt();
 return {id:value.id,email:value.email,username:value.username,displayName:value.displayName,roles:value.roles,roleNames:value.roleNames};
}
function count(value:unknown):value is number{return typeof value==='number'&&Number.isSafeInteger(value)&&value>=0}
function roleListProjection(value:Record<string,unknown>){
 if(!Array.isArray(value.items))return corrupt();
 return {items:value.items.map(raw=>{
  const r=record(raw);
  if(!validId(r.id)||typeof r.code!=='string'||!r.code||typeof r.name!=='string'||!r.name||typeof r.system!=='boolean'||typeof r.active!=='boolean'||!version(r.version)||!roleList(r.permissions)||!count(r.holders)||typeof r.canEdit!=='boolean'||typeof r.canAssign!=='boolean')return corrupt();
  return {id:r.id,code:r.code,name:r.name,system:r.system,active:r.active,version:r.version,permissions:r.permissions,holders:r.holders,canEdit:r.canEdit,canAssign:r.canAssign};
 })};
}
function mapRoleError(e:unknown):never{
 const {code,message}=e as {code?:string;message?:string};
 if(code==='23505')throw new ApiError(409,'role_name_taken');
 if(code==='23514')throw new ApiError(422,message==='role_in_use'||message==='manage_staff_conflict'?message:'role_has_pending_reviews');
 return mapError(e);
}
function directoryProjection(value:Record<string,unknown>,after:string|undefined,limit:number){
 if(!Array.isArray(value.items)||value.items.length>limit||typeof value.hasMore!=='boolean')return corrupt();
 let previous=after?.toLowerCase();
 const items=value.items.map(raw=>{
  const item=record(raw);
  if(!validId(item.id)||typeof item.email!=='string'||!name(item.username)||!name(item.display_name)||typeof item.status!=='string'||!version(item.version)||!roleList(item.roles)||typeof item.can_manage!=='boolean')return corrupt();
  const id=item.id.toLowerCase();
  if(previous!==undefined&&id<=previous)return corrupt();
  previous=id;
  return {id:item.id,email:item.email,username:item.username,display_name:item.display_name,status:item.status,version:item.version,roles:item.roles,can_manage:item.can_manage};
 });
 if(value.hasMore?(items.length!==limit||!sameId(value.nextCursor,items[items.length-1].id)):value.nextCursor!==null)return corrupt();
 return {items,hasMore:value.hasMore,nextCursor:value.nextCursor};
}
function manageProjection(value:Record<string,unknown>,target:string,prior:number){
 if(!sameId(value.id,target)||!version(value.version)||value.version!==prior+1)return corrupt();
 return {id:value.id,version:value.version};
}
export function registerAdminIam(app:FastifyInstance,pool:Pool,verify:Verify,issuer:string,logins?:StaffLogins){
 app.get('/api/v1/staff/identity',{schema:{security,response:identity}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');
  reply.header('Cache-Control','no-store');
  try{return identityProjection(resultRow(await pool.query('SELECT public.staff_self_identity($1) result',[a.id])),a.id);}catch(e){return mapError(e);}
 });
 app.get<{Querystring:{after?:string;limit?:string}}>('/api/v1/staff/directory',{schema:{security,response:directory,querystring:object({after:uuid,limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'}},[])}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');
  reply.header('Cache-Control','no-store');
  // The SQL function verifies the owner or staff manager; the browser cannot grant either.
  try{const limit=Number(req.query.limit??100);return directoryProjection(resultRow(await pool.query('SELECT public.owner_staff_directory($1,$2,$3) result',[a.id,req.query.after??null,limit])),req.query.after,limit);}catch(e){return mapError(e);}
 });
 app.patch<{Params:{id:string};Body:{version:number;action:string;value:string;reason:string}}>('/api/v1/staff/directory/:id',{schema:{security,params:object({id:uuid}),body:object({version:{type:'integer',minimum:1,maximum:2147483647},action:{type:'string',enum:['display_name','status','grant_role','revoke_role']},value:{type:'string',minLength:1,maxLength:200},reason:{type:'string',minLength:1,maxLength:1000}}),response:{200:object({id:uuid,version:{type:'integer'}}),...errors}}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');
  reply.header('Cache-Control','no-store');const b=req.body;
  try{return await tx(pool,async c=>manageProjection(resultRow(await c.query('SELECT public.owner_staff_manage($1,$2,$3,$4,$5,$6) result',[a.id,req.params.id,b.version,b.action,b.value,b.reason])),req.params.id,b.version));}catch(e){return mapError(e);}
 });
 const newPassword={type:'string',minLength:12,maxLength:128},reason={type:'string',minLength:1,maxLength:1000};
 const limited={rateLimit:{max:10,timeWindow:'1 minute'}};
 app.post<{Body:{username:string;password:string;name:string;role:string;reason:string}}>('/api/v1/staff/directory',{config:limited,schema:{security,body:object({username:{type:'string',minLength:3,maxLength:30,pattern:'^[a-z][a-z0-9]*([._-][a-z0-9]+)*$'},password:newPassword,name:{type:'string',minLength:1,maxLength:200},role:{type:'string',pattern:'^[a-z][a-z0-9_]{0,49}$'},reason}),response:{201:object({id:uuid,version:{type:'integer'}}),...errors}}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');
  reply.header('Cache-Control','no-store');const b=req.body;
  const subject=randomUUID();let attempted=false;
  try{
   const created=await tx(pool,async c=>{
    const row=resultRow(await c.query('SELECT public.staff_create($1,$2,$3,$4,$5,$6,$7) result',[a.id,issuer,subject,b.username,b.name,b.role,b.reason]));
    if(!validId(row.id)||!version(row.version))return corrupt();
    if(!logins)throw new ApiError(503,'staff_login_unavailable');
    attempted=true;await logins.create(subject,b.username,b.password);
    return {id:row.id,version:row.version};
   });
   return reply.code(201).send(created);
  }catch(e){
   // Firebase may hold the login even after an error. Remove it unless the staff record was saved.
   // If this fails too, the leftover login opens nothing: access needs the staff record.
   if(attempted)try{
    const saved=await pool.query('SELECT 1 FROM public.users WHERE oidc_issuer=$1 AND oidc_subject=$2',[issuer,subject]);
    if(saved.rowCount===0)await logins!.remove(subject);
   }catch{req.log.warn({code:'staff_login_cleanup_failed'},'staff login cleanup failed')}
   return mapError(e);
  }
 });
 app.post<{Params:{id:string};Body:{version:number;password:string;reason:string}}>('/api/v1/staff/directory/:id/password',{config:limited,schema:{security,params:object({id:uuid}),body:object({version:{type:'integer',minimum:1,maximum:2147483647},password:newPassword,reason}),response:{200:object({id:uuid,version:{type:'integer'}}),...errors}}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');
  reply.header('Cache-Control','no-store');const b=req.body;
  if(!logins)throw new ApiError(503,'staff_login_unavailable');
  try{
   // Commit the audit entry first, so a password can never change without one.
   const target=await tx(pool,async c=>{
    const row=resultRow(await c.query('SELECT public.staff_password_target($1,$2,$3,$4) result',[a.id,req.params.id,b.version,b.reason]));
    if(typeof row.subject!=='string'||!row.subject)return corrupt();
    return {...manageProjection(row,req.params.id,b.version),subject:row.subject};
   });
   await logins.setPassword(target.subject,b.password);
   return {id:target.id,version:target.version};
  }catch(e){return mapError(e);}
 });
 app.get('/api/v1/staff/roles',{schema:{security,response:{200:object({items:{type:'array',items:roleItem}}),...errors}}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');
  reply.header('Cache-Control','no-store');
  try{return roleListProjection(resultRow(await pool.query('SELECT public.staff_role_list($1) result',[a.id])));}catch(e){return mapError(e);}
 });
 app.post<{Body:{name:string;permissions:string[];reason:string}}>('/api/v1/staff/roles',{schema:{security,body:object({name:roleName,permissions:ticks,reason}),response:{201:object({id:uuid,version:{type:'integer'}}),...errors}}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');
  reply.header('Cache-Control','no-store');const b=req.body;
  try{
   const created=await tx(pool,async c=>{
    const row=resultRow(await c.query('SELECT public.staff_role_save($1,$2,$3,$4,$5,$6,$7) result',[a.id,null,null,b.name,b.permissions,true,b.reason]));
    if(!validId(row.id)||row.version!==1)return corrupt();
    return {id:row.id,version:1};
   });
   return reply.code(201).send(created);
  }catch(e){return mapRoleError(e);}
 });
 app.patch<{Params:{id:string};Body:{version:number;name:string;permissions:string[];active:boolean;reason:string}}>('/api/v1/staff/roles/:id',{schema:{security,params:object({id:uuid}),body:object({version:{type:'integer',minimum:1,maximum:2147483647},name:roleName,permissions:ticks,active:{type:'boolean'},reason}),response:{200:object({id:uuid,version:{type:'integer'}}),...errors}}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');
  reply.header('Cache-Control','no-store');const b=req.body;
  try{return await tx(pool,async c=>manageProjection(resultRow(await c.query('SELECT public.staff_role_save($1,$2,$3,$4,$5,$6,$7) result',[a.id,req.params.id,b.version,b.name,b.permissions,b.active,b.reason])),req.params.id,b.version));}catch(e){return mapRoleError(e);}
 });
 // Owner accounts and arbitrary identity binding remain operator-only.
}
