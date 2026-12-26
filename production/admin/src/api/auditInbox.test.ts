import {afterEach,describe,it,expect,vi} from 'vitest';
import {decodeAuditPage,decodeInbox,decodeAuditExport,auditPage,auditExport,notificationPage,markNotificationRead} from './auditInbox';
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

describe('audit and inbox response scope',()=>{
 const entity='abcdef00-0000-7000-8000-000000000002';
 const filters={action:'audit.export',entityType:'audit_log',entityId:entity.toUpperCase(),from:'2026-12-11T00:00:00Z',to:'2026-12-12T00:00:00Z'};
 const row={id,actor_id:null,actor_kind:'system',action:filters.action,entity_type:filters.entityType,entity_id:entity,created_at:date};
 const invalidRows=[
  {...row,action:'audit.other'},{...row,entity_type:'other'},{...row,entity_id:null},{...row,entity_id:id},
  {...row,created_at:'2026-12-10T23:59:59.999999Z'},{...row,created_at:filters.to},
  {...row,actor_kind:'unknown'},{...row,actor_kind:'user'},{...row,actor_id:id},
 ];
 it('accepts exact scope including inclusive start and matching uppercase UUID filter',async()=>{
  vi.stubGlobal('fetch',vi.fn(async()=>Response.json({items:[{...row,created_at:filters.from}],hasMore:false,nextCursor:null})));
  expect((await auditPage(filters,null)).items).toHaveLength(1);
 });
 it.each(invalidRows)('rejects an invalid or out-of-scope search row %#',async bad=>{
  vi.stubGlobal('fetch',vi.fn(async()=>Response.json({items:[bad],hasMore:false,nextCursor:null})));
  await expect(auditPage(filters,null)).rejects.toThrow('Invalid audit or notification response');
 });
 it.each(invalidRows)('rejects an invalid or out-of-scope export row %#',async bad=>{
  vi.stubGlobal('fetch',vi.fn(async()=>Response.json({exportId:id,exportedAt:date,count:1,items:[bad]})));
  await expect(auditExport(filters,'Synthetic review')).rejects.toThrow('Invalid audit or notification response');
 });
 it('accepts a matching user audit export and preserves microseconds',async()=>{
  vi.stubGlobal('fetch',vi.fn(async()=>Response.json({exportId:id,exportedAt:date,count:1,items:[{...row,actor_kind:'user',actor_id:id}]})));
  expect((await auditExport(filters,'Synthetic review')).items[0]?.created_at).toBe(date);
 });
 it('rejects a read row in an unread-only response and the cursor itself in a next page',async()=>{
  const read={id,created_at:date,delivered_at:date,read_at:date,kind:'generic'};
  const fetchMock=vi.fn(async()=>Response.json({items:[read],nextCursor:null,unreadCount:'0'}));
  vi.stubGlobal('fetch',fetchMock);
  await expect(notificationPage(true,null)).rejects.toThrow('Invalid audit or notification response');
  await expect(notificationPage(false,id)).rejects.toThrow('Invalid audit or notification response');
  expect((await notificationPage(false,null)).items).toHaveLength(1);
 });
});
