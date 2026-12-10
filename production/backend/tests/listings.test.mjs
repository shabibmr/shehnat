import test from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';import {buildApp} from '../dist/app.js';import {planTotals} from '../dist/listings.js';
const shipment={name:'Container 1',startDays:0,goodsCostCents:'100000',saleCents:'150000',items:[{description:'Goods',quantity:'1',unit:'lot'}],steps:Array.from({length:5},(_,i)=>({name:'Stage '+(i+1),ownerKind:'operations',durationDays:1,costCents:'1000',stageNo:i+1,verificationRequired:true,requiredDocuments:[]}))};
test('exact plan totals and stage coverage',()=>{assert.deepEqual(planTotals({shipments:[shipment,shipment],minimumInvestmentCents:'1000'}),{target:'210000',sale:'300000',cycle:5,gross:'90000'});assert.throws(()=>planTotals({shipments:[{...shipment,steps:shipment.steps.slice(0,4)}],minimumInvestmentCents:'1000'}))});
test('manager listing draft and submission, investor cannot create or see draft',{skip:!process.env.DATABASE_URL},async()=>{
const pool=new Pool({connectionString:process.env.DATABASE_URL}),cfg={databaseUrl:process.env.DATABASE_URL,issuer:'https://listing-ci.invalid/',audience:'ci',jwksUrl:'https://listing-ci.invalid/jwks',port:8080,swagger:false};const app=await buildApp(cfg,pool,async t=>({issuer:cfg.issuer,subject:t,email:t+'@example.invalid',emailVerified:true}));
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
 const assessment=await call('POST','/api/v1/staff/listing-reviews/'+rid+'/assessment',staffToken,{version:1,marketPriceCents:'300000',assessment:'Synthetic assessment',outcome:'acceptable'});assert.equal(assessment.statusCode,200,assessment.body);
 const blocked=await call('POST','/api/v1/staff/listing-reviews/'+rid+'/decision',staffToken,{version:assessment.json().version,action:'approve'});assert.equal(blocked.statusCode,422,blocked.body);
 const rejected=await call('POST','/api/v1/staff/listing-reviews/'+rid+'/decision',staffToken,{version:assessment.json().version,action:'return',reason:'Revise plan'});assert.equal(rejected.statusCode,200,rejected.body);assert.equal(rejected.json().listingStatus,'rejected');
 const reopened=await call('POST','/api/v1/me/listings/'+id+'/reopen',token,{version:rejected.json().listingVersion});assert.equal(reopened.statusCode,200,reopened.body);
 const discovered=await call('GET','/api/v1/listings',other);assert.equal(discovered.statusCode,200,discovered.body);assert.ok(!discovered.json().items.some(x=>x.id===id));
 }finally{await app.close();await pool.end()}
});
