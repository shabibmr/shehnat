import assert from 'node:assert/strict';
import {pathToFileURL} from 'node:url';

export async function verifyInvestorHosting(fetcher=fetch, origin='https://staging.algoray.tech'){
 const request=path=>fetcher(origin+path,{redirect:'manual',cache:'no-store',signal:AbortSignal.timeout(15000)});
 const redirect=await request('/investor');
 assert.equal(redirect.status,308);
 assert.ok(redirect.headers.get('location'));
 assert.equal(new URL(redirect.headers.get('location'),origin).href,new URL('/investor/',origin).href);
 await redirect.body?.cancel();
 for(const path of ['/investor/','/investor/login','/investor/wallet','/investor/shipments/example/invest']){
  const r=await request(path);
  assert.equal(r.status,200);
  assert.match(r.headers.get('content-type')??'',/text\/html/i);
  assert.equal(r.headers.get('x-content-type-options'),'nosniff');
  assert.match(await r.text(),/<base href="\/investor\/">/);
 }
 const js=await request('/investor/flutter_bootstrap.js');
 assert.equal(js.status,200);
 assert.match(js.headers.get('content-type')??'',/javascript/i);
 await js.body?.cancel();
 const absent=await request('/investor/assets/nonexistent-ci-probe.js');
 assert.equal(absent.status,404);await absent.body?.cancel();
 const api=await request('/api/v1/auth/registration-eligibility');
 assert.equal(api.status,401);
 assert.equal((await api.json()).code,'authentication_required');
 console.log('Investor hosting, deep links, static assets and API isolation passed');
}
if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href){
 verifyInvestorHosting().catch(e=>{console.error(e.message);process.exitCode=1;});
}
