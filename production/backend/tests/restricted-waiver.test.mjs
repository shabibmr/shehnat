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
  const [categories,countries]=await Promise.all([
   call('GET','/api/v1/meta/categories',investor),call('GET','/api/v1/meta/countries',investor),
  ]);
  const names=[
   categories.json().items.find(row=>row.id===item.category_id).name,
   countries.json().items.find(row=>row.id===item.origin_country_id).name,
   countries.json().items.find(row=>row.id===item.destination_country_id).name,
  ];
  const filter={categoryId:item.category_id,originCountryId:item.origin_country_id,
   destinationCountryId:item.destination_country_id};
  for(const name of names){
   const query=new URLSearchParams({...filter,q:name.toUpperCase()});
   const match=await call('GET','/api/v1/listings?'+query,investor);
   assert.equal(match.statusCode,200,match.body);
   assert.ok(match.json().items.some(row=>row.id===item.id),name);
  }
  const noMatch=await call('GET','/api/v1/listings?'+new URLSearchParams({
   ...filter,destinationCountryId:crypto.randomUUID(),q:names[0],
  }),investor);
  assert.equal(noMatch.statusCode,200,noMatch.body);
  assert.deepEqual(noMatch.json(),{items:[],hasMore:false});

  const summary=await call('GET',listing+'/funding',manager);assert.equal(summary.statusCode,200,summary.body);assert.equal(summary.json().manager_deposit_cents,'0');assert.equal(summary.json().remaining_cents,'80000');assert.equal(summary.headers['cache-control'],'no-store');
  const staff=await call('GET','/api/v1/staff/listings/'+f.listing_id,checker);assert.equal(staff.statusCode,200,staff.body);assert.equal(staff.json().approvedShareholder.stand_in_funded,true);
  assert.equal((await call('GET','/api/v1/staff/listings/'+f.listing_id,investor)).statusCode,403);
  await setup.query("UPDATE parties SET status='suspended' WHERE user_id=$1",[f.other_user]);
  assert.equal((await call('GET',listing,outsider)).statusCode,404);
  assert.equal((await call('GET','/api/v1/listings?q=Synthetic%20funding',outsider)).statusCode,403);
  assert.equal((await call('GET',listing+'/funding',outsider)).statusCode,404);
  assert.equal((await setup.query('SELECT count(*)::int n FROM contributions WHERE listing_id=$1',[f.listing_id])).rows[0].n,1);
  assert.equal((await setup.query('SELECT balance_cents=$2::numeric-20000 ok FROM ledger_balances WHERE account_id=$1',[f.treasury_id,f.treasury_before])).rows[0].ok,true);
  // The same approved waiver disclosure must be bound to the new investor's
  // consent receipt, with no access to raw posting or direct receipt writes.
  await setup.query("INSERT INTO user_roles(user_id,role_id) SELECT $1,r.id FROM roles r JOIN role_permissions rp ON rp.role_id=r.id JOIN permissions pm ON pm.id=rp.permission_id WHERE r.is_active AND pm.code='investment.create' ON CONFLICT DO NOTHING",[f.investor_user]);
  const wallet=(await setup.query("SELECT a.id FROM ledger_accounts a JOIN parties p ON p.id=a.party_id WHERE p.user_id=$1 AND a.kind='wallet'",[f.investor_user])).rows[0].id;
  const clearing=(await setup.query("SELECT id FROM ledger_accounts WHERE code='external:clearing'")).rows[0].id;
  await setup.query("SELECT ledger_post('synthetic_test_credit',$1,$2::jsonb)",['review-test:'+crypto.randomUUID(),JSON.stringify([{account_id:clearing,amount_cents:'-30000'},{account_id:wallet,amount_cents:'30000'}])]);
  const path=listing+'/contributions',pinnedReview={listingVersionId:d.json().approved_version_id,ruleCode:d.json().financial_rule_code,ruleRevision:d.json().financial_rule_revision,riskAcknowledged:true};
  const key='review-'+crypto.randomUUID(),headers={'idempotency-key':key};
  const raw=await runtime.query("SELECT has_function_privilege(current_user,'public.fund_listing(uuid,uuid,text,bigint,text)','EXECUTE') raw,has_table_privilege(current_user,'public.investment_review_receipts','INSERT,UPDATE,DELETE,TRUNCATE') writes");
  assert.equal(raw.rows[0].raw,false);assert.equal(raw.rows[0].writes,false);
  const legacy=await call('POST',path,investor,{amountCents:'10000'},headers);
  assert.equal(legacy.statusCode,400,legacy.body);
  const staleReview=await call('POST',path,investor,{amountCents:'10000',review:{...pinnedReview,ruleRevision:pinnedReview.ruleRevision+1}},headers);
  assert.equal(staleReview.statusCode,409,staleReview.body);assert.equal(staleReview.json().code,'investment_review_changed');
  const beforeCount=(await setup.query('SELECT count(*)::int n FROM contributions WHERE listing_id=$1',[f.listing_id])).rows[0].n;
  assert.equal(beforeCount,1);
  const requests=await Promise.all([1,2].map(()=>call('POST',path,investor,{amountCents:'10000',review:pinnedReview},headers)));
  for(const response of requests)assert.equal(response.statusCode,200,response.body);
  const receipts=requests.map(x=>x.json());
  assert.equal(receipts[0].contributionId,receipts[1].contributionId);assert.equal(receipts[0].journalId,receipts[1].journalId);
  assert.deepEqual(receipts.map(x=>x.replayed).sort(),[false,true]);
  const saved=(await setup.query('SELECT review FROM investment_review_receipts WHERE contribution_id=$1',[receipts[0].contributionId])).rows[0].review;
  assert.deepEqual(saved.accepted,pinnedReview);assert.equal(saved.depositWaived,true);assert.equal(saved.standInCents,'20000');
  // Even the normal database owner cannot mutate a committed receipt through
  // ordinary DML; the restricted runtime additionally has no DML capability.
  for(const sql of [
   "UPDATE investment_review_receipts SET review='{}'::jsonb WHERE contribution_id=$1",
   "DELETE FROM investment_review_receipts WHERE contribution_id=$1"
  ]) await assert.rejects(setup.query(sql,[receipts[0].contributionId]),e=>e.code==='P0001'||e.code==='55000');
  await assert.rejects(setup.query('TRUNCATE investment_review_receipts'),e=>e.code==='P0001'||e.code==='55000');
  assert.deepEqual((await setup.query('SELECT review FROM investment_review_receipts WHERE contribution_id=$1',[receipts[0].contributionId])).rows[0].review,saved);

  const mismatch=await call('POST',path,investor,{amountCents:'10000',review:{...pinnedReview,ruleRevision:pinnedReview.ruleRevision+1}},headers);
  assert.equal(mismatch.statusCode,409,mismatch.body);assert.equal(mismatch.json().code,'idempotency_conflict');
  assert.equal((await call('POST',path,investor,{amountCents:'10000'},headers)).statusCode,409);
  assert.equal((await setup.query('SELECT count(*)::int n FROM contributions WHERE listing_id=$1',[f.listing_id])).rows[0].n,2);
  assert.equal((await setup.query('SELECT balance_cents::text b FROM ledger_balances WHERE account_id=$1',[wallet])).rows[0].b,'20000');
  // Wallet-limited race: both requests independently fit wallet and capacity,
  // and both fit capacity together, but only one can debit the wallet.
  const walletRace=await Promise.all([1,2].map(()=>call('POST',path,investor,{amountCents:'15000',review:pinnedReview},{'idempotency-key':crypto.randomUUID()})));
  assert.deepEqual(walletRace.map(r=>r.statusCode).sort(),[200,409],walletRace.map(r=>r.body).join('; '));
  const walletWinner=walletRace.find(r=>r.statusCode===200).json();
  assert.equal(walletWinner.replayed,false);
  assert.equal((await setup.query('SELECT balance_cents::text b FROM ledger_balances WHERE account_id=$1',[wallet])).rows[0].b,'5000');
  assert.deepEqual((await setup.query('SELECT review FROM investment_review_receipts WHERE contribution_id=$1',[walletWinner.contributionId])).rows[0].review.accepted,pinnedReview);
  assert.equal((await setup.query('SELECT count(*)::int n FROM contributions WHERE listing_id=$1',[f.listing_id])).rows[0].n,3);
  const winnerEntries=await setup.query("SELECT e.amount_cents::text amount,a.kind FROM ledger_entries e JOIN ledger_accounts a ON a.id=e.account_id WHERE e.transaction_id=$1 ORDER BY a.kind",[walletWinner.journalId]);
  assert.deepEqual(winnerEntries.rows,[{amount:'15000',kind:'escrow'},{amount:'-15000',kind:'wallet'}]);
  // Both competing amounts fit the original capacity and wallet separately;
  // only one fits the remaining capacity after the first commits.
  await setup.query("SELECT ledger_post('synthetic_test_credit',$1,$2::jsonb)",['capacity-test:'+crypto.randomUUID(),JSON.stringify([{account_id:clearing,amount_cents:'-135000'},{account_id:wallet,amount_cents:'135000'}])]);
  for(const invalid of ['0','-1','01','1.5','1e3','10000000000']){
   const response=await call('POST',path,investor,{amountCents:invalid,review:pinnedReview},{'idempotency-key':crypto.randomUUID()});
   assert.equal(response.statusCode,400,response.body);
  }
  const competing=await Promise.all([1,2].map(()=>call('POST',path,investor,{amountCents:'40000',review:pinnedReview},{'idempotency-key':crypto.randomUUID()})));
  assert.deepEqual(competing.map(r=>r.statusCode).sort(),[200,409],competing.map(r=>r.body).join('; '));
  const counted=await setup.query("SELECT count(*)::int n,sum(amount_cents)::text amount FROM contributions WHERE listing_id=$1",[f.listing_id]);
  assert.equal(counted.rows[0].n,4);assert.equal(counted.rows[0].amount,'85000');
  assert.equal((await setup.query('SELECT balance_cents::text b FROM ledger_balances WHERE account_id=$1',[wallet])).rows[0].b,'100000');
  const esc=(await setup.query("SELECT b.balance_cents::text b FROM ledger_accounts a JOIN ledger_balances b ON b.account_id=a.id WHERE a.listing_id=$1 AND a.kind='escrow'",[f.listing_id])).rows[0].b;
  assert.equal(esc,'85000');
  const reconciled=await setup.query("SELECT count(*)::int n FROM contributions c JOIN ledger_entries e ON e.transaction_id=c.ledger_transaction_id JOIN ledger_accounts a ON a.id=e.account_id WHERE c.listing_id=$1 AND a.listing_id=c.listing_id AND a.kind='escrow' AND e.amount_cents=c.amount_cents",[f.listing_id]);
  assert.equal(reconciled.rows[0].n,4);
  // Seed an owner-only historical contribution, as if posted before migration
  // 066. Runtime may recover this exact receipt but cannot create a new one.
  const legacyKey='legacy-'+crypto.randomUUID();
  const old=(await setup.query("SELECT public.fund_listing($1,$2,'investor',10000,$3) result",[f.listing_id,f.investor_user,legacyKey])).rows[0].result;
  const recovered=await call('POST',path,investor,{amountCents:'10000'},{'idempotency-key':legacyKey});
  assert.equal(recovered.statusCode,200,recovered.body);
  assert.equal(recovered.json().contributionId,old.contributionId);assert.equal(recovered.json().journalId,old.journalId);assert.equal(recovered.json().replayed,true);
  assert.equal((await call('POST',path,investor,{amountCents:'10000',review:pinnedReview},{'idempotency-key':legacyKey})).statusCode,409);
  assert.equal((await setup.query('SELECT count(*)::int n FROM investment_review_receipts WHERE contribution_id=$1',[old.contributionId])).rows[0].n,0);
  await setup.query("UPDATE system_settings SET value='false'::jsonb WHERE key='finance.internal_funding_enabled'");
  assert.equal((await call('POST',path,investor,{amountCents:'10000',review:pinnedReview},headers)).statusCode,503);
  assert.equal((await call('POST',path,investor,{amountCents:'10000'},{'idempotency-key':legacyKey})).statusCode,503);
  assert.equal((await setup.query('SELECT count(*)::int n FROM contributions WHERE listing_id=$1',[f.listing_id])).rows[0].n,5);


 }finally{
  try{await setup.query('ROLLBACK');await setup.query("UPDATE system_settings SET value='false'::jsonb WHERE key IN ('finance.shareholder_funding_enabled','finance.internal_funding_enabled','finance.treasury_funding_enabled'); DROP TABLE IF EXISTS restricted_waiver_fixture")}
  finally{setup.release();await app.close();await runtime.end();await owner.end()}
 }
});

test('restricted ordinary manager deposit: permission, exact amount, replay, gate and reconciliation',{skip:!url||!process.env.DATABASE_URL},async()=>{
 const owner=new Pool({connectionString:process.env.DATABASE_URL}),runtime=new Pool({connectionString:url});
 const setup=await owner.connect(),cfg={databaseUrl:url,issuer:'https://manager-deposit-ci.invalid/',audience:'ci',jwksUrl:'https://manager-deposit-ci.invalid/jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,runtime,async t=>({issuer:cfg.issuer,subject:t,email:t+'@example.invalid',emailVerified:true}));
 const call=(method,url,t,payload,headers={})=>app.inject({method,url,headers:{authorization:'Bearer '+t,...headers},...(payload?{payload}:{})});
 try{
  await assertRestrictedRuntime(runtime);
  await setup.query("SELECT set_config('shehnat.test_funding_fixture_mode','normal_manager',false)");
  await setup.query(await readFile(new URL('./fixtures/restricted-waiver.sql',import.meta.url),'utf8'));
  const f=(await setup.query('SELECT * FROM restricted_waiver_fixture')).rows[0];
  const manager=crypto.randomUUID(),checker=crypto.randomUUID(),investor=crypto.randomUUID();
  for(const [id,token] of [[f.manager_user,manager],[f.checker_id,checker],[f.investor_user,investor]])await setup.query('UPDATE users SET oidc_issuer=$1,oidc_subject=$2 WHERE id=$3',[cfg.issuer,token,id]);
  await setup.query("INSERT INTO user_roles(user_id,role_id) SELECT $1,r.id FROM roles r JOIN role_permissions rp ON rp.role_id=r.id JOIN permissions p ON p.id=rp.permission_id WHERE r.is_active AND p.code='listing.create' ON CONFLICT DO NOTHING",[f.manager_user]);
  await setup.query("INSERT INTO user_roles(user_id,role_id) SELECT $1,r.id FROM roles r JOIN role_permissions rp ON rp.role_id=r.id JOIN permissions p ON p.id=rp.permission_id WHERE r.is_active AND p.code='investment.create' ON CONFLICT DO NOTHING",[f.investor_user]);
  const approved=await call('POST','/api/v1/staff/listing-reviews/'+f.request_id+'/decision',checker,{version:1,action:'approve'});
  assert.equal(approved.statusCode,200,approved.body);assert.equal(approved.json().listingStatus,'approved');
  const wallet=(await setup.query("SELECT id FROM ledger_accounts WHERE party_id=$1 AND kind='wallet'",[f.manager_party])).rows[0].id;
  const clearing=(await setup.query("SELECT id FROM ledger_accounts WHERE code='external:clearing'")).rows[0].id;
  await setup.query("SELECT ledger_post('synthetic_test_credit',$1,$2::jsonb)",['manager-test:'+crypto.randomUUID(),JSON.stringify([{account_id:clearing,amount_cents:'-30000'},{account_id:wallet,amount_cents:'30000'}])]);
  const path='/api/v1/me/listings/'+f.listing_id+'/deposit',headers={'idempotency-key':crypto.randomUUID()};
  assert.equal((await call('POST',path,manager,{amountCents:'20000'},headers)).statusCode,503);
  await setup.query("UPDATE system_settings SET value='true'::jsonb WHERE key='finance.internal_funding_enabled'");
  // Customer IAM role includes both command permissions; the party role and
  // listing ownership guards still distinguish manager from investor.
  await assert.rejects(runtime.query('SELECT public.fund_manager_deposit($1,$2,20000,$3)',[f.listing_id,f.other_user,crypto.randomUUID()]),e=>e.code==='42501');
  const investorWallet=(await setup.query("SELECT a.id FROM ledger_accounts a JOIN parties p ON p.id=a.party_id WHERE p.user_id=$1 AND a.kind='wallet'",[f.investor_user])).rows[0].id;
  await setup.query("SELECT ledger_post('synthetic_test_credit',$1,$2::jsonb)",['foreign-deposit-test:'+crypto.randomUUID(),JSON.stringify([{account_id:clearing,amount_cents:'-30000'},{account_id:investorWallet,amount_cents:'30000'}])]);
  const foreign=await call('POST',path,investor,{amountCents:'20000'},{'idempotency-key':crypto.randomUUID()});
  assert.equal(foreign.statusCode,409,foreign.body);
  assert.equal((await setup.query('SELECT balance_cents::text b FROM ledger_balances WHERE account_id=$1',[investorWallet])).rows[0].b,'30000');
  assert.equal((await call('POST',path,manager,{amountCents:'19999'},headers)).statusCode,409);
  const deposit=await call('POST',path,manager,{amountCents:'20000'},headers);
  assert.equal(deposit.statusCode,200,deposit.body);assert.equal(deposit.json().replayed,false);
  const replay=await call('POST',path,manager,{amountCents:'20000'},headers);
  assert.equal(replay.statusCode,200,replay.body);assert.equal(replay.json().contributionId,deposit.json().contributionId);assert.equal(replay.json().journalId,deposit.json().journalId);assert.equal(replay.json().replayed,true);
  assert.equal((await call('POST',path,manager,{amountCents:'20000'},{'idempotency-key':crypto.randomUUID()})).statusCode,409);
  assert.equal((await call('POST',path,manager,{amountCents:'20001'},headers)).statusCode,409);
  assert.equal((await setup.query('SELECT status FROM listings WHERE id=$1',[f.listing_id])).rows[0].status,'live');
  assert.equal((await setup.query('SELECT count(*)::int n FROM contributions WHERE listing_id=$1',[f.listing_id])).rows[0].n,1);
  assert.equal((await setup.query('SELECT balance_cents::text b FROM ledger_balances WHERE account_id=$1',[wallet])).rows[0].b,'10000');
  assert.equal((await setup.query("SELECT b.balance_cents::text b FROM ledger_accounts a JOIN ledger_balances b ON b.account_id=a.id WHERE a.kind='escrow' AND a.listing_id=$1",[f.listing_id])).rows[0].b,'20000');
  assert.equal((await setup.query('SELECT count(*)::int n FROM investment_review_receipts WHERE contribution_id=$1',[deposit.json().contributionId])).rows[0].n,0);
  // Exercise the actual restricted read endpoints and posted refund commands
  // against the disposable CI database, not direct refund inserts.
  const listing='/api/v1/listings/'+f.listing_id;
  const terms=await call('GET',listing,investor);assert.equal(terms.statusCode,200,terms.body);
  const t=terms.json(),review={listingVersionId:t.approved_version_id,ruleCode:t.financial_rule_code,ruleRevision:t.financial_rule_revision,riskAcknowledged:true};
  const ids=[];
  for(let i=0;i<2;i++){
   const funded=await call('POST',listing+'/contributions',investor,{amountCents:'10000',review},{'idempotency-key':crypto.randomUUID()});
   assert.equal(funded.statusCode,200,funded.body);ids.push(funded.json().contributionId);
  }
  assert.notEqual(ids[0],ids[1]);
  const portfolio='/api/v1/me/portfolio',detail=portfolio+'/'+f.listing_id;
  const checkPortfolio=async refunded=>{
   const response=await call('GET',portfolio,investor);assert.equal(response.statusCode,200,response.body);assert.equal(response.headers['cache-control'],'no-store');
   const items=response.json().items.filter(x=>x.id===f.listing_id);assert.equal(items.length,1);
   const beyondPage=await call('GET',portfolio+'?limit=1&offset=1&snapshot='+response.json().snapshot,investor);
   assert.equal(beyondPage.statusCode,200,beyondPage.body);
   assert.deepEqual(beyondPage.json().items,[]);
   const summary=beyondPage.json().summary;
   assert.equal(summary.holdingCount,'1');
   assert.deepEqual(summary.statusCounts,refunded
    ? {live:'0',completed:'0',other:'1'}
    : {live:'1',completed:'0',other:'0'});
   const managerPortfolio=await call('GET',portfolio,manager);
   assert.equal(managerPortfolio.statusCode,200,managerPortfolio.body);
   assert.deepEqual(managerPortfolio.json().summary.statusCounts,{live:'0',completed:'0',other:'0'});
   assert.equal(items[0].contributed_cents,'20000');assert.equal(items[0].refunded_cents,refunded?'20000':'0');assert.equal(items[0].contribution_count,2);
   const d=await call('GET',detail,investor);assert.equal(d.statusCode,200,d.body);assert.equal(d.headers['cache-control'],'no-store');
   assert.equal(d.json().contributed_cents,'20000');assert.equal(d.json().refunded_cents,refunded?'20000':'0');assert.equal(d.json().contribution_count,2);
   assert.deepEqual(d.json().contributions.map(x=>x.id).sort(),ids.slice().sort());
   for(const c of d.json().contributions){assert.equal(c.amount_cents,'10000');assert.equal(c.refunded_cents,refunded?'10000':'0')}
   assert.equal((await call('GET',detail,manager)).statusCode,404);
  };
  await checkPortfolio(false);
  const beforeCancellationPortfolio=await call('GET',portfolio+'?limit=1',investor);
  assert.equal(beforeCancellationPortfolio.statusCode,200,beforeCancellationPortfolio.body);
  const priorPortfolio=beforeCancellationPortfolio.json();
  assert.match(priorPortfolio.snapshot,/^[0-9a-f]{64}$/);
  assert.equal(priorPortfolio.summary.contributedCents,'20000');
  assert.equal(priorPortfolio.summary.refundedCents,'0');
  // Positive restricted-runtime reads against the actual posted fixture.
  const progress=await call('GET',listing+'/progress',investor);
  assert.equal(progress.statusCode,200,progress.body);
  assert.equal(progress.headers['cache-control'],'no-store');
  assert.equal(progress.json().listingId,f.listing_id);
  assert.equal(progress.json().expectedCostCents,t.funding_target_cents);
  assert.equal(typeof progress.json().paidExpenseCents,'string');
  const first=await call('GET',detail+'?limit=1&offset=0',investor);
  assert.equal(first.statusCode,200,first.body);
  assert.match(first.json().snapshot,/^[0-9a-f]{64}$/);
  const second=await call('GET',detail+'?limit=1&offset=1&versionId='+f.version_id+'&snapshot='+first.json().snapshot,investor);
  const historical=await call('GET',listing+'/progress?versionId='+f.version_id,investor);
  assert.equal(historical.statusCode,200,historical.body);
  assert.equal(historical.json().listingVersionId,f.version_id);
  assert.equal(historical.json().listingId,f.listing_id);
  assert.equal((await call('GET',listing+'/progress?versionId='+f.version_id,manager)).statusCode,404);
  assert.equal((await call('GET',detail+'?versionId='+crypto.randomUUID(),investor)).statusCode,404);
  for(const page of [first,second]){assert.equal(page.statusCode,200,page.body);assert.equal(page.json().contributions.length,1);assert.equal(page.json().contributed_cents,'20000')}
  assert.equal(first.json().hasMore,true);assert.equal(second.json().hasMore,false);
  assert.deepEqual([first.json().contributions[0].id,second.json().contributions[0].id].sort(),ids.slice().sort());
  const walletRead=async(token,query)=>{const r=await call('GET','/api/v1/me/wallet/transactions?'+query,token);assert.equal(r.statusCode,200,r.body);assert.equal(r.headers['cache-control'],'no-store');return r.json()};
  const debit1=await walletRead(investor,'limit=1&direction=debit');
  assert.equal(debit1.items.length,1);assert.ok(debit1.nextCursor);
  const debit2=await walletRead(investor,'limit=1&direction=debit&before='+debit1.nextCursor);
  assert.equal(debit2.items.length,1);assert.equal(debit2.nextCursor,null);
  const debitRows=[...debit1.items,...debit2.items];
  const journals=(await setup.query('SELECT ledger_transaction_id FROM contributions WHERE id=ANY($1::uuid[])',[ids])).rows.map(x=>x.ledger_transaction_id).sort();
  assert.deepEqual(debitRows.map(x=>x.id).sort(),journals);
  for(const item of debitRows){assert.equal(item.amount_cents,'-10000');assert.equal(item.account_kind,'wallet')}
  const credit=await walletRead(investor,'kind=synthetic_test_credit&direction=credit');
  assert.deepEqual(credit.items.map(x=>x.amount_cents),['30000']);
  const other=await walletRead(manager,'direction=debit');
  assert.ok(other.items.every(x=>!journals.includes(x.id)));
  const period='from=2000-01-01&through=9999-12-31&direction=debit&limit=1';
  const slice=await walletRead(investor,period);
  assert.equal(slice.items.length,1);
  assert.equal(slice.summary.openingCents,'0');
  assert.equal(slice.summary.creditsCents,'30000');
  assert.equal(slice.summary.debitsCents,'20000');
  assert.equal(slice.summary.closingCents,'10000');
  assert.equal(slice.summary.journalCount,'3');
  const continuation=await walletRead(investor,period+'&before='+slice.nextCursor);
  assert.equal(continuation.summary.snapshot,slice.summary.snapshot);
  assert.equal(continuation.nextCursor,null);
  assert.notEqual(continuation.items[0].id,slice.items[0].id);
  assert.notEqual((await walletRead(manager,period)).summary.snapshot,slice.summary.snapshot);
  const walletBefore=await call('GET','/api/v1/me/wallet',investor);
  assert.equal(walletBefore.statusCode,200,walletBefore.body);
  assert.equal(walletBefore.json().walletBalanceCents,'10000');
  assert.equal(credit.items.reduce((n,x)=>n+BigInt(x.amount_cents),0n)+debitRows.reduce((n,x)=>n+BigInt(x.amount_cents),0n),BigInt(walletBefore.json().walletBalanceCents));
  // The effective funding command and listing lifecycle pin one approved version.
  assert.deepEqual((await setup.query('SELECT DISTINCT listing_version_id FROM contributions WHERE id=ANY($1::uuid[])',[ids])).rows.map(x=>x.listing_version_id),[f.version_id]);
  assert.equal(first.json().listing_version_id,f.version_id);
  assert.equal(second.json().listing_version_id,f.version_id);
  await assert.rejects(setup.query('UPDATE listings SET current_revision=current_revision+1 WHERE id=$1',[f.listing_id]),e=>e.code==='P0001');
  // Exercise a real draft allocation with the existing read role in a
  // disposable transaction. Roll back before cancellation: draft settlements
  // intentionally block the cancellation workflow. No guard is disabled.
  await setup.query('BEGIN');
  try {
    const settlement=(await setup.query('INSERT INTO settlements(listing_id,listing_version_id,created_by) VALUES($1,$2,$3) RETURNING id',[f.listing_id,f.version_id,f.maker_id])).rows[0].id;
    const revision=(await setup.query(`INSERT INTO settlement_versions(settlement_id,listing_id,revision,financial_rule_version_id,calculation_version,capital_cents,paid_cost_cents,received_sale_cents,gross_cents,fee_cents,net_cents,manager_share_cents,pool_cents,escrow_balance_cents,input_snapshot,input_hash,proposed_by)
      SELECT $1,$2,1,financial_rule_version_id,'synthetic-read-only',40000,100,0,-100,0,-100,0,-100,39900,'{}'::jsonb,repeat('a',64),$3 FROM listing_versions WHERE id=$4 RETURNING id`,[settlement,f.listing_id,f.maker_id,f.version_id])).rows[0].id;
    await setup.query('INSERT INTO settlement_allocations(settlement_version_id,listing_id,contribution_id,capital_cents,profit_loss_cents,payout_cents) VALUES($1,$2,$3,10000,-100,9900)',[revision,f.listing_id,ids[0]]);
    await setup.query('SAVEPOINT settlement_guard_check');
    await assert.rejects(setup.query("UPDATE settlements SET status='approved',approved_version_id=$1 WHERE id=$2",[revision,settlement]),e=>e.code==='P0001');
    await setup.query('ROLLBACK TO SAVEPOINT settlement_guard_check');
    await setup.query('SET LOCAL ROLE shehnat_api_trade');
    assert.equal((await setup.query('SELECT current_user AS role')).rows[0].role,'shehnat_api_trade');
    const projected=(await setup.query('SELECT public.investor_posted_returns($1,0,1) AS result',[f.investor_user])).rows[0].result;
    assert.deepEqual(projected,{items:[],hasMore:false});
  } finally {await setup.query('ROLLBACK')}
  const draftReturns=await call('GET','/api/v1/me/returns?limit=1&offset=0',investor);
  assert.equal(draftReturns.statusCode,200,draftReturns.body);
  assert.deepEqual(draftReturns.json().items,[]);assert.equal(draftReturns.json().hasMore,false);assert.match(draftReturns.json().snapshot,/^[0-9a-f]{64}$/);
  const version=(await setup.query('SELECT version FROM listings WHERE id=$1',[f.listing_id])).rows[0].version;
  const cancellation=async(actor,request,v,action)=>(await setup.query('SELECT public.cancellation_command($1,$2,$3,$4,$5,$6) result',[actor,f.listing_id,request,v,action,'synthetic refund read reconciliation'])).rows[0].result;
  const proposed=await cancellation(f.maker_id,null,version,'propose');
  const accepted=await cancellation(f.checker_id,proposed.id,proposed.version,'approve');
  await setup.query("UPDATE system_settings SET value='true'::jsonb WHERE key='finance.cancellation_refunds_enabled'");
  // A restricted HTTP read overlapping the disposable cancellation may see
  // either committed state, but not a mixture of rows, totals and fingerprint.
  const overlappingRead=call('GET',portfolio+'?limit=1',investor);
  const executed=await cancellation(f.checker_id,accepted.id,accepted.version,'execute');assert.equal(executed.status,'executed');
  const overlapping=await overlappingRead;
  assert.equal(overlapping.statusCode,200,overlapping.body);
  const concurrentPage=overlapping.json();
  assert.equal(concurrentPage.items.length,1);
  assert.equal(concurrentPage.summary.holdingCount,'1');
  assert.equal(concurrentPage.summary.contributedCents,'20000');
  assert.equal(concurrentPage.items[0].contributed_cents,'20000');
  assert.ok(['0','20000'].includes(concurrentPage.summary.refundedCents));
  assert.equal(concurrentPage.items[0].refunded_cents,concurrentPage.summary.refundedCents);
  const refundObserved=concurrentPage.summary.refundedCents==='20000';
  assert.deepEqual(concurrentPage.summary.statusCounts,refundObserved
    ? {live:'0',completed:'0',other:'1'}
    : {live:'1',completed:'0',other:'0'});
  if(!refundObserved)assert.equal(concurrentPage.snapshot,priorPortfolio.snapshot);
  else assert.notEqual(concurrentPage.snapshot,priorPortfolio.snapshot);
  const [stalePortfolio,freshPortfolio,foreignPortfolio]=await Promise.all([
    call('GET',portfolio+'?limit=1&offset=1&snapshot='+priorPortfolio.snapshot,investor),
    call('GET',portfolio+'?limit=1',investor),
    call('GET',portfolio+'?limit=1',manager),
  ]);
  assert.equal(stalePortfolio.statusCode,409,stalePortfolio.body);
  assert.equal(stalePortfolio.json().code,'financial_snapshot_changed');
  assert.equal(freshPortfolio.statusCode,200,freshPortfolio.body);
  assert.notEqual(freshPortfolio.json().snapshot,priorPortfolio.snapshot);
  assert.equal(freshPortfolio.json().summary.refundedCents,'20000');
  assert.equal(freshPortfolio.json().items[0].refunded_cents,'20000');
  assert.equal(foreignPortfolio.statusCode,200,foreignPortfolio.body);
  assert.deepEqual(foreignPortfolio.json().items,[]);
  assert.equal(foreignPortfolio.json().summary.holdingCount,'0');
  await checkPortfolio(true);
  const stale=await call('GET',detail+'?limit=1&offset=1&versionId='+f.version_id+'&snapshot='+first.json().snapshot,investor);
  assert.equal(stale.statusCode,409,stale.body);assert.equal(stale.json().code,'financial_snapshot_changed');
  await assert.rejects(setup.query('UPDATE listings SET current_revision=current_revision+1 WHERE id=$1',[f.listing_id]),e=>e.code==='P0001');
  assert.equal((await setup.query('SELECT balance_cents::text b FROM ledger_balances WHERE account_id=$1',[investorWallet])).rows[0].b,'30000');
  assert.equal((await setup.query("SELECT b.balance_cents::text b FROM ledger_balances b JOIN ledger_accounts a ON a.id=b.account_id WHERE a.kind='escrow' AND a.listing_id=$1",[f.listing_id])).rows[0].b,'0');
  assert.equal((await setup.query('SELECT count(*)::int n FROM contribution_refunds WHERE contribution_id=ANY($1::uuid[])',[ids])).rows[0].n,2);
 }finally{
  try{await setup.query('ROLLBACK');await setup.query("UPDATE system_settings SET value='false'::jsonb WHERE key IN ('finance.shareholder_funding_enabled','finance.internal_funding_enabled','finance.treasury_funding_enabled','finance.cancellation_refunds_enabled'); DROP TABLE IF EXISTS restricted_waiver_fixture");await setup.query("RESET shehnat.test_funding_fixture_mode")}
  finally{setup.release();await app.close();await runtime.end();await owner.end()}
 }
});
