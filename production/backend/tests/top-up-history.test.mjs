import test from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {buildApp} from '../dist/app.js';

test('top-up history isolates authenticated owner; no initiation or payment posting',{skip:!process.env.DATABASE_URL},async()=>{
 const pool=new Pool({connectionString:process.env.DATABASE_URL});
 const runtime=process.env.RESTRICTED_ONBOARDING_DATABASE_URL?new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL}):pool;
 const cfg={databaseUrl:process.env.DATABASE_URL,issuer:'https://topup-ci.invalid/',audience:'ci',jwksUrl:'https://topup-ci.invalid/jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,runtime,async token=>({issuer:cfg.issuer,subject:token,email:token+'@example.invalid',emailVerified:true}));
 const call=(token,method,url,payload)=>app.inject({method,url,headers:{authorization:'Bearer '+token},...(payload?{payload}:{})});
 const first=crypto.randomUUID(),other=crypto.randomUUID();
 const path='/api/v1/me/wallet/top-ups';
 try{
  const register=async token=>{
   const result=await call(token,'POST','/api/v1/auth/register',{firstName:'Synthetic',displayName:'Top up'});
   assert.equal(result.statusCode,201,result.body);
   return result.json().partyId;
  };
  const p1=await register(first),p2=await register(other);
  const insert=async party=>(await pool.query("INSERT INTO payment_requests(party_id,provider_code,merchant_reference,amount_cents,status) VALUES($1,'synthetic-test',$2,12345,'review') RETURNING id",[party,crypto.randomUUID()])).rows[0].id;
  const own=await insert(p1), foreign=await insert(p2);
  const response=await call(first,'GET',path);
  assert.equal(response.statusCode,200,response.body);
  assert.equal(response.headers['cache-control'],'no-store');
  const data=response.json();
  assert.equal(data.initiationEnabled,false);
  assert.equal(data.unavailableReason,'payment_provider_not_configured');
  assert.deepEqual(data.items.map(x=>x.id),[own]);
  assert.equal(data.items[0].amount_cents,'12345');
  assert.equal(data.items[0].merchant_reference,undefined);
  assert.deepEqual((await call(other,'GET',path)).json().items.map(x=>x.id),[foreign]);
  assert.equal((await app.inject({url:path})).statusCode,401);
  assert.equal((await call(first,'POST',path,{amountCents:'100'})).statusCode,404);
  assert.equal((await pool.query("SELECT count(*)::int n FROM payment_transactions WHERE payment_request_id=ANY($1::uuid[])",[[own,foreign]])).rows[0].n,0);
  const privileges=await pool.query("SELECT has_table_privilege('shehnat_api_trade','public.payment_requests','INSERT,UPDATE,DELETE,TRUNCATE') AS writes,has_function_privilege('shehnat_api_trade','public.investor_top_up_history(uuid)','EXECUTE') AS reads");
  assert.deepEqual(privileges.rows[0],{writes:false,reads:true});
  await pool.query("INSERT INTO payment_requests(party_id,provider_code,merchant_reference,amount_cents,status) SELECT $1,'synthetic-test',uuidv7()::text,12345,'review' FROM generate_series(1,51)",[p1]);
  const firstPage=await call(first,'GET',path);
  assert.equal(firstPage.statusCode,200,firstPage.body);
  const page1=firstPage.json();
  assert.equal(page1.items.length,50);assert.equal(page1.hasMore,true);assert.equal(page1.nextCursor,page1.items.at(-1).id);
  const secondPage=await call(first,'GET',path+'?before='+page1.nextCursor);
  assert.equal(secondPage.statusCode,200,secondPage.body);
  const page2=secondPage.json();
  assert.equal(page2.items.length,2);assert.equal(page2.hasMore,false);assert.equal(page2.nextCursor,null);
  const ids=[...page1.items,...page2.items].map(x=>x.id);
  assert.equal(new Set(ids).size,52);assert.ok(ids.includes(own));assert.ok(!ids.includes(foreign));
  assert.equal((await call(first,'GET',path+'?before='+foreign)).statusCode,404);
  assert.equal((await call(first,'GET',path+'?before=invalid')).statusCode,400);
  const newPrivilege=await pool.query("SELECT has_function_privilege('shehnat_api_trade','public.investor_top_up_history_page(uuid,uuid)','EXECUTE') AS reads");
  assert.equal(newPrivilege.rows[0].reads,true);
 }finally{await app.close();if(runtime!==pool)await runtime.end();await pool.end();}
});
