import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,customer,ApiError,type Verify} from './auth.js';

const security=[{bearerAuth:[]}];
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
function fail(error:unknown):never{
 const code=(error as {code?:string}).code;
 if(code==='42501')throw new ApiError(403,'forbidden');
 if(code==='P0002')throw new ApiError(404,'not_found');
 if(code==='22023')throw new ApiError(400,'invalid_request');
 throw error;
}
const validId=(v:unknown):v is string=>typeof v==='string'&&new RegExp(uuid.pattern).test(v)&&v===v.toLowerCase();
const timestamp=(v:unknown):v is string=>typeof v==='string'&&/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?(?:Z|[+-]\d{2}:\d{2})$/.test(v)&&Number.isFinite(Date.parse(v));
const unavailable=()=>new ApiError(503,'notification_inbox_unavailable');
const notices=new Set(['account_notice','kyc.submitted','kyc.approved','kyc.rejected','kyc.returned','manager.submitted','manager.approved','manager.rejected','manager.returned','registration.reopened','listing.approved','listing.review_closed','listing.funded','listing.withdrawn','overrun.approve','overrun.reject','overrun.cancel','overrun.execute','proceeds.approve','proceeds.reject','proceeds.cancel','proceeds.consumed','shipment.activate','shipment.start','shipment.complete','shipment.verify','shipment.amendment_applied','shipment.delay_reported','shipment.delay_resolved','expense.proposed','expense.approved','expense.rejected','expense.closed','withdrawal.pending','withdrawal.review','withdrawal.approved','withdrawal.rejected','withdrawal.paid','withdrawal.failed','contribution.refunded','wallet.topup_credited','wallet.topup_reversed']);
/** SQL remains the ownership authority. Expose only its documented public metadata. */
export function projectNotificationInbox(value:unknown,before?:string,unread=false){
 if(!value||typeof value!=='object'||!('items' in value)||!Array.isArray(value.items)||value.items.length>50||!('nextCursor' in value)||!('unreadCount' in value)||typeof value.unreadCount!=='string'||!/^(0|[1-9][0-9]{0,18})$/.test(value.unreadCount))throw unavailable();
 if(before!==undefined&&!validId(before.toLowerCase()))throw unavailable();
 let previous=before?.toLowerCase();
 const items:{id:string;created_at:string;delivered_at:string;read_at:string|null;notice:string}[]=[];
 for(const row of value.items){
  if(!row||typeof row!=='object'||!validId(row.id)||(previous!==undefined&&row.id>=previous)||!timestamp(row.created_at)||!timestamp(row.delivered_at)||(row.read_at!==null&&!timestamp(row.read_at))||(unread&&row.read_at!==null)||typeof row.notice!=='string'||!notices.has(row.notice))throw unavailable();
  items.push({id:row.id,created_at:row.created_at,delivered_at:row.delivered_at,read_at:row.read_at,notice:row.notice});
  previous=row.id;
 }
 const next=value.nextCursor;
 if(next!==null&&(!validId(next)||items.length!==50||next!==items.at(-1)?.id))throw unavailable();
 return {items,nextCursor:next,unreadCount:value.unreadCount};
}
export function projectNotificationRead(value:unknown,id:string){
 if(!value||typeof value!=='object'||!('id' in value)||!validId(value.id)||value.id!==id.toLowerCase()||!('readAt' in value)||!timestamp(value.readAt))throw unavailable();
 return {id:value.id,readAt:value.readAt};
}
export function registerNotifications(app:FastifyInstance,pool:Pool,verify:Verify){
 app.get<{Querystring:{before?:string;unread?:string}}>('/api/v1/me/notifications',{
  schema:{security,querystring:{type:'object',additionalProperties:false,properties:{before:uuid,unread:{type:'string',enum:['true','false']}}}}
 },async(req,reply)=>{
  const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
  try{const {rows}=await pool.query('SELECT public.investor_inbox($1,$2,$3) result',[a.id,req.query.before??null,req.query.unread==='true']);if(rows.length!==1)throw unavailable();return projectNotificationInbox(rows[0].result,req.query.before,req.query.unread==='true')}catch(e){fail(e)}
 });
 app.post<{Params:{id:string}}>('/api/v1/me/notifications/:id/read',{
  schema:{security,params:{type:'object',additionalProperties:false,required:['id'],properties:{id:uuid}}}
 },async(req,reply)=>{
  const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
  try{const {rows}=await pool.query('SELECT public.investor_notification_read($1,$2) result',[a.id,req.params.id]);if(rows.length!==1)throw unavailable();return projectNotificationRead(rows[0].result,req.params.id)}catch(e){fail(e)}
 });
}
