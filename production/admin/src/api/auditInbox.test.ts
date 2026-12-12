import {describe,it,expect} from 'vitest';
import {decodeAuditPage,decodeInbox,decodeAuditExport} from './auditInbox';
const id='01900000-0000-7000-8000-000000000001',date='2026-12-11T12:00:00.123456Z';
describe('audit and inbox metadata decoders',()=>{
 it('projects only audit metadata and preserves cursor',()=>{
 const row={id,actor_id:null,actor_kind:'system',action:'test',entity_type:'test',entity_id:null,created_at:date,details:{secret:'hidden'}};
 const result=decodeAuditPage({items:[row],hasMore:true,nextCursor:{id,createdAt:date}});
 expect(result.items[0]).not.toHaveProperty('details');expect(result.nextCursor?.createdAt).toBe(date);
 });
 it('keeps unread count exact, strips notification payload, rejects numeric count',()=>{
 const row={id,created_at:date,delivered_at:date,read_at:null,kind:'generic',payload:{secret:'hidden'}};
 const result=decodeInbox({items:[row],nextCursor:null,unreadCount:'9007199254740993'});
 expect(result.unreadCount).toBe('9007199254740993');expect(result.items[0]).not.toHaveProperty('payload');
 expect(()=>decodeInbox({items:[row],nextCursor:null,unreadCount:1})).toThrow();
 });
});

it('exports only complete unique metadata rows',()=>{
 const row={id,actor_id:null,actor_kind:'system',action:'test',entity_type:'test',entity_id:null,created_at:date,details:{secret:'hidden'}};
 const result=decodeAuditExport({exportId:id,exportedAt:date,count:1,items:[row]});
 expect(result.count).toBe(1);expect(result.items[0]).not.toHaveProperty('details');
 expect(()=>decodeAuditExport({exportId:id,exportedAt:date,count:2,items:[row]})).toThrow();
 expect(()=>decodeAuditExport({exportId:id,exportedAt:date,count:2,items:[row,row]})).toThrow();
});
