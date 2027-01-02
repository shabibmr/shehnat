import {request,requestBlob} from './client';
import type {paths} from './schema';
type ExposureOperation=paths['/api/v1/staff/deal-brokers/{id}/exposure']['patch'];
type StatusOperation=paths['/api/v1/staff/deal-brokers/{id}/status']['patch'];
type ExposureBody=ExposureOperation['requestBody']['content']['application/json'];
type ExposureResponse=ExposureOperation['responses'][200]['content']['application/json'];
type StatusBody=StatusOperation['requestBody']['content']['application/json'];
type StatusResponse=StatusOperation['responses'][200]['content']['application/json'];
type Read<P extends keyof paths>=paths[P] extends {get:{responses:{200:{content:{'application/json':infer R}}}}}?R:never;
export type BrokerProfile=Read<'/api/v1/staff/deal-brokers/{id}'>;
export type BrokerDocument=Read<'/api/v1/staff/deal-brokers/{id}/documents'>['items'][number];
export type BrokerBankAccount=Read<'/api/v1/staff/deal-brokers/{id}/bank-accounts'>['items'][number];
export type BrokerApplication=Read<'/api/v1/staff/deal-brokers/{id}/applications'>['items'][number];
export type BrokerStatusChange=Read<'/api/v1/staff/deal-brokers/{id}/status-history'>['items'][number];
export type BrokerOverview=Read<'/api/v1/staff/deal-brokers/overview'>;
export interface BrokerFilters{q:string;status:string;kycStatus:string;countryId:string}
// The version pair a command was reviewed against.
export interface BrokerVersions{id:string;profileVersion:number;roleVersion:number}
const record=(v:unknown):v is Record<string,unknown>=>v!==null&&typeof v==='object'&&!Array.isArray(v);
const uuid=(v:unknown):v is string=>typeof v==='string'&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
const version=(v:unknown):v is number=>typeof v==='number'&&Number.isInteger(v)&&v>=1&&v<=2147483647;
const cents=(v:unknown):v is string=>typeof v==='string'&&/^[0-9]{1,18}$/.test(v);
const nullableText=(v:unknown):v is string|null=>v===null||typeof v==='string';
function invalid():never{throw new Error('Invalid Deal Broker response');}
const total=(v:unknown):v is string=>typeof v==='string'&&/^[0-9]{1,30}$/.test(v);
const text=(v:unknown):v is string=>typeof v==='string';
const time=(v:unknown):v is string=>typeof v==='string'&&Number.isFinite(Date.parse(v));
const flag=(v:unknown):v is boolean=>typeof v==='boolean';
const whole=(v:unknown):v is number=>typeof v==='number'&&Number.isSafeInteger(v)&&v>=0;
const optional=(check:(v:unknown)=>boolean)=>(v:unknown)=>v===null||check(v);
// Every listed field must be present and well formed before it reaches a screen.
function shape(v:unknown,checks:Record<string,(v:unknown)=>boolean>):Record<string,unknown>{
 if(!record(v)||Object.entries(checks).some(([key,check])=>!check(v[key])))return invalid();
 return v;
}
function broker(v:unknown){
 if(!record(v)||!uuid(v.party_id)||!nullableText(v.trading_name)||!(v.exposure_limit_cents===null||cents(v.exposure_limit_cents))||!version(v.profile_version)||!version(v.role_version)||typeof v.role_status!=='string')return invalid();
 if(!text(v.party_number)||!text(v.display_name)||!text(v.email)||!(v.registration_country_id===null||uuid(v.registration_country_id))||!text(v.kyc_status)||!total(v.exposure_used_cents)||!whole(v.live_listing_count)||!(v.approved_at===null||time(v.approved_at)))return invalid();
 return {id:v.party_id,name:v.trading_name,limit:v.exposure_limit_cents,profileVersion:v.profile_version,roleVersion:v.role_version,status:v.role_status,
  partyNumber:v.party_number,displayName:v.display_name,email:v.email,countryId:v.registration_country_id,kycStatus:v.kyc_status,used:v.exposure_used_cents,liveListings:v.live_listing_count,approvedAt:v.approved_at};
}
export type Broker=ReturnType<typeof broker>;
// A command may only use the record the owner is still looking at.
export function sameProfileSnapshot(reviewed:BrokerProfile,current:BrokerProfile|undefined):boolean{
 return !!current&&current.partyId===reviewed.partyId&&current.profileVersion===reviewed.profileVersion&&current.roleVersion===reviewed.roleVersion&&current.roleStatus===reviewed.roleStatus&&current.exposure.limitCents===reviewed.exposure.limitCents;
}
function history(v:unknown){
 if(!record(v)||!uuid(v.id)||!uuid(v.actor_id)||typeof v.created_at!=='string'||!Number.isFinite(Date.parse(v.created_at))||!(v.previous_cents===null||cents(v.previous_cents))||!cents(v.new_cents)||!(v.profile_version===null||version(v.profile_version))||!nullableText(v.reason)||!(v.kind==='initial_approval'||v.kind==='amendment')||!(v.exposure_source===null||v.exposure_source==='default'||v.exposure_source==='owner_override'))return invalid();
 if(v.kind==='initial_approval'&&(v.previous_cents!==null||v.profile_version!==null)||v.kind==='amendment'&&(v.profile_version===null||v.reason===null||v.exposure_source!==null))return invalid();
 return {id:v.id,actorId:v.actor_id,createdAt:v.created_at,previous:v.previous_cents,next:v.new_cents,profileVersion:v.profile_version,reason:v.reason,kind:v.kind,source:v.exposure_source};
}
function page<T extends {id:string}>(v:unknown,decode:(item:unknown)=>T){
 if(!record(v)||!Array.isArray(v.items)||v.items.length>100||typeof v.hasMore!=='boolean'||!(v.nextCursor===null||uuid(v.nextCursor)))return invalid();
 const items=v.items.map(decode);
 if(v.hasMore!==(v.nextCursor!==null)||new Set(items.map(i=>i.id)).size!==items.length||(v.nextCursor!==null&&items.at(-1)?.id!==v.nextCursor))return invalid();
 return {items,hasMore:v.hasMore,nextCursor:v.nextCursor};
}
export const decodeBrokers=(v:unknown)=>page(v,broker);
export const decodeExposureHistory=(v:unknown)=>page(v,history);
export function decodeProfile(v:unknown):BrokerProfile{
 const codes=(x:unknown)=>Array.isArray(x)&&x.every(text);
 const p=shape(v,{partyId:uuid,profileVersion:version,roleVersion:version,roleStatus:text,kycStatus:text,party:record,trading:record,exposure:record,listingCounts:record,restrictions:Array.isArray,actions:record});
 shape(p.party,{partyNumber:text,displayName:text,email:text,userStatus:text,nationalityId:optional(uuid),residenceCountryId:optional(uuid),kycVerifiedAt:optional(time),createdAt:time});
 shape(p.trading,{name:nullableText,registrationCountryId:optional(uuid),registrationNumber:nullableText,activities:nullableText,yearsOfExperience:optional(whole),previousShipmentCount:optional(whole),approvedAt:optional(time)});
 shape(p.exposure,{limitCents:optional(cents),usedCents:total,availableCents:optional(cents)});
 shape(p.actions,{canSuspend:flag,suspendBlockers:codes,canReactivate:flag,reactivateBlockers:codes});
 if(!Object.values(p.listingCounts as object).every(whole))return invalid();
 (p.restrictions as unknown[]).forEach(r=>shape(r,{type:text,reason:text,effectiveFrom:time,effectiveTo:optional(time)}));
 return p as unknown as BrokerProfile;
}
// A tile the server could not compute is null; anything else must be well formed.
export function decodeOverview(v:unknown):BrokerOverview{
 const o=shape(v,{asOf:time,pendingRegistrations:optional(whole),pendingListingReviews:optional(whole),brokers:optional(record),listingsByStatus:optional(record),
  activeDeals:optional(record),exposure:optional(record),brokerContributionsCents:optional(total),lateShipments:optional(whole)});
 if(o.brokers!==null)shape(o.brokers,{active:whole,suspended:whole,revoked:whole});
 if(o.activeDeals!==null)shape(o.activeDeals,{count:whole,targetCents:total,fundedCents:total});
 if(o.exposure!==null)shape(o.exposure,{limitCents:total,usedCents:total});
 if(o.listingsByStatus!==null&&!Object.values(o.listingsByStatus as object).every(whole))return invalid();
 return o as unknown as BrokerOverview;
}
function rows<T>(checks:Record<string,(v:unknown)=>boolean>,key='id'){
 return (v:unknown)=>{
  if(!record(v)||!Array.isArray(v.items))return invalid();
  const decoded=page({...v,items:v.items},item=>{const row=shape(item,{...checks,[key]:uuid});return {id:row[key] as string,row:row as T};});
  return {...decoded,items:decoded.items.map(i=>i.row)};
 };
}
export const decodeDocuments=rows<BrokerDocument>({documentType:text,purpose:text,applicationNumber:text,revision:whole,fileName:text,mimeType:text,sizeBytes:total,scanStatus:text,uploadedBy:text,uploadedAt:time},'versionId');
export const decodeBankAccounts=rows<BrokerBankAccount>({bankName:text,bankCountryId:uuid,accountHolderName:text,lastFour:nullableText,status:text,isDefault:flag,isActive:flag,submittedAt:time});
export const decodeApplications=rows<BrokerApplication>({applicationNumber:text,applicationType:text,status:text,revision:whole,submittedAt:optional(time),decidedAt:optional(time),decisionReason:nullableText});
export const decodeStatusHistory=rows<BrokerStatusChange>({createdAt:time,from:nullableText,to:nullableText,reason:nullableText,actorId:optional(uuid),actorName:nullableText});
function url(path:string,cursor:string|null,extra:Record<string,string>={}){const q=new URLSearchParams({limit:'50'});for(const [key,value] of Object.entries(extra))if(value)q.set(key,value);if(cursor)q.set('cursor',cursor);return path+'?'+q;}
const root='/api/v1/staff/deal-brokers';
const one=(id:string,tail='')=>root+'/'+encodeURIComponent(id)+tail;
const read=async(path:string)=>request<unknown>('GET',path);
export async function brokerOverview(){return decodeOverview(await read(root+'/overview'));}
export async function dealBrokers(cursor:string|null,filters?:BrokerFilters){return decodeBrokers(await read(url(root,cursor,{...filters})));}
export async function brokerProfile(id:string){const v=decodeProfile(await read(one(id)));if(v.partyId.toLowerCase()!==id.toLowerCase())return invalid();return v;}
export async function exposureHistory(id:string,cursor:string|null){return decodeExposureHistory(await read(url(one(id,'/exposure-history'),cursor)));}
export async function brokerDocuments(id:string,cursor:string|null){return decodeDocuments(await read(url(one(id,'/documents'),cursor)));}
export const brokerDocument=(id:string,versionId:string)=>requestBlob(one(id,'/documents/'+encodeURIComponent(versionId)));
export async function brokerBankAccounts(id:string,cursor:string|null){return decodeBankAccounts(await read(url(one(id,'/bank-accounts'),cursor)));}
export async function brokerApplications(id:string,cursor:string|null){return decodeApplications(await read(url(one(id,'/applications'),cursor)));}
export async function brokerStatusHistory(id:string,cursor:string|null){return decodeStatusHistory(await read(url(one(id,'/status-history'),cursor)));}
export async function changeExposure(broker:BrokerVersions,amount:string,reason:string):Promise<ExposureResponse>{
 const body:ExposureBody={profileVersion:broker.profileVersion,roleVersion:broker.roleVersion,exposureLimitCents:amount,reason};
 const v=await request<unknown>('PATCH',one(broker.id,'/exposure'),body);
 if(!record(v)||v.partyId!==broker.id||!cents(v.exposureLimitCents)||v.exposureLimitCents!==amount||!version(v.profileVersion)||v.profileVersion!==broker.profileVersion+1||v.roleVersion!==broker.roleVersion)return invalid();
 return {partyId:v.partyId,exposureLimitCents:v.exposureLimitCents,profileVersion:v.profileVersion,roleVersion:broker.roleVersion};
}

export async function changeBrokerStatus(broker:BrokerVersions,status:StatusBody['status'],reason:string):Promise<StatusResponse>{
 const body:StatusBody={profileVersion:broker.profileVersion,roleVersion:broker.roleVersion,status,reason};
 const v=await request<unknown>('PATCH',one(broker.id,'/status'),body);
 if(!record(v)||v.partyId!==broker.id||v.status!==status||v.profileVersion!==broker.profileVersion||v.roleVersion!==broker.roleVersion+1)return invalid();
 return {partyId:broker.id,status,profileVersion:broker.profileVersion,roleVersion:broker.roleVersion+1};
}
