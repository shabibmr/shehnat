import {request} from './client';
import type {paths} from './schema';
type AuditResponse=paths['/api/v1/staff/audit-log']['get']['responses'][200]['content']['application/json'];
type InboxResponse=paths['/api/v1/staff/notifications']['get']['responses'][200]['content']['application/json'];
type MarkerResponse=paths['/api/v1/staff/notifications/{id}/read']['post']['responses'][200]['content']['application/json'];
type ExportOperation=paths['/api/v1/staff/audit-log/export']['post'];
type ExportBody=ExportOperation['requestBody']['content']['application/json'];
type ExportResponse=ExportOperation['responses'][200]['content']['application/json'];
const record=(v:unknown):v is Record<string,unknown>=>v!==null&&typeof v==='object'&&!Array.isArray(v);
const uuid=(v:unknown):v is string=>typeof v==='string'&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
const time=(v:unknown):v is string=>typeof v==='string'&&Number.isFinite(Date.parse(v));
function invalid():never{throw new Error('Invalid audit or notification response');}
export type AuditCursor=NonNullable<AuditResponse['nextCursor']>;
export interface AuditFilters{action:string;entityType:string;entityId:string;from:string;to:string}
function auditRow(v:unknown):AuditResponse['items'][number]{
 if(!record(v)||!uuid(v.id)||!(v.actor_id===null||uuid(v.actor_id))||typeof v.actor_kind!=='string'||typeof v.action!=='string'||typeof v.entity_type!=='string'||!(v.entity_id===null||uuid(v.entity_id))||!time(v.created_at))return invalid();
 return {id:v.id,actor_id:v.actor_id,actor_kind:v.actor_kind,action:v.action,entity_type:v.entity_type,entity_id:v.entity_id,created_at:v.created_at};
}
export function decodeAuditPage(v:unknown):AuditResponse{
 if(!record(v)||!Array.isArray(v.items)||v.items.length>100||typeof v.hasMore!=='boolean')return invalid();
 const items=v.items.map(auditRow);const c=v.nextCursor;let nextCursor:AuditCursor|null=null;
 if(c!==null){if(!record(c)||!time(c.createdAt)||!uuid(c.id))return invalid();nextCursor={createdAt:c.createdAt,id:c.id};}
 const last=items.at(-1);
 if(v.hasMore!==(nextCursor!==null)||new Set(items.map(r=>r.id)).size!==items.length||(nextCursor&&(!last||last.id!==nextCursor.id||last.created_at!==nextCursor.createdAt)))return invalid();
 return {items,hasMore:v.hasMore,nextCursor};
}
function notice(v:unknown):InboxResponse['items'][number]{
 if(!record(v)||!uuid(v.id)||!time(v.created_at)||!time(v.delivered_at)||!(v.read_at===null||time(v.read_at)))return invalid();
 if(v.kind!=='approval_assigned'&&v.kind!=='generic')return invalid();
 return {id:v.id,created_at:v.created_at,delivered_at:v.delivered_at,read_at:v.read_at,kind:v.kind};
}
export function decodeInbox(v:unknown):InboxResponse{
 if(!record(v)||!Array.isArray(v.items)||v.items.length>50||!(v.nextCursor===null||uuid(v.nextCursor))||typeof v.unreadCount!=='string'||!/^[0-9]+$/.test(v.unreadCount))return invalid();
 const items=v.items.map(notice);if(new Set(items.map(r=>r.id)).size!==items.length||(v.nextCursor!==null&&items.at(-1)?.id!==v.nextCursor))return invalid();
 return {items,nextCursor:v.nextCursor,unreadCount:v.unreadCount};
}
export async function auditPage(filters:AuditFilters,cursor:AuditCursor|null){
 const q=new URLSearchParams({limit:'100'});
 for(const [key,value] of Object.entries(filters))if(value)q.set(key,value);
 if(cursor){q.set('beforeAt',cursor.createdAt);q.set('beforeId',cursor.id);}
 return decodeAuditPage(await request<unknown>('GET','/api/v1/staff/audit-log?'+q));
}
export async function notificationPage(unread:boolean,before:string|null){
 const q=new URLSearchParams({unread:String(unread)});if(before)q.set('before',before);
 return decodeInbox(await request<unknown>('GET','/api/v1/staff/notifications?'+q));
}
export async function markNotificationRead(id:string):Promise<MarkerResponse>{
 const v=await request<unknown>('POST','/api/v1/staff/notifications/'+encodeURIComponent(id)+'/read');
 if(!record(v)||v.id!==id||!time(v.readAt))return invalid();
 return {id,readAt:v.readAt};
}

export function decodeAuditExport(v:unknown):ExportResponse{
 if(!record(v)||!uuid(v.exportId)||!time(v.exportedAt)||!Array.isArray(v.items)||v.items.length>1000||v.count!==v.items.length)return invalid();
 const items=v.items.map(auditRow);if(new Set(items.map(r=>r.id)).size!==items.length)return invalid();
 return {exportId:v.exportId,exportedAt:v.exportedAt,count:items.length,items};
}
export async function auditExport(filters:AuditFilters,reason:string){
 const body:ExportBody={from:filters.from,to:filters.to,reason,...(filters.action?{action:filters.action}:{}),...(filters.entityType?{entityType:filters.entityType}:{}),...(filters.entityId?{entityId:filters.entityId}:{})};
 return decodeAuditExport(await request<unknown>('POST','/api/v1/staff/audit-log/export',body));
}
