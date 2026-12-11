import {request} from './client';
const record=(v:unknown):v is Record<string,unknown>=>v!==null&&typeof v==='object'&&!Array.isArray(v);
const uuid=(v:unknown):v is string=>typeof v==='string'&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
const roles=(v:unknown):v is string[]=>Array.isArray(v)&&v.every((r:unknown)=>typeof r==='string');
const nullableText=(v:unknown):v is string|null=>v===null||typeof v==='string';
function invalid():never{throw new Error('Invalid staff identity response');}
export function decodeStaffIdentity(v:unknown,actorId:string){
 if(!record(v)||!uuid(v.id)||v.id!==actorId||typeof v.email!=='string'||!nullableText(v.displayName)||!roles(v.roles))return invalid();
 return {id:v.id,email:v.email,displayName:v.displayName,roles:v.roles};
}
function decodeRow(v:unknown){
 if(!record(v)||!uuid(v.id)||typeof v.email!=='string'||!nullableText(v.display_name)||typeof v.status!=='string'||typeof v.version!=='number'||!Number.isSafeInteger(v.version)||v.version<1||!roles(v.roles))return invalid();
 return {id:v.id,email:v.email,displayName:v.display_name,status:v.status,version:v.version,roles:v.roles};
}
export function decodeStaffDirectory(v:unknown){
 if(!record(v)||!Array.isArray(v.items)||v.items.length>100||typeof v.hasMore!=='boolean'||!(v.nextCursor===null||uuid(v.nextCursor)))return invalid();
 const items=v.items.map(decodeRow);
 if(v.hasMore!==(v.nextCursor!==null)||new Set(items.map(r=>r.id)).size!==items.length||(v.nextCursor!==null&&items.at(-1)?.id!==v.nextCursor))return invalid();
 return {items,hasMore:v.hasMore,nextCursor:v.nextCursor};
}
export async function staffIdentity(actorId:string){return decodeStaffIdentity(await request<unknown>('GET','/api/v1/staff/identity'),actorId);}
export async function staffDirectory(after:string|null){
 const q=new URLSearchParams({limit:'100'});if(after)q.set('after',after);
 return decodeStaffDirectory(await request<unknown>('GET','/api/v1/staff/directory?'+q));
}

export type StaffRow=ReturnType<typeof decodeRow>;
export type StaffAction='display_name'|'status'|'grant_role'|'revoke_role';
export async function manageStaff(row:StaffRow,action:StaffAction,value:string,reason:string){
 const v=await request<unknown>('PATCH','/api/v1/staff/directory/'+encodeURIComponent(row.id),{version:row.version,action,value,reason});
 if(!record(v)||v.id!==row.id||v.version!==row.version+1)return invalid();
 return {id:v.id,version:v.version};
}
