import {request} from './client';
import type {paths} from './schema';
type IdentityResponse=paths['/api/v1/staff/identity']['get']['responses'][200]['content']['application/json'];
type DirectoryResponse=paths['/api/v1/staff/directory']['get']['responses'][200]['content']['application/json'];
type ManageOperation=paths['/api/v1/staff/directory/{id}']['patch'];
type ManageBody=ManageOperation['requestBody']['content']['application/json'];
type CreateBody=paths['/api/v1/staff/directory']['post']['requestBody']['content']['application/json'];
type ResetBody=paths['/api/v1/staff/directory/{id}/password']['post']['requestBody']['content']['application/json'];
type ManageResponse=ManageOperation['responses'][200]['content']['application/json'];
type RoleList=paths['/api/v1/staff/roles']['get']['responses'][200]['content']['application/json'];
export type NewRole=paths['/api/v1/staff/roles']['post']['requestBody']['content']['application/json'];
type RoleChange=paths['/api/v1/staff/roles/{id}']['patch']['requestBody']['content']['application/json'];
const record=(v:unknown):v is Record<string,unknown>=>v!==null&&typeof v==='object'&&!Array.isArray(v);
const uuid=(v:unknown):v is string=>typeof v==='string'&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
const roles=(v:unknown):v is string[]=>Array.isArray(v)&&v.every((r:unknown)=>typeof r==='string');
const nullableText=(v:unknown):v is string|null=>v===null||typeof v==='string';
function invalid():never{throw new Error('Invalid staff identity response');}
export function decodeStaffIdentity(v:unknown,actorId:string):IdentityResponse{
 if(!record(v)||!uuid(v.id)||v.id!==actorId||typeof v.email!=='string'||!nullableText(v.username)||!nullableText(v.displayName)||!roles(v.roles)||!roles(v.roleNames)||v.roleNames.length!==v.roles.length)return invalid();
 return {id:v.id,email:v.email,username:v.username,displayName:v.displayName,roles:v.roles,roleNames:v.roleNames};
}
function decodeRow(v:unknown){
 if(!record(v)||!uuid(v.id)||typeof v.email!=='string'||!nullableText(v.username)||!nullableText(v.display_name)||typeof v.status!=='string'||typeof v.version!=='number'||!Number.isSafeInteger(v.version)||v.version<1||!roles(v.roles)||typeof v.can_manage!=='boolean')return invalid();
 return {id:v.id,email:v.email,username:v.username,displayName:v.display_name,status:v.status,version:v.version,roles:v.roles,canManage:v.can_manage};
}
export function decodeStaffDirectory(v:unknown):{items:StaffRow[];hasMore:DirectoryResponse['hasMore'];nextCursor:DirectoryResponse['nextCursor']}{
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
export type StaffAction=ManageBody['action'];
export async function manageStaff(row:StaffRow,action:StaffAction,value:string,reason:string):Promise<ManageResponse>{
 const body:ManageBody={version:row.version,action,value,reason};
 const v=await request<unknown>('PATCH','/api/v1/staff/directory/'+encodeURIComponent(row.id),body);
 if(!record(v)||v.id!==row.id||v.version!==row.version+1)return invalid();
 return {id:v.id,version:v.version};
}
export type NewStaff=CreateBody;
export async function createStaff(body:NewStaff){
 const v=await request<unknown>('POST','/api/v1/staff/directory',body);
 if(!record(v)||!uuid(v.id))return invalid();
}
export async function resetStaffPassword(row:StaffRow,password:string,reason:string){
 const body:ResetBody={version:row.version,password,reason};
 const v=await request<unknown>('POST','/api/v1/staff/directory/'+encodeURIComponent(row.id)+'/password',body);
 if(!record(v)||v.id!==row.id||v.version!==row.version+1)return invalid();
}

export type Role=RoleList['items'][number];
export async function staffRoleList():Promise<Role[]>{
 const v=await request<unknown>('GET','/api/v1/staff/roles');
 if(!record(v)||!Array.isArray(v.items))return invalid();
 return v.items.map((r:unknown)=>{
  if(!record(r)||!uuid(r.id)||typeof r.code!=='string'||typeof r.name!=='string'||typeof r.system!=='boolean'||typeof r.active!=='boolean'||typeof r.version!=='number'||!Number.isSafeInteger(r.version)||r.version<1||!roles(r.permissions)||typeof r.holders!=='number'||typeof r.canEdit!=='boolean'||typeof r.canAssign!=='boolean')return invalid();
  return {id:r.id,code:r.code,name:r.name,system:r.system,active:r.active,version:r.version,permissions:r.permissions,holders:r.holders,canEdit:r.canEdit,canAssign:r.canAssign};
 });
}
export async function createRole(body:NewRole){
 const v=await request<unknown>('POST','/api/v1/staff/roles',body);
 if(!record(v)||!uuid(v.id))return invalid();
}
export async function saveRole(role:Role,change:Omit<RoleChange,'version'>){
 const body:RoleChange={version:role.version,...change};
 const v=await request<unknown>('PATCH','/api/v1/staff/roles/'+encodeURIComponent(role.id),body);
 if(!record(v)||v.id!==role.id||v.version!==role.version+1)return invalid();
}
