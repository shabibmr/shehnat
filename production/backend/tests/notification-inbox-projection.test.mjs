import {test} from 'node:test';
import assert from 'node:assert/strict';
import {projectNotificationInbox,projectNotificationRead} from '../dist/notifications.js';
const id='00000000-0000-7000-8000-000000000002',older='00000000-0000-7000-8000-000000000001',date='2026-12-12T00:00:00.123456+00:00';
const row={id,created_at:date,delivered_at:date,read_at:null,notice:'account_notice'};
const page={items:[row],nextCursor:null,unreadCount:'9007199254740993'};
test('customer notification projection strips all private DB fields and preserves exact count',()=>{
 const result=projectNotificationInbox({...page,items:[{...row,payload:{secret:'private'},recipient_user_id:older,template_code:'private',lease_token:older,notice:'kyc.approved'}],private:'secret'});
 assert.deepEqual(result,{...page,items:[{...row,notice:'kyc.approved'}]});
 assert.deepEqual(projectNotificationInbox({...page,items:[{...row,payload:{secret:'private'},template_code:'synthetic'}]}),page);
 assert.throws(()=>projectNotificationInbox({...page,items:[{...row,notice:'secret'}]}),/notification_inbox_unavailable/);
 assert.deepEqual(projectNotificationRead({id,readAt:date,provider_reference:'secret'},id),{id,readAt:date});
});
test('customer notification projection refuses invalid cursors, duplicate rows, unread violations and mismatched receipts',()=>{
 for(const invalid of [{...page,items:[row,row]},{...page,nextCursor:older},{...page,unreadCount:1},{...page,items:[{...row,delivered_at:null}]},{...page,items:[{...row,read_at:date}]},{...page,items:[{...row,created_at:'December 12'}]}]){
  assert.throws(()=>projectNotificationInbox(invalid,undefined,true),/notification_inbox_unavailable/);
 }
 assert.throws(()=>projectNotificationInbox(page,id),/notification_inbox_unavailable/);
 assert.throws(()=>projectNotificationRead({id:older,readAt:date},id),/notification_inbox_unavailable/);
});
