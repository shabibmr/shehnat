import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';
const id='00000000-0000-4000-8000-000000000001';
const party='00000000-0000-4000-8000-000000000002';
const config={databaseUrl:'',issuer:'https://test.invalid/',audience:'test',jwksUrl:'https://test.invalid/jwks',port:8080,swagger:false};
const verify=async token=>({issuer:config.issuer,subject:token,emailVerified:true});
const actor={id:'user-1',account_type:'customer',party_id:party,permissions:['investment.create']};
const fingerprint='a'.repeat(64);
const holding=(n=1,overrides={})=>({id:'00000000-0000-4000-8000-'+String(n).padStart(12,'0'),listing_version_id:id,status:'live',name:'Trade',contributed_cents:'1',refunded_cents:'0',...overrides});
const projectedPage=(items,summary={contributedCents:String(items.length),refundedCents:'0',holdingCount:String(items.length),statusCounts:{live:String(items.length),completed:'0',other:'0'}})=>[{items,summary,snapshot:fingerprint}];
const contribution=(n=1,overrides={})=>({id:'10000000-0000-4000-8000-'+String(n).padStart(12,'0'),ledger_transaction_id:party,amount_cents:'5000',refunded_cents:'0',created_at:'2026-12-14T05:00:00Z',...overrides});
const detailHolding=(version=id,overrides={})=>({id,listing_version_id:version,name:'Trade',contributed_cents:'5000',refunded_cents:'0',contribution_count:1,...overrides});
function poolFor(responses,queries=[],transactions=[]){
 const query=async(sql,args)=>{
  if(sql.includes('FROM users u LEFT JOIN parties'))return {rows:[actor],rowCount:1};
  if(/^(BEGIN |COMMIT$|ROLLBACK$)/.test(sql)){transactions.push(sql);return {rows:[],rowCount:0};}
  queries.push({sql,args});const rows=responses.shift()??[];return {rows,rowCount:rows.length};
 };
 return {query,connect:async()=>({query,release(){}})};
}
test('own portfolio binds identity, contains no PII, and is not cached',async()=>{
  const queries=[];const rows=[holding(1,{contributed_cents:'9007199254740993'})];
  const app=await buildApp(config,poolFor([projectedPage(rows,{contributedCents:'9007199254740993',refundedCents:'0',holdingCount:'1',statusCounts:{live:'1',completed:'0',other:'0'}})],queries),verify);
  try{const r=await app.inject({url:'/api/v1/me/portfolio',headers:{authorization:'Bearer a'}});assert.equal(r.statusCode,200);assert.equal(r.headers['cache-control'],'no-store');assert.equal(r.json().items[0].contributed_cents,'9007199254740993');assert.equal(r.json().hasMore,false);assert.equal(r.json().summary.contributedCents,'9007199254740993');assert.equal(r.json().snapshot,fingerprint);assert.deepEqual(queries[0].args,[party,0,101]);assert.match(queries[0].sql,/c.party_id=\$1 AND c.source='investor'/);assert.doesNotMatch(queries[0].sql,/email|display_name|buyer_name|SELECT \*/i);}finally{await app.close();}
});
test('foreign portfolio detail is 404 and never reads journal references',async()=>{
  const queries=[];const app=await buildApp(config,poolFor([[]],queries),verify);
  try{const r=await app.inject({url:'/api/v1/me/portfolio/'+id,headers:{authorization:'Bearer a'}});assert.equal(r.statusCode,404);assert.equal(queries.length,1);assert.deepEqual(queries[0].args,[party,id]);}finally{await app.close();}
});
test('owned detail reads only the authenticated party contribution references',async()=>{
  const queries=[];const app=await buildApp(config,poolFor([[detailHolding()],[{items:[contribution()],snapshot:fingerprint}]],queries),verify);
  try{const r=await app.inject({url:'/api/v1/me/portfolio/'+id,headers:{authorization:'Bearer a'}});assert.equal(r.statusCode,200);assert.deepEqual(queries[1].args,[party,id,0,101,id]);assert.match(queries[1].sql,/c.listing_version_id=\$5/);assert.equal(r.json().contributions[0].ledger_transaction_id,party);assert.match(queries[1].sql,/c.party_id=\$1 AND c.listing_id=\$2/);}finally{await app.close();}
});
test('listing detail hides drafts and never returns an unavailable listing',async()=>{
  const queries=[];const app=await buildApp(config,poolFor([[{result:{}}],[]],queries),verify);
  try{const r=await app.inject({url:'/api/v1/listings/'+id,headers:{authorization:'Bearer a'}});assert.equal(r.statusCode,404);assert.match(queries[0].sql,/investor_listing_progress/);assert.deepEqual(queries[0].args,['user-1',id]);assert.deepEqual(queries[1].args,[id,party]);assert.match(queries[1].sql,/l.status='live'/);assert.match(queries[1].sql,/approved_version_id/);}finally{await app.close();}
});
test('listing detail stops at the restricted access check',async()=>{
  const queries=[];const app=await buildApp(config,poolFor([[]],queries),verify);
  try{const r=await app.inject({url:'/api/v1/listings/'+id,headers:{authorization:'Bearer a'}});assert.equal(r.statusCode,404);assert.equal(queries.length,1);}finally{await app.close();}
});
test('authentication and UUID validation happen before investor reads',async()=>{
  const queries=[];const app=await buildApp(config,poolFor([],queries),verify);
  try{assert.equal((await app.inject('/api/v1/me/portfolio')).statusCode,401);assert.equal((await app.inject({url:'/api/v1/listings/not-a-uuid',headers:{authorization:'Bearer a'}})).statusCode,400);assert.equal(queries.length,0);}finally{await app.close();}
});
test('portfolio cap is visible rather than a silently incomplete account total',async()=>{
  const app=await buildApp(config,poolFor([projectedPage(Array.from({length:101},(_,i)=>holding(i+1)))]),verify);
  try{const r=await app.inject({url:'/api/v1/me/portfolio',headers:{authorization:'Bearer a'}});assert.equal(r.json().items.length,100);assert.equal(r.json().hasMore,true);}finally{await app.close();}
});

test('discovery filters are bound and page size is capped',async()=>{
 const queries=[];const app=await buildApp(config,poolFor([[{eligible:1}],[{id,name:'Trade'},{id:'next'}]],queries),verify);
 try{const r=await app.inject({url:'/api/v1/listings?q=Trade&limit=1&offset=2&categoryId='+id,headers:{authorization:'Bearer a'}});assert.equal(r.statusCode,200,r.body);assert.equal(r.json().items.length,1);assert.equal(r.json().hasMore,true);assert.deepEqual(queries[1].args,['Trade',id,null,null,2,2]);assert.equal(r.headers['cache-control'],'no-store');assert.equal((await app.inject({url:'/api/v1/listings?limit=101',headers:{authorization:'Bearer a'}})).statusCode,400)}finally{await app.close()}
});
test('wallet filters remain party scoped',async()=>{
 const queries=[];const app=await buildApp(config,poolFor([[]],queries),verify);
 try{const r=await app.inject({url:'/api/v1/me/wallet/transactions?kind=listing_investor_funding&direction=debit',headers:{authorization:'Bearer a'}});assert.equal(r.statusCode,200,r.body);assert.deepEqual(queries[0].args,[party,null,51,'listing_investor_funding','debit',null,null]);assert.match(queries[0].sql,/sum\(e\.amount_cents\)::text/);assert.match(queries[0].sql,/GROUP BY t\.id/);assert.match(queries[0].sql,/HAVING .*sum\(e\.amount_cents\)>0/)}finally{await app.close()}
});

test('approved shareholder investor projection uses only anonymous disclosure fields',async()=>{
 const queries=[];const data={id,shareholder_listing:true,deposit_waived:true,stand_in_cents:'20000',stand_in_bps:2000,shareholder_share_bps:7500,reserve_share_bps:2500};
 const app=await buildApp(config,poolFor([[{result:{}}],[data]],queries),verify);
 try{const r=await app.inject({url:'/api/v1/listings/'+id,headers:{authorization:'Bearer a'}});
 assert.equal(r.statusCode,200,r.body);assert.deepEqual(r.json(),data);
 assert.deepEqual(queries[1].args,[id,party]);assert.match(queries[1].sql,/approved_shareholder_disclosure/);
 assert.doesNotMatch(queries[1].sql,/buyer_party_id|waiver_authorized_by|waiver_reason|manager_shareholder|SELECT\s+\*/i);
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

test('selected historical holding uses owned version and one read-only repeatable snapshot',async()=>{
 const queries=[],transactions=[];
 const app=await buildApp(config,poolFor([[detailHolding(party)],[{items:[contribution()],snapshot:fingerprint}]],queries,transactions),verify);
 try{
  const response=await app.inject({url:'/api/v1/me/portfolio/'+id+'?versionId='+party,headers:{authorization:'Bearer a'}});
  assert.equal(response.statusCode,200,response.body);
  assert.deepEqual(queries[0].args,[party,id,party]);
  assert.match(queries[0].sql,/AND v.id=\$3/);
  assert.deepEqual(queries[1].args,[party,id,0,101,party]);
  assert.match(response.json().snapshot,/^[0-9a-f]{64}$/);
  assert.deepEqual(transactions,['BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY','COMMIT']);
 }finally{await app.close()}
});
test('changed portfolio fingerprint fails closed before returning another page',async()=>{
 const app=await buildApp(config,poolFor([projectedPage([])]),verify);
 try{
  const response=await app.inject({url:'/api/v1/me/portfolio?offset=1&snapshot='+'b'.repeat(64),headers:{authorization:'Bearer a'}});
  assert.equal(response.statusCode,409,response.body);assert.equal(response.json().code,'financial_snapshot_changed');
 }finally{await app.close()}
});

test('wallet statement rejects incomplete, reversed and invalid UTC dates before reading entries',async()=>{
 const queries=[];
 const app=await buildApp(config,poolFor([[{provisioned:true,items:[],summary:{
   openingCents:'0',creditsCents:'0',debitsCents:'0',closingCents:'0',journalCount:'0',
   withdrawalHoldCents:'0',complianceHoldCents:'0',snapshot:fingerprint,asOf:'2024-03-01T00:00:00Z'
 }}]],queries),verify);
 const read=q=>app.inject({url:'/api/v1/me/wallet/transactions?'+q,headers:{authorization:'Bearer a'}});
 try{
  for(const q of ['from=2026-01-01','through=2026-01-01','from=2026-02-29&through=2026-03-01','from=2026-03-02&through=2026-03-01']){
   assert.equal((await read(q)).statusCode,400,q);
  }
  assert.equal(queries.length,0);
  const result=await read('from=2024-02-29&through=2024-02-29&direction=credit');
  assert.equal(result.statusCode,200,result.body);
  assert.equal(result.json().summary.from,'2024-02-29');
  assert.deepEqual(queries[0].args,[party,null,51,null,'credit','2024-02-29','2024-02-29']);
 }finally{await app.close()}
});

import {validatePortfolioPage} from '../dist/investor-read.js';
test('portfolio validates authoritative full-account totals and pagination without narrowing numeric sums',()=>{
 const rows=[holding(1,{contributed_cents:'9223372036854775808'}),holding(2,{status:'completed',contributed_cents:'7',refunded_cents:'2'})];
 const summary={contributedCents:'9223372036854775815',refundedCents:'2',holdingCount:'2',statusCounts:{live:'1',completed:'1',other:'0'}};
 const raw=projectedPage(rows,summary)[0];
 assert.deepEqual(validatePortfolioPage(raw,1,0),{items:[rows[0]],hasMore:true,summary,snapshot:fingerprint});
 assert.deepEqual(validatePortfolioPage({...raw,items:[rows[1]]},1,1),{items:[rows[1]],hasMore:false,summary,snapshot:fingerprint});
 assert.equal(validatePortfolioPage({...raw,items:[]},1,2).hasMore,false);
 assert.equal(validatePortfolioPage(raw,2,0).hasMore,false);
 for(const bad of [{...raw,snapshot:'bad'},{...raw,items:[rows[0]]},{...raw,items:[rows[0],rows[0]]},
  {...raw,summary:{...summary,contributedCents:'9223372036854775816'}},
  {...raw,summary:{...summary,refundedCents:'3'}},
  {...raw,summary:{...summary,statusCounts:{live:'2',completed:'0',other:'0'}}},
  {...raw,summary:{...summary,holdingCount:'02'}},
  {...raw,summary:{...summary,refundedCents:2}},
  {...raw,items:[{...rows[0],refunded_cents:'9223372036854775809'},rows[1]]}])
  assert.throws(()=>validatePortfolioPage(bad,2,0),/invalid portfolio projection/);
});
test('portfolio HTTP rejects inconsistent producer data before disclosure',async()=>{
 const raw=projectedPage([holding(1)])[0];
 const app=await buildApp(config,poolFor([[{...raw,summary:{...raw.summary,holdingCount:'2'}}]]),verify);
 try{
  const r=await app.inject({url:'/api/v1/me/portfolio',headers:{authorization:'Bearer a'}});
  assert.equal(r.statusCode,500,r.body);assert.equal(r.headers['cache-control'],'no-store');
  assert.doesNotMatch(r.body,/contributedCents|holdingCount/);
 }finally{await app.close()}
});

import {validatePortfolioHolding,validatePortfolioContributions} from '../dist/investor-read.js';
test('historical portfolio detail reconciles exact contribution values and bounded pages',()=>{
 const h=detailHolding(party,{contribution_count:2,contributed_cents:'9007199254745993',refunded_cents:'2'});
 const rows=[contribution(1,{amount_cents:'9007199254740993',refunded_cents:'2'}),contribution(2)];
 const raw={items:rows,snapshot:fingerprint};
 assert.deepEqual(validatePortfolioHolding(h,id,party),h);
 assert.throws(()=>validatePortfolioHolding(h,id,id),/invalid portfolio detail projection/);
 assert.deepEqual(validatePortfolioContributions(h,raw,1,0),{items:[rows[0]],hasMore:true,snapshot:fingerprint});
 assert.deepEqual(validatePortfolioContributions(h,{items:[rows[1]],snapshot:fingerprint},1,1),{items:[rows[1]],hasMore:false,snapshot:fingerprint});
 assert.deepEqual(validatePortfolioContributions(h,{items:[],snapshot:fingerprint},1,2),{items:[],hasMore:false,snapshot:fingerprint});
 for(const bad of [{...raw,snapshot:'bad'},{...raw,items:[rows[0]]},{...raw,items:[rows[0],rows[0]]},
  {...raw,items:[{...rows[0],ledger_transaction_id:'bad'},rows[1]]},
  {...raw,items:[{...rows[0],refunded_cents:'9007199254740994'},rows[1]]},
  {...raw,items:[{...rows[0],amount_cents:'9007199254740992'},rows[1]]}])
  assert.throws(()=>validatePortfolioContributions(h,bad,2,0),/invalid portfolio detail projection/);
});
test('historical detail rejects wrong holding identity before querying contributions and rolls back',async()=>{
 const queries=[],transactions=[];
 const app=await buildApp(config,poolFor([[detailHolding(party)]],queries,transactions),verify);
 try{
  const r=await app.inject({url:'/api/v1/me/portfolio/'+id+'?versionId='+id,headers:{authorization:'Bearer a'}});
  assert.equal(r.statusCode,500,r.body);assert.equal(r.headers['cache-control'],'no-store');
  assert.equal(queries.length,1);assert.deepEqual(transactions,['BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY','ROLLBACK']);
 }finally{await app.close()}
});
test('historical detail rejects invalid producer fingerprint before hashing or disclosure',async()=>{
 const app=await buildApp(config,poolFor([[detailHolding()],[{items:[contribution()],snapshot:'bad'}]]),verify);
 try{
  const r=await app.inject({url:'/api/v1/me/portfolio/'+id,headers:{authorization:'Bearer a'}});
  assert.equal(r.statusCode,500,r.body);assert.equal(r.headers['cache-control'],'no-store');assert.doesNotMatch(r.body,/ledger_transaction_id/);
 }finally{await app.close()}
});
