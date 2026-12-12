import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';
const id='00000000-0000-4000-8000-000000000001';
const party='00000000-0000-4000-8000-000000000002';
const config={databaseUrl:'',issuer:'https://test.invalid/',audience:'test',jwksUrl:'https://test.invalid/jwks',port:8080,swagger:false};
const verify=async token=>({issuer:config.issuer,subject:token,emailVerified:true});
const actor={id:'user-1',account_type:'customer',party_id:party,permissions:['investment.create']};
function poolFor(responses,queries=[]){return {query:async(sql,args)=>{
  if(sql.includes('FROM users u LEFT JOIN parties'))return {rows:[actor],rowCount:1};
  queries.push({sql,args});const rows=responses.shift()??[];return {rows,rowCount:rows.length};
}};}
test('own portfolio binds identity, contains no PII, and is not cached',async()=>{
  const queries=[];const rows=[{id,name:'Trade',contributed_cents:'9007199254740993',refunded_cents:'0'}];
  const app=await buildApp(config,poolFor([rows],queries),verify);
  try{const r=await app.inject({url:'/api/v1/me/portfolio',headers:{authorization:'Bearer a'}});assert.equal(r.statusCode,200);assert.equal(r.headers['cache-control'],'no-store');assert.equal(r.json().items[0].contributed_cents,'9007199254740993');assert.equal(r.json().hasMore,false);assert.deepEqual(queries[0].args,[party,0,101]);assert.match(queries[0].sql,/c.party_id=\$1 AND c.source='investor'/);assert.doesNotMatch(queries[0].sql,/email|display_name|buyer_name|SELECT \*/i);}finally{await app.close();}
});
test('foreign portfolio detail is 404 and never reads journal references',async()=>{
  const queries=[];const app=await buildApp(config,poolFor([[]],queries),verify);
  try{const r=await app.inject({url:'/api/v1/me/portfolio/'+id,headers:{authorization:'Bearer a'}});assert.equal(r.statusCode,404);assert.equal(queries.length,1);assert.deepEqual(queries[0].args,[party,id]);}finally{await app.close();}
});
test('owned detail reads only the authenticated party contribution references',async()=>{
  const queries=[];const app=await buildApp(config,poolFor([[{id,name:'Trade',listing_version_id:id}],[{id:'c-1',amount_cents:'5000',ledger_transaction_id:'j-1'}]],queries),verify);
  try{const r=await app.inject({url:'/api/v1/me/portfolio/'+id,headers:{authorization:'Bearer a'}});assert.equal(r.statusCode,200);assert.deepEqual(queries[1].args,[party,id,0,101,id]);assert.match(queries[1].sql,/c.listing_version_id=\$5/);assert.equal(r.json().contributions[0].ledger_transaction_id,'j-1');assert.match(queries[1].sql,/c.party_id=\$1 AND c.listing_id=\$2/);}finally{await app.close();}
});
test('listing detail hides drafts and never returns an unavailable listing',async()=>{
  const queries=[];const app=await buildApp(config,poolFor([[]],queries),verify);
  try{const r=await app.inject({url:'/api/v1/listings/'+id,headers:{authorization:'Bearer a'}});assert.equal(r.statusCode,404);assert.deepEqual(queries[0].args,[id,party]);assert.match(queries[0].sql,/l.status='live'/);assert.match(queries[0].sql,/approved_version_id/);}finally{await app.close();}
});
test('authentication and UUID validation happen before investor reads',async()=>{
  const queries=[];const app=await buildApp(config,poolFor([],queries),verify);
  try{assert.equal((await app.inject('/api/v1/me/portfolio')).statusCode,401);assert.equal((await app.inject({url:'/api/v1/listings/not-a-uuid',headers:{authorization:'Bearer a'}})).statusCode,400);assert.equal(queries.length,0);}finally{await app.close();}
});
test('portfolio cap is visible rather than a silently incomplete account total',async()=>{
  const app=await buildApp(config,poolFor([Array.from({length:101},(_,i)=>({id:String(i)}))]),verify);
  try{const r=await app.inject({url:'/api/v1/me/portfolio',headers:{authorization:'Bearer a'}});assert.equal(r.json().items.length,100);assert.equal(r.json().hasMore,true);}finally{await app.close();}
});

test('discovery filters are bound and page size is capped',async()=>{
 const queries=[];const app=await buildApp(config,poolFor([[{eligible:1}],[{id,name:'Trade'},{id:'next'}]],queries),verify);
 try{const r=await app.inject({url:'/api/v1/listings?q=Trade&limit=1&offset=2&categoryId='+id,headers:{authorization:'Bearer a'}});assert.equal(r.statusCode,200,r.body);assert.equal(r.json().items.length,1);assert.equal(r.json().hasMore,true);assert.deepEqual(queries[1].args,['Trade',id,null,null,2,2]);assert.equal(r.headers['cache-control'],'no-store');assert.equal((await app.inject({url:'/api/v1/listings?limit=101',headers:{authorization:'Bearer a'}})).statusCode,400)}finally{await app.close()}
});
test('wallet filters remain party scoped',async()=>{
 const queries=[];const app=await buildApp(config,poolFor([[]],queries),verify);
 try{const r=await app.inject({url:'/api/v1/me/wallet/transactions?kind=listing_investor_funding&direction=debit',headers:{authorization:'Bearer a'}});assert.equal(r.statusCode,200,r.body);assert.deepEqual(queries[0].args,[party,null,51,'listing_investor_funding','debit'])}finally{await app.close()}
});

test('approved shareholder investor projection uses only anonymous disclosure fields',async()=>{
 const queries=[];const data={id,shareholder_listing:true,deposit_waived:true,stand_in_cents:'20000',stand_in_bps:2000,shareholder_share_bps:7500,reserve_share_bps:2500};
 const app=await buildApp(config,poolFor([[data]],queries),verify);
 try{const r=await app.inject({url:'/api/v1/listings/'+id,headers:{authorization:'Bearer a'}});
 assert.equal(r.statusCode,200,r.body);assert.deepEqual(r.json(),data);
 assert.deepEqual(queries[0].args,[id,party]);assert.match(queries[0].sql,/approved_shareholder_disclosure/);
 assert.doesNotMatch(queries[0].sql,/buyer_party_id|waiver_authorized_by|waiver_reason|manager_shareholder|SELECT\s+\*/i);
 }finally{await app.close()}
});

test('ambiguous historical portfolio versions fail closed before journal lookup',async()=>{
  const queries=[];
  const app=await buildApp(config,poolFor([[{id,listing_version_id:id},{id,listing_version_id:party}]],queries),verify);
  try{
    const response=await app.inject({url:'/api/v1/me/portfolio/'+id,headers:{authorization:'Bearer a'}});
    assert.equal(response.statusCode,409,response.body);
    assert.equal(response.json().code,'portfolio_version_conflict');
    assert.equal(queries.length,1);
    assert.equal(response.headers['cache-control'],'no-store');
  }finally{await app.close();}
});
