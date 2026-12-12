import {afterEach,describe,expect,it,vi} from 'vitest';
import {ApiError,errorMessage,request,supportReport} from './client';
afterEach(()=>vi.unstubAllGlobals());
describe('support reporting',()=>{
 it('uses the server header even when a proxy returns a non-JSON body',async()=>{
  vi.stubGlobal('fetch',vi.fn(async()=>new Response('bad gateway',{status:502,headers:{'X-Request-ID':'req-proxy-42'}})));
  await expect(request('GET','/api/v1/staff/approvals')).rejects.toMatchObject({status:502,requestId:'req-proxy-42'});
 });
 it('does not expose arbitrary codes, response content or malformed references',()=>{
  const e=new ApiError(500,'private applicant name','private applicant name');
  expect(errorMessage(e)).toBe('The request failed.');
  expect(supportReport(e)).toBe('SHEHNAT Admin — HTTP 500; no server reference');
  expect(supportReport(new Error('secret bearer token'))).not.toContain('secret');
 });
 it('preserves a valid support reference and known error message',()=>{
  const e=new ApiError(409,'stale_version','req-42');
  expect(errorMessage(e)).toContain('Reference: req-42');
  expect(supportReport(e)).toBe('SHEHNAT Admin — HTTP 409; request ID: req-42');
 });
});
