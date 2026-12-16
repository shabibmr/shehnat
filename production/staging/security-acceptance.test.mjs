import test from 'node:test';
import assert from 'node:assert/strict';
import {verifyPublicStaging,verifyTransportAndCsp} from './security-acceptance.mjs';
const headers={'content-type':'text/html','x-content-type-options':'nosniff','x-frame-options':'DENY','content-security-policy':"frame-ancestors 'none'; object-src 'none'; base-uri 'self'",'referrer-policy':'no-referrer','permissions-policy':'camera=(), microphone=(), geolocation=()'};
function fixture(url,opts){
 const p=new URL(url).pathname;
 if(p==='/')return new Response('<html></html>',{headers});
 if(p.startsWith('/health/'))return Response.json({status:'ok'});
 if(p==='/documentation/json')return new Response('<html></html>',{headers});
 return Response.json({code:opts.headers.Authorization?'invalid_token':'authentication_required'},{status:401});
}
test('public security acceptance passes expected staging responses',async()=>{
 const result=await verifyPublicStaging(fixture,()=>{});
 assert.equal(result.length,21);assert.ok(result.every(x=>x.passed));
});
test('missing headers, auth bypass, unhealthy backend and exposed docs fail acceptance',async()=>{
 for(const [path,response] of [
  ['/',()=>new Response('<html></html>',{headers:{'content-type':'text/html'}})],
  ['/api/v1/me',()=>Response.json({id:'unexpected'})],
  ['/health/ready',()=>Response.json({status:'error'},{status:503})],
  ['/api/v1/me/returns',()=>Response.json({items:[]})],
  ['/api/v1/listings/00000000-0000-4000-8000-000000000001/progress',()=>new Response('missing',{status:404})],
  ['/documentation/json',()=>Response.json({openapi:'3.0.0'})],
  ['/',()=>{throw Error('TLS error')}]
 ]){
  await assert.rejects(verifyPublicStaging((url,opts)=>new URL(url).pathname===path?response():fixture(url,opts),()=>{}),/acceptance failed/);
 }
});

test('transport gate checks HTTPS upgrade, HSTS and enforced CSP on both apps',async()=>{
 const strict="frame-ancestors 'none'; object-src 'none'; base-uri 'self'; default-src 'self'; script-src 'self'; connect-src 'self'";
 const mock=(url,options,patch={})=>{assert.equal(options.redirect,'manual');assert.equal(options.headers,undefined);return url.startsWith('http:')?new Response(null,{status:308,headers:{location:'https://staging.algoray.tech/',...patch.redirect}}):new Response('<html></html>',{headers:{'strict-transport-security':'max-age=31536000','content-security-policy':strict,...patch.headers}})};
 assert.match(await verifyTransportAndCsp(mock),/passed/);
 for(const patch of [{redirect:{location:'https://other.invalid/'}},{headers:{'strict-transport-security':'max-age=0'}},{headers:{'content-security-policy':headers['content-security-policy']}},{headers:{'content-security-policy':strict.replace("script-src 'self'","script-src *")}},{headers:{'content-security-policy':strict+"; script-src-elem 'unsafe-inline'"}}])await assert.rejects(verifyTransportAndCsp((url,o)=>mock(url,o,patch)));
});
