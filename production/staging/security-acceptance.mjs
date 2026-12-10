import assert from 'node:assert/strict';
import {pathToFileURL} from 'node:url';

const origin='https://staging.algoray.tech';
export async function verifyPublicStaging(fetcher=fetch, report=console.log) {
 const request=(path,headers={})=>fetcher(origin+path,{headers,redirect:'manual',cache:'no-store',signal:AbortSignal.timeout(15000)});
 const checks=[];
 const check=async(name,fn)=>{try{await fn();checks.push({name,passed:true});report('PASS '+name)}catch{checks.push({name,passed:false});report('FAIL '+name)}};
 await check('HTTPS Admin page and baseline security headers',async()=>{
  const r=await request('/');
  assert.equal(r.status,200);
  assert.match(r.headers.get('content-type')??'',/text\/html/i);
  assert.equal(r.headers.get('x-content-type-options')?.toLowerCase(),'nosniff');
  assert.equal(r.headers.get('x-frame-options')?.toUpperCase(),'DENY');
  const csp=r.headers.get('content-security-policy')??'';
  for(const directive of ["frame-ancestors 'none'","object-src 'none'","base-uri 'self'"])assert.ok(csp.split(';').some(x=>x.trim()===directive));
  assert.equal(r.headers.get('referrer-policy'),'no-referrer');
  const policy=r.headers.get('permissions-policy')??'';
  for(const directive of ['camera=()','microphone=()','geolocation=()'])assert.ok(policy.split(',').some(x=>x.trim()===directive));
  await r.body?.cancel();
 });
 for(const path of ['/health/live','/health/ready'])await check(path,async()=>{
  const r=await request(path);assert.equal(r.status,200);assert.equal((await r.json()).status,'ok');
 });
 for(const [path,headers,code] of [
  ['/api/v1/me',{},'authentication_required'],
  ['/api/v1/me',{Authorization:'Bearer synthetic-invalid-token'},'invalid_token'],
  ['/api/v1/staff/approvals',{},'authentication_required'],
  ['/api/v1/staff/settings',{},'authentication_required'],
  ['/api/v1/me/kyc/profile',{},'authentication_required'],
  ['/api/v1/me/kyc/legal-documents',{},'authentication_required'],
  ['/api/v1/me/listings/00000000-0000-4000-8000-000000000001/lifecycle',{},'authentication_required'],
  ['/api/v1/listings',{},'authentication_required'],
  ['/api/v1/listings/00000000-0000-4000-8000-000000000001/progress',{},'authentication_required'],
  ['/api/v1/me/portfolio',{},'authentication_required'],
  ['/api/v1/me/returns',{},'authentication_required'],
  ['/api/v1/me/wallet',{},'authentication_required'],
  ['/api/v1/me/wallet/transactions?limit=10',{},'authentication_required'],
  ['/api/v1/staff/approvals/00000000-0000-4000-8000-000000000001/reviewers',{},'authentication_required'],
  ['/api/v1/staff/approvals/00000000-0000-4000-8000-000000000001/history',{},'authentication_required'],
  ['/api/v1/staff/master-data/product-categories',{},'authentication_required'],
  ['/api/v1/staff/listings/00000000-0000-4000-8000-000000000001/funding-reconciliation',{},'authentication_required']
 ])await check(path+' '+code,async()=>{
  const r=await request(path,headers);assert.equal(r.status,401);assert.equal((await r.json()).code,code);
 });
 await check('Swagger JSON not exposed',async()=>{
  const r=await request('/documentation/json');
  assert.ok([200,403,404].includes(r.status));
  // SPA fallback is allowed, but a JSON OpenAPI response is not.
  if(r.status===200)assert.match(r.headers.get('content-type')??'',/text\/html/i);
  await r.body?.cancel();
 });
 if(checks.some(c=>!c.passed))throw Error('Public staging acceptance failed');
 return checks;
}
if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href){
 verifyPublicStaging().catch(e=>{console.error(e.message);process.exitCode=1;});
}
