import {describe,it,expect} from 'vitest';
import {decodeApprovalQueuePage} from './approvalQueue';
const id='01900000-0000-7000-8000-000000000001';
const date='2026-12-11T12:00:00.123456+00:00';
const row={id,subject_type:'identity_kyc',status:'pending',current_step_id:id,assigned_to:null,version:1,requested_at:date,step_name:'Identity review',applicant_name:null};
describe('queue page wire validation',()=>{
 it('preserves exact cursor timestamp and nullable applicant',()=>{
  const data=decodeApprovalQueuePage({items:[row],hasMore:true,nextCursor:{id,requestedAt:date}});
  expect(data.nextCursor?.requestedAt).toBe(date);expect(data.items[0]?.applicant_name).toBeNull();
 });
 it('rejects inconsistent cursors, duplicate rows and invalid versions',()=>{
  expect(()=>decodeApprovalQueuePage({items:[row],hasMore:true,nextCursor:null})).toThrow();
  expect(()=>decodeApprovalQueuePage({items:[row,row],hasMore:false,nextCursor:null})).toThrow();
  expect(()=>decodeApprovalQueuePage({items:[{...row,version:0}],hasMore:false,nextCursor:null})).toThrow();
 });
});
