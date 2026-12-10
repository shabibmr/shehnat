import {afterEach,describe,expect,it,vi} from 'vitest';
import {request,setTokenProvider,setUnauthorizedHandler} from './client';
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
});
