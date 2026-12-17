import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {apiErrorResponse} from './admin-read-contracts.js';
import {projectStaffNotificationInbox,projectNotificationRead} from './notifications.js';
const string={type:'string'},nullableString={type:'string',nullable:true};
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const date={type:'string',format:'date-time',maxLength:40};
const text=(maxLength:number)=>({type:'string',minLength:1,maxLength});
const object=(properties:Record<string,unknown>,required=Object.keys(properties))=>({type:'object',properties,required,additionalProperties:false});
const response=(properties:Record<string,unknown>)=>({200:object(properties),...Object.fromEntries([400,401,403,404,409,422,429,500,503].map(s=>[s,apiErrorResponse]))});
const security=[{bearerAuth:[]}];
const auditRow=object({id:uuid,actor_id:nullableString,actor_kind:string,action:string,entity_type:string,entity_id:nullableString,created_at:string});
const audit=response({items:{type:'array',items:auditRow},hasMore:{type:'boolean'},nextCursor:{...object({createdAt:string,id:uuid}),nullable:true}});
const inbox=response({items:{type:'array',items:object({id:uuid,created_at:string,delivered_at:string,read_at:nullableString,kind:{type:'string',enum:['approval_assigned','generic']}})},nextCursor:{...uuid,nullable:true},unreadCount:{type:'string',pattern:'^[0-9]+$'}});
const marker=response({id:uuid,readAt:string});
interface AuditQuery{action?:string;entityType?:string;entityId?:string;from?:string;to?:string;beforeAt?:string;beforeId?:string;limit?:string}
function mapError(e:unknown):never{
 const code=(e as {code?:string}|null)?.code;
 if(code==='42501')throw new ApiError(403,'forbidden');if(code==='P0002')throw new ApiError(404,'not_found');
 if(code==='54000')throw new ApiError(422,'audit_export_too_large');
 if(code==='22023'||code==='22007'||code==='22008')throw new ApiError(400,'invalid_request');throw e;
}
export function registerAdminAuditInbox(app:FastifyInstance,pool:Pool,verify:Verify){
 app.get<{Querystring:AuditQuery}>('/api/v1/staff/audit-log',{schema:{security,response:audit,querystring:object({action:text(200),entityType:text(100),entityId:uuid,from:date,to:date,beforeAt:date,beforeId:uuid,limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'}},[])}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');reply.header('Cache-Control','no-store');const q=req.query;
  if(Boolean(q.beforeAt)!==Boolean(q.beforeId))throw new ApiError(400,'invalid_request');
  try{return (await pool.query('SELECT public.owner_audit_search($1,$2,$3,$4,$5,$6,$7,$8,$9) result',[a.id,q.action??null,q.entityType??null,q.entityId??null,q.from??null,q.to??null,q.beforeAt??null,q.beforeId??null,Number(q.limit??100)])).rows[0].result;}catch(e){return mapError(e);}
 });
 app.post<{Body:{action?:string;entityType?:string;entityId?:string;from:string;to:string;reason:string}}>('/api/v1/staff/audit-log/export',{schema:{security,body:object({action:text(200),entityType:text(100),entityId:uuid,from:date,to:date,reason:text(1000)},['from','to','reason']),response:response({exportId:uuid,exportedAt:string,count:{type:'integer',minimum:0,maximum:1000},items:{type:'array',maxItems:1000,items:auditRow}})}},async(req,reply)=>{
  const actorValue=await actor(req,pool,verify);if(actorValue.account_type!=='staff')throw new ApiError(403,'staff_required');reply.header('Cache-Control','no-store');const b=req.body;
  try{return await tx(pool,async c=>(await c.query('SELECT public.owner_audit_export($1,$2,$3,$4,$5,$6,$7) result',[actorValue.id,b.action??null,b.entityType??null,b.entityId??null,b.from,b.to,b.reason])).rows[0].result);}catch(e){return mapError(e);}
 });
 app.get<{Querystring:{before?:string;unread?:string}}>('/api/v1/staff/notifications',{schema:{security,response:inbox,querystring:object({before:uuid,unread:{type:'string',enum:['true','false']}},[])}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');reply.header('Cache-Control','no-store');
  try{const {rows}=await pool.query('SELECT public.staff_notification_inbox($1,$2,$3) result',[a.id,req.query.before??null,req.query.unread==='true']);if(rows.length!==1)throw new ApiError(503,'notification_inbox_unavailable');return projectStaffNotificationInbox(rows[0].result,req.query.before,req.query.unread==='true');}catch(e){return mapError(e);}
 });
 app.post<{Params:{id:string}}>('/api/v1/staff/notifications/:id/read',{schema:{security,response:marker,params:object({id:uuid})}},async(req,reply)=>{
  const a=await actor(req,pool,verify);if(a.account_type!=='staff')throw new ApiError(403,'staff_required');reply.header('Cache-Control','no-store');
  try{return await tx(pool,async c=>{const {rows}=await c.query('SELECT public.staff_notification_read($1,$2) result',[a.id,req.params.id]);if(rows.length!==1)throw new ApiError(503,'notification_inbox_unavailable');return projectNotificationRead(rows[0].result,req.params.id);});}catch(e){return mapError(e);}
 });
}
