import test from 'node:test';
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {Pool} from 'pg';
import {buildApp} from '../dist/app.js';
import {assertRestrictedRuntime} from '../dist/db.js';
const url=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
test('restricted Shareholder waiver HTTP: gate, independent approval, atomic posting, privacy and replay',{skip:!url||!process.env.DATABASE_URL},async()=>{
 const owner=new Pool({connectionString:process.env.DATABASE_URL}),runtime=new Pool({connectionString:url});
 const setup=await owner.connect();
 const cfg={databaseUrl:url,issuer:'https://waiver-http-ci.invalid/',audience:'ci',jwksUrl:'https://waiver-http-ci.invalid/jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,runtime,async t=>({issuer:cfg.issuer,subject:t,email:t+'@example.invalid',emailVerified:true}));
 const call=(method,url,t,payload,headers={})=>app.inject({method,url,headers:{authorization:'Bearer '+t,...headers},...(payload?{payload}:{})});
 try{
  await assertRestrictedRuntime(runtime);
  await setup.query(await readFile(new URL('./fixtures/restricted-waiver.sql',import.meta.url),'utf8'));
  const f=(await setup.query('SELECT * FROM restricted_waiver_fixture')).rows[0];
  const maker=crypto.randomUUID(),checker=crypto.randomUUID(),investor=crypto.randomUUID(),manager=crypto.randomUUID(),outsider=crypto.randomUUID();
  for(const [id,token] of [[f.maker_id,maker],[f.checker_id,checker],[f.investor_user,investor],[f.manager_user,manager],[f.other_user,outsider]]) await setup.query('UPDATE users SET oidc_issuer=$1,oidc_subject=$2 WHERE id=$3',[cfg.issuer,token,id]);
  const review='/api/v1/staff/listing-reviews/'+f.request_id;
  const listing='/api/v1/listings/'+f.listing_id;
  const before=await call('GET',review+'/shareholder',checker);
  assert.equal(before.statusCode,200,before.body);assert.equal(before.json().financialExecutionEnabled,false);assert.equal(before.json().standInCents,'20000');
  assert.equal((await call('GET',review+'/shareholder',investor)).statusCode,403);
  assert.equal((await call('GET',listing,investor)).statusCode,404);
  const gated=await call('POST',review+'/decision',checker,{version:2,action:'approve'});assert.equal(gated.statusCode,422,gated.body);
  await setup.query("UPDATE system_settings SET value='true'::jsonb WHERE key IN ('finance.shareholder_funding_enabled','finance.internal_funding_enabled','finance.treasury_funding_enabled')");
  const self=await call('POST',review+'/decision',maker,{version:2,action:'approve'});assert.equal(self.statusCode,403,self.body);
  const approved=await call('POST',review+'/decision',checker,{version:2,action:'approve'});assert.equal(approved.statusCode,200,approved.body);assert.equal(approved.json().listingStatus,'live');
  const stale=await call('POST',review+'/decision',checker,{version:2,action:'approve'});assert.equal(stale.statusCode,409,stale.body);
  const d=await call('GET',listing,investor);assert.equal(d.statusCode,200,d.body);assert.equal(d.headers['cache-control'],'no-store');
  assert.equal(d.json().shareholder_listing,true);assert.equal(d.json().deposit_waived,true);assert.equal(d.json().stand_in_cents,'20000');assert.equal(d.json().raised_cents,'20000');assert.equal(d.json().remaining_cents,'80000');
  for(const id of [f.manager_party,f.manager_user,f.maker_id,f.checker_id])assert.ok(!d.body.includes(id),'private party leaked');
  for(const field of ['buyer_party_id','approved_by','waiver_authorized_by','waiver_reason','approval_request_id','manager_shareholder'])assert.ok(!(field in d.json()),field);
  const discovery=await call('GET','/api/v1/listings?q=Synthetic%20funding',investor);assert.equal(discovery.statusCode,200,discovery.body);
  const item=discovery.json().items.find(x=>x.id===f.listing_id);assert.ok(item);assert.equal(item.deposit_waived,true);assert.equal(item.stand_in_cents,'20000');
  for(const id of [f.manager_party,f.manager_user,f.maker_id,f.checker_id])assert.ok(!JSON.stringify(item).includes(id));
  const summary=await call('GET',listing+'/funding',manager);assert.equal(summary.statusCode,200,summary.body);assert.equal(summary.json().manager_deposit_cents,'0');assert.equal(summary.json().remaining_cents,'80000');assert.equal(summary.headers['cache-control'],'no-store');
  const staff=await call('GET','/api/v1/staff/listings/'+f.listing_id,checker);assert.equal(staff.statusCode,200,staff.body);assert.equal(staff.json().approvedShareholder.stand_in_funded,true);
  assert.equal((await call('GET','/api/v1/staff/listings/'+f.listing_id,investor)).statusCode,403);
  await setup.query("UPDATE parties SET status='suspended' WHERE user_id=$1",[f.other_user]);
  assert.equal((await call('GET',listing,outsider)).statusCode,404);
  assert.equal((await call('GET',listing+'/funding',outsider)).statusCode,404);
  assert.equal((await setup.query('SELECT count(*)::int n FROM contributions WHERE listing_id=$1',[f.listing_id])).rows[0].n,1);
  assert.equal((await setup.query('SELECT balance_cents=$2::numeric-20000 ok FROM ledger_balances WHERE account_id=$1',[f.treasury_id,f.treasury_before])).rows[0].ok,true);
 }finally{
  try{await setup.query('ROLLBACK');await setup.query("UPDATE system_settings SET value='false'::jsonb WHERE key IN ('finance.shareholder_funding_enabled','finance.internal_funding_enabled','finance.treasury_funding_enabled'); DROP TABLE IF EXISTS restricted_waiver_fixture")}
  finally{setup.release();await app.close();await runtime.end();await owner.end()}
 }
});
