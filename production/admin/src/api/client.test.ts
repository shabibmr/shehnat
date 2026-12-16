import {afterEach,describe,expect,it,vi} from 'vitest';
import {request,requestBlob,setTokenProvider,setUnauthorizedHandler,invalidateApiSession,captureApiSession} from './client';
afterEach(()=>{vi.unstubAllGlobals();setTokenProvider(async()=>null);setUnauthorizedHandler(()=>{});});
describe('authenticated API requests',()=>{
 it('reports 401 without replaying a mutation',async()=>{
  const unauthorized=vi.fn();
  const fetchMock=vi.fn(async()=>new Response(JSON.stringify({code:'invalid_token',requestId:'test'}),{status:401}));
  vi.stubGlobal('fetch',fetchMock);
  setTokenProvider(async()=> 'synthetic-token');
  setUnauthorizedHandler(unauthorized);
  await expect(request('POST','/api/v1/staff/test',{version:1})).rejects.toMatchObject({status:401,code:'invalid_token',requestId:'test'});
  expect(unauthorized).toHaveBeenCalledTimes(1);
  expect(fetchMock).toHaveBeenCalledTimes(1);
  expect(fetchMock).toHaveBeenCalledWith('/api/v1/staff/test',expect.objectContaining({headers:expect.objectContaining({Authorization:'Bearer synthetic-token'}),cache:'no-store',credentials:'omit'}));
 });
 it('does not send a request if token refresh fails',async()=>{
  const fetchMock=vi.fn();vi.stubGlobal('fetch',fetchMock);
  setTokenProvider(async()=>{throw new Error('offline');});
  await expect(request('GET','/api/v1/me')).rejects.toThrow('offline');
  expect(fetchMock).not.toHaveBeenCalled();
 });
 it('does not treat ordinary forbidden responses as session expiry',async()=>{
  const unauthorized=vi.fn();setUnauthorizedHandler(unauthorized);
  vi.stubGlobal('fetch',vi.fn(async()=>new Response(JSON.stringify({code:'forbidden'}),{status:403})));
  await expect(request('GET','/api/v1/staff/test')).rejects.toMatchObject({status:403,code:'forbidden'});
  expect(unauthorized).not.toHaveBeenCalled();
 });
 it('rejects an old session response after switching accounts',async()=>{
  let finish!:(r:Response)=>void;
  const fetchMock=vi.fn(()=>new Promise<Response>(resolve=>{finish=resolve}));
  vi.stubGlobal('fetch',fetchMock);
  const unauthorized=vi.fn();setUnauthorizedHandler(unauthorized);
  const pending=request('GET','/api/v1/me');
  await Promise.resolve();
  invalidateApiSession();
  finish(Response.json({code:'invalid_token'},{status:401}));
  await expect(pending).rejects.toMatchObject({code:'session_changed'});
  expect(unauthorized).not.toHaveBeenCalled();
 });
 it('treats inactive account as a session-wide denial',async()=>{
  const denied=vi.fn();setUnauthorizedHandler(denied);
  vi.stubGlobal('fetch',vi.fn(async()=>Response.json({code:'account_not_active'},{status:403})));
  await expect(request('GET','/api/v1/me')).rejects.toMatchObject({status:403});
  expect(denied).toHaveBeenCalledWith('account_not_active');
 });
});

it('sends only a validated idempotency key and preserves authentication',async()=>{const mock=vi.fn(async()=>Response.json({id:'synthetic'}));vi.stubGlobal('fetch',mock);setTokenProvider(async()=> 'synthetic-token');await request('POST','/api/v1/test',{version:1},'stable-key');expect(mock).toHaveBeenCalledWith('/api/v1/test',expect.objectContaining({headers:expect.objectContaining({Authorization:'Bearer synthetic-token','Idempotency-Key':'stable-key'})}));await expect(request('POST','/api/v1/test',{},'bad key')).rejects.toMatchObject({code:'invalid_idempotency_key'});expect(mock).toHaveBeenCalledTimes(1)});


describe('session isolation during response body consumption',()=>{
 it('discards JSON that arrives after the authenticated session changes',async()=>{
  let started!:()=>void,finish!:(value:unknown)=>void;
  const reading=new Promise<void>(resolve=>{started=resolve;});
  const body=new Promise<unknown>(resolve=>{finish=resolve;});
  const response=new Response(null,{status:200});
  vi.spyOn(response,'json').mockImplementation(()=>{started();return body;});
  vi.stubGlobal('fetch',vi.fn(async()=>response));
  const pending=request('GET','/api/v1/staff/notifications');
  await reading;
  invalidateApiSession();
  finish({items:[{id:'previous-staff'}]});
  await expect(pending).rejects.toMatchObject({status:401,code:'session_changed'});
 });
 it('discards a private evidence blob that finishes after sign-out',async()=>{
  let started!:()=>void,finish!:(value:Blob)=>void;
  const reading=new Promise<void>(resolve=>{started=resolve;});
  const body=new Promise<Blob>(resolve=>{finish=resolve;});
  const response=new Response(null,{status:200});
  vi.spyOn(response,'blob').mockImplementation(()=>{started();return body;});
  vi.stubGlobal('fetch',vi.fn(async()=>response));
  const pending=requestBlob('/api/v1/staff/kyc/synthetic/documents/synthetic');
  await reading;
  invalidateApiSession();
  finish(new Blob(['synthetic evidence'],{type:'application/pdf'}));
  await expect(pending).rejects.toMatchObject({status:401,code:'session_changed'});
 });
});


it('prevents a delayed local operation from beginning a request under a replacement session',async()=>{
 const fetchMock=vi.fn(async()=>Response.json({id:'synthetic'}));
 vi.stubGlobal('fetch',fetchMock);
 const ensureSession=captureApiSession();
 let finish!:()=>void;
 const localRead=new Promise<void>(resolve=>{finish=resolve;});
 const operation=(async()=>{await localRead;ensureSession();return request('POST','/api/v1/staff/synthetic');})();
 invalidateApiSession();
 finish();
 await expect(operation).rejects.toMatchObject({code:'session_changed'});
 expect(fetchMock).not.toHaveBeenCalled();
 expect(()=>captureApiSession()()).not.toThrow();
});
