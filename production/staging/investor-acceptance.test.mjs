import test from 'node:test';
import assert from 'node:assert/strict';
import {verifyInvestorHosting} from './investor-acceptance.mjs';
const html=()=>new Response('<html><base href="/investor/"></html>',{headers:{'content-type':'text/html','x-content-type-options':'nosniff'}});
function fixture(url){
 const p=new URL(url).pathname;
 if(p==='/investor')return new Response(null,{status:308,headers:{location:'/investor/'}});
 if(p==='/investor/flutter_bootstrap.js')return new Response('/* js */',{headers:{'content-type':'application/javascript'}});
 if(p.includes('nonexistent'))return new Response(null,{status:404});
 if(p.startsWith('/api/'))return Response.json({code:'authentication_required'},{status:401});
 return html();
}
test('acceptance checks investor routes and API separation',async()=>verifyInvestorHosting(fixture));
test('wrong base, broken deep link, missing asset fallback or API bypass fails',async()=>{
 for(const [path,response] of [
  ['/investor/',()=>new Response('<html><base href="/"></html>',{headers:{'content-type':'text/html','x-content-type-options':'nosniff'}})],
  ['/investor/wallet',()=>new Response(null,{status:404})],
  ['/investor/assets/nonexistent-ci-probe.js',html],
  ['/api/v1/auth/registration-eligibility',html],
  ['/investor/flutter_bootstrap.js',html]
 ])await assert.rejects(verifyInvestorHosting(url=>new URL(url).pathname===path?response():fixture(url)));
});

test('investor redirect cannot leave the staging origin or carry query data',async()=>{
 for(const location of ['https://other.invalid/investor/','http://staging.algoray.tech/investor/','/investor/?unexpected=1','/investor/#unexpected'])await assert.rejects(verifyInvestorHosting(url=>new URL(url).pathname==='/investor'?new Response(null,{status:308,headers:{location}}):fixture(url)));
});
