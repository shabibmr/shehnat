import test from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';import {buildApp} from '../dist/app.js';import {planTotals} from '../dist/listings.js';
const shipment={name:'Container 1',startDays:0,goodsCostCents:'100000',saleCents:'150000',items:[{description:'Goods',quantity:'1',unit:'lot'}],steps:Array.from({length:5},(_,i)=>({name:'Stage '+(i+1),ownerKind:'operations',durationDays:1,costCents:'1000',stageNo:i+1,verificationRequired:true,requiredDocuments:[]}))};
test('exact plan totals and stage coverage',()=>{assert.deepEqual(planTotals({shipments:[shipment,shipment],minimumInvestmentCents:'1000'}),{target:'210000',sale:'300000',cycle:5,gross:'90000'});assert.throws(()=>planTotals({shipments:[{...shipment,steps:shipment.steps.slice(0,4)}],minimumInvestmentCents:'1000'}))});
test('manager listing draft and submission, investor cannot create or see draft',{skip:!process.env.DATABASE_URL},async()=>{
const pool=new Pool({connectionString:process.env.DATABASE_URL}),cfg={databaseUrl:process.env.DATABASE_URL,issuer:'https://listing-ci.invalid/',audience:'ci',jwksUrl:'https://listing-ci.invalid/jwks',port:8080,swagger:false};const runtime=process.env.RESTRICTED_ONBOARDING_DATABASE_URL?new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL}):pool;const app=await buildApp(cfg,runtime,async t=>({issuer:cfg.issuer,subject:t,email:t+'@example.invalid',emailVerified:true}));
const call=(method,url,t,payload)=>app.inject({method,url,headers:{authorization:'Bearer '+t},...(payload?{payload}:{})});
try{
 const token=crypto.randomUUID(),other=crypto.randomUUID();
 const a=await call('POST','/api/v1/auth/register',token,{firstName:'Synthetic',displayName:'Manager'});assert.equal(a.statusCode,201,a.body);
 const b=await call('POST','/api/v1/auth/register',other,{firstName:'Synthetic',displayName:'Investor'});assert.equal(b.statusCode,201,b.body);
 const {partyId,userId}=a.json();
 const countries=(await pool.query("SELECT id,iso2 FROM countries WHERE iso2 IN ('IN','AE')")).rows;const origin=countries.find(x=>x.iso2==='IN').id,dest=countries.find(x=>x.iso2==='AE').id;
 const owner=(await pool.query("INSERT INTO users(email,password_hash,account_type,status) VALUES($1,'test','staff','active') RETURNING id",[crypto.randomUUID()+'@example.invalid'])).rows[0].id;
 await pool.query("UPDATE parties SET kyc_status='approved',kyc_verified_at=now(),date_of_birth='1990-01-01',nationality_id=$1,residence_country_id=$1 WHERE id=ANY($2::uuid[])",[origin,[partyId,b.json().partyId]]);
 await pool.query("INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES($1,'manager','active',$3,now()),($2,'investor','active',$3,now())",[partyId,b.json().partyId,owner]);
 await pool.query("INSERT INTO manager_profiles(party_id,exposure_limit,approved_at) VALUES($1,10000000,now())",[partyId]);
 assert.equal((await call('POST','/api/v1/me/listings',other)).statusCode,403);
 const l=await call('POST','/api/v1/me/listings',token);assert.equal(l.statusCode,201,l.body);const id=l.json().id;
 const cat=(await pool.query("SELECT id FROM product_categories WHERE code='food'")).rows[0].id;
 const rule=(await pool.query("SELECT id FROM financial_rule_versions WHERE code='listing_settlement' AND revision=1")).rows[0].id;
 const plan={version:l.json().version,name:'Synthetic trade',categoryId:cat,originCountryId:origin,destinationCountryId:dest,managerCapitalPct:20,investorProfitPct:60,minimumInvestmentCents:'1000',financialRuleVersionId:rule,buyerName:'Synthetic buyer',buyerCountryId:dest,shipments:[shipment,shipment],documentVersionIds:[]};
 const saved=await call('PUT','/api/v1/me/listings/'+id+'/plan',token,plan);assert.equal(saved.statusCode,200,saved.body);assert.equal(saved.json().totals.target,'210000');
 assert.equal((await call('GET','/api/v1/me/listings/'+id,other)).statusCode,404);
 const workflow=(await pool.query("SELECT id,status FROM approval_workflows WHERE code='listing_review' AND revision=1")).rows[0];
 if(workflow.status==='draft'){
 const unavailable=await call('POST','/api/v1/me/listings/'+id+'/submit',token,{version:saved.json().version});assert.equal(unavailable.statusCode,503,unavailable.body);
 const unchanged=(await pool.query('SELECT status,version FROM listings WHERE id=$1',[id])).rows[0];assert.equal(unchanged.status,'draft');assert.equal(unchanged.version,saved.json().version);
 }
 await pool.query("UPDATE approval_workflows SET status='published',published_at=now() WHERE code='listing_review' AND status='draft'");
 const submitted=await call('POST','/api/v1/me/listings/'+id+'/submit',token,{version:saved.json().version});assert.equal(submitted.statusCode,200,submitted.body);
 const frozen=await call('PUT','/api/v1/me/listings/'+id+'/plan',token,{...plan,version:submitted.json().version});assert.equal(frozen.statusCode,409,frozen.body);

 const review=await call('POST','/api/v1/me/listings/'+id+'/review-request',token,{version:submitted.json().version});assert.equal(review.statusCode,200,review.body);assert.equal(review.json().id,submitted.json().approvalRequestId);assert.equal(submitted.json().approvalPendingIntegration,false);
 const again=await call('POST','/api/v1/me/listings/'+id+'/review-request',token,{version:submitted.json().version});assert.equal(again.json().id,review.json().id);
 const staffToken=crypto.randomUUID();await pool.query("UPDATE users SET oidc_issuer=$1,oidc_subject=$2 WHERE id=$3",[cfg.issuer,staffToken,owner]);await pool.query("INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code='owner'",[owner]);
 const rid=review.json().id;
 const reviewerToken=crypto.randomUUID();
 const reviewer=(await pool.query("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'test','staff','active',$2,$3) RETURNING id",[reviewerToken+'@example.invalid',cfg.issuer,reviewerToken])).rows[0].id;
 await pool.query("INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code='reviewer'",[reviewer]);
 assert.equal((await call('GET','/api/v1/staff/listings/'+id,reviewerToken)).statusCode,404);
 assert.equal((await call('GET','/api/v1/staff/listings/'+id,staffToken)).statusCode,200);
 assert.equal((await call('GET','/api/v1/staff/listing-reviews/'+rid,reviewerToken)).statusCode,403);
 const assigned=await call('POST','/api/v1/staff/approvals/'+rid+'/actions',staffToken,{version:1,action:'assign',assigneeId:reviewer});assert.equal(assigned.statusCode,200,assigned.body);
 assert.equal((await call('GET','/api/v1/staff/listings/'+id,reviewerToken)).statusCode,200);
 const unassigned=await call('POST','/api/v1/staff/approvals/'+rid+'/actions',staffToken,{version:assigned.json().version,action:'unassign'});assert.equal(unassigned.statusCode,200,unassigned.body);
 assert.equal((await call('GET','/api/v1/staff/listings/'+id,reviewerToken)).statusCode,404);
 const assessment=await call('POST','/api/v1/staff/listing-reviews/'+rid+'/assessment',staffToken,{version:unassigned.json().version,marketPriceCents:'300000',assessment:'Synthetic assessment',outcome:'acceptable'});assert.equal(assessment.statusCode,200,assessment.body);
 const unauthorizedDecision=await call('POST','/api/v1/staff/listing-reviews/'+rid+'/decision',reviewerToken,{version:assessment.json().version,action:'return',reason:'Not assigned'});assert.equal(unauthorizedDecision.statusCode,403,unauthorizedDecision.body);
 const staleDecision=await call('POST','/api/v1/staff/listing-reviews/'+rid+'/decision',staffToken,{version:1,action:'return',reason:'Stale request'});assert.equal(staleDecision.statusCode,409,staleDecision.body);
 const blocked=await call('POST','/api/v1/staff/listing-reviews/'+rid+'/decision',staffToken,{version:assessment.json().version,action:'approve'});assert.equal(blocked.statusCode,422,blocked.body);
 const offered=await call('POST','/api/v1/staff/listing-reviews/'+rid+'/terms-offer',staffToken,{version:assessment.json().version,managerCapitalPct:25,investorProfitPct:65,minimumInvestmentCents:'2000',reason:'Synthetic terms adjustment'});assert.equal(offered.statusCode,200,offered.body);
 const offers=await call('GET','/api/v1/me/listings/'+id+'/terms-offers',token);assert.equal(offers.statusCode,200,offers.body);assert.equal(offers.json().items.length,1);const offer=offers.json().items[0];
 const foreign=await call('GET','/api/v1/me/listings/'+id+'/terms-offers',other);assert.equal(foreign.json().items.length,0);
 const accepted=await call('POST','/api/v1/me/listings/'+id+'/terms-response',token,{version:offer.listing_version,offerId:offer.id,decision:'accept'});assert.equal(accepted.statusCode,200,accepted.body);assert.notEqual(accepted.json().approvalRequestId,rid);
 const versions=(await pool.query('SELECT revision,manager_capital_pct,investor_profit_pct,minimum_investment_cents FROM listing_versions WHERE listing_id=$1 ORDER BY revision',[id])).rows;assert.equal(versions.length,2);assert.equal(Number(versions[0].manager_capital_pct),20);assert.equal(Number(versions[1].manager_capital_pct),25);assert.equal(Number(versions[1].investor_profit_pct),65);
 const duplicate=await call('POST','/api/v1/me/listings/'+id+'/terms-response',token,{version:offer.listing_version,offerId:offer.id,decision:'accept'});assert.equal(duplicate.statusCode,409,duplicate.body);
 const fresh=await call('POST','/api/v1/staff/listing-reviews/'+accepted.json().approvalRequestId+'/decision',staffToken,{version:1,action:'return',reason:'Synthetic return'});assert.equal(fresh.statusCode,200,fresh.body);
 const reopened=await call('POST','/api/v1/me/listings/'+id+'/reopen',token,{version:fresh.json().listingVersion});assert.equal(reopened.statusCode,200,reopened.body);
 assert.equal(fresh.json().listingStatus,'returned');
 const oldRevision=await call('POST','/api/v1/me/listings/'+id+'/submit',token,{version:reopened.json().version});assert.equal(oldRevision.statusCode,409,oldRevision.body);
 const revised=await call('PUT','/api/v1/me/listings/'+id+'/plan',token,{...plan,version:reopened.json().version});assert.equal(revised.statusCode,200,revised.body);
 const resubmitted=await call('POST','/api/v1/me/listings/'+id+'/submit',token,{version:revised.json().version});assert.equal(resubmitted.statusCode,200,resubmitted.body);
 const rejected=await call('POST','/api/v1/staff/listing-reviews/'+resubmitted.json().approvalRequestId+'/decision',staffToken,{version:1,action:'reject',reason:'Final rejection'});assert.equal(rejected.statusCode,200,rejected.body);assert.equal(rejected.json().listingStatus,'rejected');
 const deniedReopen=await call('POST','/api/v1/me/listings/'+id+'/reopen',token,{version:rejected.json().listingVersion});assert.equal(deniedReopen.statusCode,409,deniedReopen.body);assert.equal(deniedReopen.json().code,'reopen_not_returned');
 assert.equal((await call('PUT','/api/v1/me/listings/'+id+'/plan',token,{...plan,version:rejected.json().listingVersion})).statusCode,409);
 assert.equal((await call('POST','/api/v1/me/listings/'+id+'/submit',token,{version:rejected.json().listingVersion})).statusCode,409);
 const discovered=await call('GET','/api/v1/listings',other);assert.equal(discovered.statusCode,200,discovered.body);assert.ok(!discovered.json().items.some(x=>x.id===id));
 }finally{await app.close();if(runtime!==pool)await runtime.end();await pool.end()}
});
