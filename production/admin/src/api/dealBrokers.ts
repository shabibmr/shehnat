import {request} from './client';
import type {paths} from './schema';
type ExposureOperation=paths['/api/v1/staff/deal-brokers/{id}/exposure']['patch'];
type StatusOperation=paths['/api/v1/staff/deal-brokers/{id}/status']['patch'];
type ExposureBody=ExposureOperation['requestBody']['content']['application/json'];
type ExposureResponse=ExposureOperation['responses'][200]['content']['application/json'];
type StatusBody=StatusOperation['requestBody']['content']['application/json'];
type StatusResponse=StatusOperation['responses'][200]['content']['application/json'];
const record=(v:unknown):v is Record<string,unknown>=>v!==null&&typeof v==='object'&&!Array.isArray(v);
const uuid=(v:unknown):v is string=>typeof v==='string'&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
const version=(v:unknown):v is number=>typeof v==='number'&&Number.isInteger(v)&&v>=1&&v<=2147483647;
const cents=(v:unknown):v is string=>typeof v==='string'&&/^[0-9]{1,18}$/.test(v);
const nullableText=(v:unknown):v is string|null=>v===null||typeof v==='string';
function invalid():never{throw new Error('Invalid Deal Broker response');}
function broker(v:unknown){
 if(!record(v)||!uuid(v.party_id)||!nullableText(v.trading_name)||!(v.exposure_limit_cents===null||cents(v.exposure_limit_cents))||!version(v.profile_version)||!version(v.role_version)||typeof v.role_status!=='string')return invalid();
 return {id:v.party_id,name:v.trading_name,limit:v.exposure_limit_cents,profileVersion:v.profile_version,roleVersion:v.role_version,status:v.role_status};
}
export type Broker=ReturnType<typeof broker>;
// A fresh directory row must match the exact reviewed record, not merely its ID.
export function sameBrokerSnapshot(reviewed:Broker,current:Broker|undefined):boolean{
 return !!current&&current.id===reviewed.id&&current.profileVersion===reviewed.profileVersion&&current.roleVersion===reviewed.roleVersion&&current.status===reviewed.status&&current.limit===reviewed.limit&&current.name===reviewed.name;
}
function history(v:unknown){
 if(!record(v)||!uuid(v.id)||!uuid(v.actor_id)||typeof v.created_at!=='string'||!Number.isFinite(Date.parse(v.created_at))||!(v.previous_cents===null||cents(v.previous_cents))||!cents(v.new_cents)||!(v.profile_version===null||version(v.profile_version))||!nullableText(v.reason)||!(v.kind==='initial_approval'||v.kind==='amendment')||!(v.exposure_source===null||v.exposure_source==='default'||v.exposure_source==='owner_override'))return invalid();
 if(v.kind==='initial_approval'&&(v.previous_cents!==null||v.profile_version!==null)||v.kind==='amendment'&&(v.profile_version===null||v.reason===null||v.exposure_source!==null))return invalid();
 return {id:v.id,actorId:v.actor_id,createdAt:v.created_at,previous:v.previous_cents,next:v.new_cents,profileVersion:v.profile_version,reason:v.reason,kind:v.kind,source:v.exposure_source};
}
function page<T extends {id:string}>(v:unknown,decode:(item:unknown)=>T,cursor:string|null,direction:'asc'|'desc'){
 if(!record(v)||!Array.isArray(v.items)||v.items.length>100||typeof v.hasMore!=='boolean'||!(v.nextCursor===null||uuid(v.nextCursor)))return invalid();
 const items=v.items.map(decode);
 // Migration 076: directory uses ascending party UUID, history descending
 // audit UUID. Enforce the exclusive cursor and strict order, including case.
 let previous=cursor?.toLowerCase()??null;
 for(const item of items){const current=item.id.toLowerCase();if(previous!==null&&(direction==='asc'?current<=previous:current>=previous))return invalid();previous=current;}
 if(v.hasMore!==(v.nextCursor!==null)||(v.nextCursor!==null&&items.at(-1)?.id.toLowerCase()!==v.nextCursor.toLowerCase()))return invalid();
 return {items,hasMore:v.hasMore,nextCursor:v.nextCursor};
}
export const decodeBrokers=(v:unknown,cursor:string|null=null)=>page(v,broker,cursor,'asc');
export const decodeExposureHistory=(v:unknown,cursor:string|null=null)=>page(v,history,cursor,'desc');
function url(path:string,cursor:string|null){const q=new URLSearchParams({limit:'100'});if(cursor)q.set('cursor',cursor);return path+'?'+q;}
const root='/api/v1/staff/deal-brokers';
export async function dealBrokers(cursor:string|null){return decodeBrokers(await request<unknown>('GET',url(root,cursor)),cursor);}
export async function exposureHistory(id:string,cursor:string|null){return decodeExposureHistory(await request<unknown>('GET',url(root+'/'+encodeURIComponent(id)+'/exposure-history',cursor)),cursor);}
export async function changeExposure(broker:Broker,amount:string,reason:string):Promise<ExposureResponse>{
 const body:ExposureBody={profileVersion:broker.profileVersion,roleVersion:broker.roleVersion,exposureLimitCents:amount,reason};
 const v=await request<unknown>('PATCH',root+'/'+encodeURIComponent(broker.id)+'/exposure',body);
 if(!record(v)||v.partyId!==broker.id||!cents(v.exposureLimitCents)||v.exposureLimitCents!==amount||!version(v.profileVersion)||v.profileVersion!==broker.profileVersion+1||v.roleVersion!==broker.roleVersion)return invalid();
 return {partyId:v.partyId,exposureLimitCents:v.exposureLimitCents,profileVersion:v.profileVersion,roleVersion:broker.roleVersion};
}

export async function changeBrokerStatus(broker:Broker,status:StatusBody['status'],reason:string):Promise<StatusResponse>{
 const body:StatusBody={profileVersion:broker.profileVersion,roleVersion:broker.roleVersion,status,reason};
 const v=await request<unknown>('PATCH',root+'/'+encodeURIComponent(broker.id)+'/status',body);
 if(!record(v)||v.partyId!==broker.id||v.status!==status||v.profileVersion!==broker.profileVersion||v.roleVersion!==broker.roleVersion+1)return invalid();
 return {partyId:broker.id,status,profileVersion:broker.profileVersion,roleVersion:broker.roleVersion+1};
}
