import {afterEach,describe,it,expect,vi} from 'vitest';
import {decodeAuditPage,decodeInbox,decodeAuditExport,auditExport,markNotificationRead} from './auditInbox';
import {invalidateApiSession,setTokenProvider} from './client';
afterEach(()=>{vi.unstubAllGlobals();setTokenProvider(async()=>null);invalidateApiSession();});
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

describe('audit and notification command boundaries',()=>{
 const filters={action:'audit.export',entityType:'',entityId:'',from:'2026-12-01T00:00:00Z',to:'2026-12-02T00:00:00Z'};
 it('sends only the selected bounded export filters and mandatory reason',async()=>{
  const fetchMock=vi.fn(async()=>Response.json({exportId:id,exportedAt:date,count:0,items:[]}));
  vi.stubGlobal('fetch',fetchMock);setTokenProvider(async()=> 'synthetic-owner');
  await auditExport(filters,'Synthetic review');
  expect(fetchMock).toHaveBeenCalledTimes(1);
  expect(fetchMock).toHaveBeenCalledWith('/api/v1/staff/audit-log/export',expect.objectContaining({method:'POST',cache:'no-store',body:JSON.stringify({from:filters.from,to:filters.to,reason:'Synthetic review',action:'audit.export'}),headers:expect.objectContaining({Authorization:'Bearer synthetic-owner'})}));
 });
 it('rejects an export response that completes after a session change',async()=>{
  let started!:()=>void,finish!:(value:unknown)=>void;
  const reading=new Promise<void>(resolve=>{started=resolve;});
  const body=new Promise<unknown>(resolve=>{finish=resolve;});
  const response=new Response(null,{status:200});
  vi.spyOn(response,'json').mockImplementation(()=>{started();return body;});
  vi.stubGlobal('fetch',vi.fn(async()=>response));
  const pending=auditExport(filters,'Synthetic review');
  await reading;invalidateApiSession();finish({exportId:id,exportedAt:date,count:0,items:[]});
  await expect(pending).rejects.toMatchObject({code:'session_changed'});
 });
 it('rejects a foreign read-marker receipt and a denied read without retry',async()=>{
  const fetchMock=vi.fn().mockResolvedValueOnce(Response.json({id:'01900000-0000-7000-8000-000000000002',readAt:date})).mockResolvedValueOnce(Response.json({code:'not_found'},{status:404}));
  vi.stubGlobal('fetch',fetchMock);
  await expect(markNotificationRead(id)).rejects.toThrow('Invalid audit or notification response');
  await expect(markNotificationRead(id)).rejects.toMatchObject({status:404,code:'not_found'});
  expect(fetchMock).toHaveBeenCalledTimes(2);
 });
});
