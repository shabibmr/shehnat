import {request} from './client';
import type {paths} from './schema';
type QueueOperation=paths['/api/v1/staff/approval-queue']['get'];
type QueueResponse=QueueOperation['responses'][200]['content']['application/json'];
type QueueQuery=NonNullable<QueueOperation['parameters']['query']>;
export type QueueSubjectType=NonNullable<QueueQuery['type']>;
import type {AssignmentFilter} from '../lib/reviewQueueFilter';
export const queueSubjectTypes:QueueSubjectType[]=['identity_kyc','investor_registration','manager_registration','kyc_renewal','listing_review','treasury_funding'];
// The Brokers menu shows the same queue limited to Deal Broker work.
export const brokerQueueTypes:QueueSubjectType[]=['identity_kyc','manager_registration','kyc_renewal','listing_review'];
export type QueueScope=NonNullable<QueueQuery['scope']>;
export type QueueCursor=NonNullable<QueueResponse['nextCursor']>;
const record=(v:unknown):v is Record<string,unknown>=>v!==null&&typeof v==='object'&&!Array.isArray(v);
const uuid=(v:unknown):v is string=>typeof v==='string'&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
const timestamp=(v:unknown):v is string=>typeof v==='string'&&Number.isFinite(Date.parse(v));
function invalid():never{throw new Error('Invalid review queue response');}
function row(v:unknown):QueueResponse['items'][number]{
 if(!record(v)||!uuid(v.id)||typeof v.subject_type!=='string'||typeof v.status!=='string'||!uuid(v.current_step_id)||
  !(v.assigned_to===null||uuid(v.assigned_to))||typeof v.version!=='number'||!Number.isSafeInteger(v.version)||v.version<1||
  !timestamp(v.requested_at)||typeof v.step_name!=='string'||!(v.applicant_name===null||typeof v.applicant_name==='string'))return invalid();
 return {id:v.id,subject_type:v.subject_type,status:v.status,current_step_id:v.current_step_id,assigned_to:v.assigned_to,
   version:v.version,requested_at:v.requested_at,step_name:v.step_name,applicant_name:v.applicant_name};
}
export function decodeApprovalQueuePage(v:unknown):QueueResponse{
 if(!record(v)||!Array.isArray(v.items)||v.items.length>100||typeof v.hasMore!=='boolean')return invalid();
 const items=v.items.map(row);
 const c=v.nextCursor;
 let nextCursor:QueueCursor|null=null;
 if(c!==null){if(!record(c)||!timestamp(c.requestedAt)||!uuid(c.id))return invalid();nextCursor={requestedAt:c.requestedAt,id:c.id};}
 if(v.hasMore!==(nextCursor!==null)||new Set(items.map(r=>r.id)).size!==items.length)return invalid();
 if(nextCursor){const last=items.at(-1);if(!last||last.id!==nextCursor.id||last.requested_at!==nextCursor.requestedAt)return invalid();}
 return {items,hasMore:v.hasMore,nextCursor};
}
export async function approvalQueuePage(type:string,assignment:AssignmentFilter,cursor:QueueCursor|null,scope?:QueueScope){
 const query=new URLSearchParams({assignment,limit:'100'});
 if(scope)query.set('scope',scope);
 if(type)query.set('type',type);
 if(cursor){query.set('afterAt',cursor.requestedAt);query.set('afterId',cursor.id);}
 return decodeApprovalQueuePage(await request<unknown>('GET','/api/v1/staff/approval-queue?'+query));
}
