import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';
const party='00000000-0000-4000-8000-000000000002';
const config={databaseUrl:'',issuer:'https://test.invalid/',audience:'test',jwksUrl:'https://test.invalid/jwks',port:8080,swagger:false};
const verify=async token=>({issuer:config.issuer,subject:token,emailVerified:true});
const actor={id:'user-1',account_type:'customer',party_id:party,permissions:['investment.create']};
const journal=n=>'00000000-0000-4000-8000-'+String(n).padStart(12,'0');
const summary=(over={})=>({openingCents:'100',creditsCents:'0',debitsCents:'0',closingCents:'100',withdrawalHoldCents:'0',complianceHoldCents:'0',journalCount:'0',asOf:'2026-03-31T10:00:00.123456+00:00',snapshot:'b'.repeat(64),...over});
function poolFor(responses,queries=[],transactions=[]){
 const query=async(sql,args)=>{
  if(sql.includes('FROM users u LEFT JOIN parties'))return {rows:[actor],rowCount:1};
  if(/^(BEGIN |COMMIT$|ROLLBACK$)/.test(sql)){transactions.push(sql);return {rows:[],rowCount:0};}
  queries.push({sql,args});const rows=responses.shift()??[];return {rows,rowCount:rows.length};
 };
 return {query,connect:async()=>({query,release(){}})};
}
const get=(app,q)=>app.inject({url:'/api/v1/me/wallet/statement?'+q,headers:{authorization:'Bearer a'}});
test('A07 wallet statement download pages one read-only snapshot and reconciles every journal',async()=>{
 const rows=Array.from({length:101},(_,i)=>({id:journal(500-i),kind:i===0?'=cmd':'top_up',posted_at:'2026-03-0'+(1+i%9)+'T05:00:00.5+00:00',amount_cents:i%2?'-3':'5',account_kind:'wallet'}));
 const credits=rows.filter(r=>!r.amount_cents.startsWith('-')).length*5,debits=rows.filter(r=>r.amount_cents.startsWith('-')).length*3;
 const s=summary({creditsCents:String(credits),debitsCents:String(debits),closingCents:String(100+credits-debits),journalCount:'101'});
 for(const format of ['csv','pdf']){
  const queries=[],transactions=[];
  const app=await buildApp(config,poolFor([[{provisioned:true,items:rows.slice(0,101),summary:s}],[{provisioned:true,items:rows.slice(100),summary:{...s,asOf:'2026-03-31T10:00:01Z'}}]],queries,transactions),verify);
  try{
   const r=await get(app,'from=2026-03-01&through=2026-03-31&format='+format);
   assert.equal(r.statusCode,200,r.body);
   assert.equal(r.headers['cache-control'],'no-store');
   assert.match(r.headers['x-statement-sha256'],/^[0-9a-f]{64}$/);
   assert.equal(r.headers['content-disposition'],`attachment; filename="wallet-statement-2026-03-01-2026-03-31.${format}"`);
   assert.deepEqual(transactions,['BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY','COMMIT']);
   assert.deepEqual(queries.map(q=>q.args),[[party,null,101,null,null,'2026-03-01','2026-03-31'],[party,journal(401),101,null,null,'2026-03-01','2026-03-31']]);
   if(format==='csv'){
    assert.match(r.headers['content-type'],/^text\/csv/);
    assert.ok(r.body.includes(`"journal_count",101`));
    assert.ok(r.body.includes(`"'=cmd"`),'formula cells stay neutralized');
    assert.equal(r.body.split('\r\n').filter(l=>l.startsWith('"00000000-')).length,101);
   }else{assert.equal(r.headers['content-type'],'application/pdf');assert.ok(r.rawPayload.subarray(0,8).toString()==='%PDF-1.4');}
  }finally{await app.close()}
 }
});
test('A07 wallet statement download fails closed on invalid input, oversize periods and unreconciled reads',async()=>{
 const queries=[];
 const app=await buildApp(config,poolFor([
  [{provisioned:true,items:[],summary:summary({journalCount:'5001'})}],
  [{provisioned:true,items:[],summary:summary({closingCents:'101'})}],
  [{provisioned:false,items:[],summary:summary()}],
  [{provisioned:true,items:[],summary:summary()}]
 ],queries),verify);
 try{
  for(const q of ['from=2026-03-01&through=2026-03-31','from=2026-03-01&through=2026-03-31&format=xlsx','from=2026-02-30&through=2026-03-31&format=csv',
   'from=2026-04-01&through=2026-03-31&format=csv','from=2026-03-01&through=2026-03-31&format=csv&partyId=x','from=0000-01-01&through=2026-03-31&format=csv']){
   assert.equal((await get(app,q)).statusCode,400,q);
  }
  assert.equal(queries.length,0);
  const big=await get(app,'from=2026-03-01&through=2026-03-31&format=csv');
  assert.equal(big.statusCode,422,big.body);assert.equal(big.json().code,'statement_too_large');
  const broken=await get(app,'from=2026-03-01&through=2026-03-31&format=pdf');
  assert.equal(broken.statusCode,503,broken.body);assert.equal(broken.json().code,'statement_unavailable');
  const missing=await get(app,'from=2026-03-01&through=2026-03-31&format=csv');
  assert.equal(missing.statusCode,409,missing.body);
  const empty=await get(app,'from=2026-03-01&through=2026-03-31&format=csv');
  assert.equal(empty.statusCode,200,empty.body);assert.ok(empty.body.includes('"closing_cents",100'));
  assert.equal((await app.inject({url:'/api/v1/me/wallet/statement?from=2026-03-01&through=2026-03-31&format=csv'})).statusCode,401);
 }finally{await app.close()}
});
