import {test} from 'node:test';
import assert from 'node:assert/strict';
import {projectStaffNotificationInbox,projectNotificationRead} from '../dist/notifications.js';
const id='00000000-0000-7000-8000-000000000002',date='2026-12-12T00:00:00.123456+00:00';
const row={id,created_at:date,delivered_at:date,read_at:null,kind:'approval_assigned'};
const page={items:[row],nextCursor:null,unreadCount:'1'};
test('staff inbox strips private fields and preserves allowed kind',()=>{
 assert.deepEqual(projectStaffNotificationInbox({...page,items:[{...row,payload:{secret:'private'},recipient_user_id:id,template_code:'private'}]}),page);
 assert.deepEqual(projectStaffNotificationInbox({...page,items:[{...row,kind:'generic'}]}).items[0].kind,'generic');
});
test('staff inbox fails closed on kind, duplicates, malformed cursor, read filter and receipt',()=>{
 for(const value of [{...page,items:[{...row,kind:'private'}]},{...page,items:[row,row]},{...page,nextCursor:id},{...page,items:[{...row,read_at:date}]}])assert.throws(()=>projectStaffNotificationInbox(value,undefined,true),/notification_inbox_unavailable/);
 assert.throws(()=>projectNotificationRead({id,readAt:null},id),/notification_inbox_unavailable/);
});
