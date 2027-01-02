import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID,randomBytes} from 'node:crypto';
import {mkdtemp,writeFile,chmod,rm,unlink} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {Pool} from 'pg';
import {buildApp} from '../dist/app.js';
import {assertRestrictedRuntime} from '../dist/db.js';
import {evidenceStore} from '../dist/kyc-evidence.js';

const runtimeUrl=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const ownerUrl=process.env.DATABASE_URL;
const ROOT='/api/v1/staff/deal-brokers';
const STATUSES=['draft','in_review','returned','rejected','awaiting_terms','approved','live','withdrawn','cancelled','completed'];
const USED=['in_review','awaiting_terms','approved','live'];

test('restricted Broker list and profile: filters, exposure, blockers, scoped evidence and audit',
 {skip:!runtimeUrl||!ownerUrl},async()=>{
 for(const u of [new URL(runtimeUrl),new URL(ownerUrl)]){
  assert.ok(['127.0.0.1','localhost','[::1]'].includes(u.hostname));
  assert.ok(['/shehnat_ci','/adm006_validation'].includes(u.pathname));
 }
 const root=await mkdtemp(join(tmpdir(),'broker-')),scanner=join(root,'scan');
 await writeFile(scanner,'#!/bin/sh\ncat >/dev/null\nexit 0\n');await chmod(scanner,0o700);
 Object.assign(process.env,{KYC_STORAGE_DIR:root,KYC_ENCRYPTION_KEY_HEX:'ab'.repeat(32),KYC_ENCRYPTION_KEY_ID:'broker-test',KYC_CLAMSCAN_PATH:scanner});
 const store=evidenceStore();
 const owner=new Pool({connectionString:ownerUrl}),runtime=new Pool({connectionString:runtimeUrl});
 const issuer='https://broker-profile-ci.invalid/';
 const config={databaseUrl:runtimeUrl,issuer,audience:'ci',jwksUrl:issuer+'jwks',port:8080,swagger:false};
 const one=async(sql,values)=>(await owner.query(sql,values)).rows[0];
 // Marks every fixture of this run, so shared-database rows never match a search.
 const tag='zq'+randomBytes(4).toString('hex');
 const countryIds=[],listingIds=[];
 const actors={};
 let app;
 try{
  await assertRestrictedRuntime(runtime);
  for(const [key,role] of [['owner','owner'],['reviewer','reviewer'],['finance','finance'],['customer','customer']]){
   const token=randomUUID();
   const u=await one("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'!ci',$2,'active',$3,$4) RETURNING id",[token+'@example.invalid',role==='customer'?'customer':'staff',issuer,token]);
   await owner.query('INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code=$2',[u.id,role]);
   actors[key]={id:u.id,token,email:token+'@example.invalid'};
  }
  // Private countries: restricting a shared one would disturb other tests.
  const country=async(code,active)=>{const row=await one("INSERT INTO countries(iso2,iso3,name,is_active) VALUES($1,$2,$3,$4) ON CONFLICT (iso2) DO UPDATE SET is_active=excluded.is_active RETURNING id",[code,code+'X',tag+' '+code,active]);countryIds.push(row.id);return row.id;};
  const home=await country('QM',true),other=await country('QN',true),closed=await country('QO',false),barred=await country('QP',true);
  await owner.query("INSERT INTO country_restrictions(country_id,restriction_type,reason,effective_from,created_by) VALUES($1,'registration','Synthetic restriction',now()-interval '1 day',$2)",[barred,actors.owner.id]);

  let n=0;
  const broker=async(o={})=>{
   n+=1;
   const email=`${tag}-${n}@example.invalid`,number=`${tag}-P${n}`,name=o.name??`${tag} Trading ${n}`;
   const u=await one("INSERT INTO users(email,password_hash,account_type,status) VALUES($1,'!ci','customer',$2) RETURNING id",[email,o.userStatus??'active']);
   const p=await one("INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at) VALUES($1,$2,'Test',$3,'1990-01-01',$4,$5,$6,$7,now()) RETURNING id",[u.id,number,`${tag} Person ${n}`,home,o.residence??home,o.partyStatus??'active',o.kyc??'approved']);
   await owner.query('INSERT INTO manager_profiles(party_id,trading_name,registration_country_id,trading_activities,years_of_experience,previous_shipment_count,exposure_limit,approved_at) VALUES($1,$2,$3,$4,6,14,$5,now())',[p.id,name,o.registration??home,'Synthetic trade',o.limit===undefined?'100000000':o.limit]);
   await owner.query("INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES($1,'manager',$2,$3,now())",[p.id,o.role??'active',actors.owner.id]);
   return {id:p.id,user:u.id,email,number,name};
  };
  // Fixtures skip foreign keys and workflow triggers; only the reads are under test.
  const listing=async(partyId,status,cents)=>{
   const c=await owner.connect(),id=randomUUID(),revision=randomUUID();
   try{
    await c.query('BEGIN');await c.query('SET LOCAL session_replication_role=replica');
    await c.query('INSERT INTO listings(id,listing_number,manager_party_id,status,current_revision,approved_version_id,created_by) VALUES($1,$2,$3,$4,2,$5,$3)',[id,id,partyId,status,['approved','live','completed'].includes(status)?revision:null]);
    // A superseded revision must not count.
    for(const [rid,rev,amount] of [[randomUUID(),1,'777777'],[revision,2,cents]])
     await c.query("INSERT INTO listing_versions(id,listing_id,revision,name,category_id,origin_country_id,destination_country_id,manager_capital_pct,investor_profit_pct,minimum_investment_cents,funding_target_cents,expected_sale_cents,cycle_days,financial_rule_version_id,terms_snapshot,created_by) VALUES($1,$2,$3,'Synthetic',$4,$4,$7,20,40,100,$5,$6,30,$4,'{}',$4)",[rid,id,rev,randomUUID(),amount,String(Number(amount)+1),randomUUID()]);
    await c.query('COMMIT');
   }catch(e){await c.query('ROLLBACK');throw e;}finally{c.release();}
   listingIds.push(id);return {id,revision};
  };

  app=await buildApp(config,runtime,async token=>({issuer,subject:token,email:token+'@example.invalid',emailVerified:true,requireStaffMfa:true,secondFactor:'totp'}));
  const call=(who,url,method='GET',payload)=>app.inject({method,url,remoteAddress:'127.0.1.'+(10+Object.keys(actors).indexOf(who)),headers:{authorization:'Bearer '+actors[who].token},...(payload?{payload}:{})});
  const get=async(url,status=200,who='owner')=>{const r=await call(who,url);assert.equal(r.statusCode,status,url+' '+r.body);return r;};
  const list=async query=>(await get(`${ROOT}?${new URLSearchParams(query)}`)).json();
  const ids=async query=>(await list(query)).items.map(x=>x.party_id);

  // ---- list ----
  const alpha=await broker(),bravo=await broker({role:'suspended',registration:other}),charlie=await broker({kyc:'expired'});
  const all=[charlie.id,bravo.id,alpha.id];
  assert.deepEqual(await ids({q:tag}),all,'newest first, contains search on names');
  const seen=[];let cursor;
  for(;;){
   const page=await list({q:tag,limit:'1',...(cursor?{cursor}:{})});
   seen.push(...page.items.map(x=>x.party_id));
   if(!page.hasMore){assert.equal(page.nextCursor,null);break;}
   assert.equal(page.nextCursor,page.items.at(-1).party_id);cursor=page.nextCursor;
  }
  assert.deepEqual(seen,all,'no duplicate or skipped row across pages');
  assert.deepEqual(await ids({q:tag.toUpperCase(),status:'suspended'}),[bravo.id]);
  assert.deepEqual(await ids({q:tag,status:'active'}),[charlie.id,alpha.id]);
  assert.deepEqual(await ids({q:tag,kycStatus:'expired'}),[charlie.id]);
  assert.deepEqual(await ids({q:tag,countryId:other}),[bravo.id]);
  assert.deepEqual(await ids({q:tag,countryId:home,kycStatus:'approved',status:'active'}),[alpha.id]);
  const unsearched=await ids({countryId:other});
  assert.ok(unsearched.includes(bravo.id)&&!unsearched.includes(alpha.id),'a filter works without a search');
  assert.deepEqual(await ids({q:alpha.number.toUpperCase()}),[alpha.id],'party number prefix');
  assert.deepEqual(await ids({q:alpha.email.slice(0,alpha.email.indexOf('@')+3)}),[alpha.id],'email prefix');
  assert.deepEqual(await ids({q:'Person 2'}).then(x=>x.filter(id=>all.includes(id))),[bravo.id],'display name contains');
  assert.deepEqual(await ids({q:'@example.invalid'}).then(x=>x.filter(id=>all.includes(id))),[],'email is prefix only');
  assert.deepEqual(await list({q:tag+'%'}),{items:[],hasMore:false,nextCursor:null},'wildcards are literal');
  for(const bad of [{q:'a'},{q:'  '},{q:'x'.repeat(101)},{status:'pending'},{kycStatus:'not_submitted'},{countryId:'QM'},{limit:'101'},{sort:'name'}])
   await get(`${ROOT}?${new URLSearchParams(bad)}`,400);
  assert.equal((await get(`${ROOT}?q=${tag}`)).headers['cache-control'],'no-store');

  // ---- exposure across every listing status ----
  let amount=1;let expected=0;
  for(const status of STATUSES){amount*=2;await listing(alpha.id,status,String(amount*100000));if(USED.includes(status))expected+=amount*100000;}
  await listing(alpha.id,'live','100000');expected+=100000;
  const row=(await list({q:alpha.number})).items[0];
  assert.equal(row.exposure_used_cents,String(expected));assert.equal(row.live_listing_count,2);assert.equal(row.email,alpha.email);assert.equal(row.party_number,alpha.number);
  const views=async id=>(await one("SELECT count(*)::int n FROM audit_logs WHERE action='manager.profile_view' AND details->>'partyId'=$1",[id])).n;
  assert.equal(await views(alpha.id),0,'listing does not count as opening a profile');

  // The profile's Listings and Shipments tabs read the staff deal lists by party number.
  const dealRows=(await get('/api/v1/staff/opportunities?limit=100&broker='+encodeURIComponent(alpha.number))).json().items;
  assert.equal(dealRows.length,(await one("SELECT count(*)::integer n FROM listings WHERE manager_party_id=$1 AND status<>'draft'",[alpha.id])).n);
  assert.ok(dealRows.length>0&&dealRows.every(x=>x.brokerId===alpha.id),'only this broker');
  assert.ok((await get('/api/v1/staff/shipments?broker='+encodeURIComponent(alpha.number))).json().items.every(x=>x.brokerId===alpha.id));
  const response=await get(`${ROOT}/${alpha.id}`),profile=response.json();
  assert.equal(await views(alpha.id),1);
  assert.equal(response.headers['cache-control'],'no-store');
  assert.deepEqual(profile.exposure,{limitCents:'100000000',usedCents:String(expected),availableCents:String(100000000-expected)});
  assert.equal(profile.listingCounts.live,2);assert.equal(Object.keys(profile.listingCounts).length,10);
  assert.equal(profile.party.email,alpha.email);assert.equal(profile.trading.name,alpha.name);assert.equal(profile.trading.registrationNumber,null);
  assert.equal(profile.trading.previousShipmentCount,14);assert.equal(profile.kycStatus,'approved');
  assert.doesNotMatch(response.body,/password|identity|dateOfBirth|1990-01-01/i);
  const over=await broker({limit:'50000'});await listing(over.id,'live','900000');
  assert.equal((await get(`${ROOT}/${over.id}`)).json().exposure.availableCents,'0','available is never negative');

  // ---- who may read, and what is not a broker ----
  const tabs=['','/documents','/documents/'+randomUUID(),'/bank-accounts','/applications','/status-history'];
  for(const who of ['reviewer','finance','customer'])for(const tab of tabs){
   const denied=await get(`${ROOT}/${alpha.id}${tab}`,403,who);
   assert.equal(denied.json().code,who==='customer'?'staff_required':'forbidden');
  }
  assert.equal(await views(alpha.id),1,'refused reads are not recorded as views');
  const plain=await one("INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at) VALUES($1,$2,'Test','Not a broker','1990-01-01',$3,$3,'active','approved',now()) RETURNING id",[actors.customer.id,tag+'-N',home]);
  for(const id of [plain.id,randomUUID()])for(const tab of tabs)await get(`${ROOT}/${id}${tab}`,404);

  // ---- blockers agree with the command ----
  const command=async(subject,status,expectedCode)=>{
   const p=(await get(`${ROOT}/${subject.id}`)).json();
   const r=await call('owner',`${ROOT}/${subject.id}/status`,'PATCH',{profileVersion:p.profileVersion,roleVersion:p.roleVersion,status,reason:'Synthetic check'});
   assert.equal(r.statusCode,expectedCode,r.body);
   return p.actions;
  };
  for(const status of USED){
   const subject=await broker();await listing(subject.id,status,'100000');
   const actions=await command(subject,'suspended',422);
   assert.deepEqual([actions.canSuspend,actions.suspendBlockers],[false,['open_listings']],status);
  }
  const shareholder=await broker();
  await owner.query("INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES($1,'shareholder','active',$2,now())",[shareholder.id,actors.owner.id]);
  assert.deepEqual((await command(shareholder,'suspended',422)).suspendBlockers,['active_shareholder']);
  const restrict=id=>owner.query("INSERT INTO party_restrictions(party_id,restriction_type,reason,effective_from,imposed_by) VALUES($1,'listing_block','Synthetic block',now()-interval '1 hour',$2)",[id,actors.owner.id]);
  for(const [code,options,after] of [
   ['party_not_active',{partyStatus:'suspended'}],['kyc_not_approved',{kyc:'expired'}],['country_restricted',{registration:closed}],
   ['country_restricted',{residence:barred}],['no_exposure_limit',{limit:null}],['user_not_active',{userStatus:'suspended'}],['active_restriction',{},restrict],
  ]){
   const subject=await broker({role:'suspended',...options});if(after)await after(subject.id);
   const actions=await command(subject,'active',422);
   assert.deepEqual([actions.canReactivate,actions.reactivateBlockers],[false,[code]],code);
  }
  const restricted=await broker();await restrict(restricted.id);
  const blocked=(await get(`${ROOT}/${restricted.id}`)).json();
  assert.deepEqual(blocked.restrictions.map(x=>[x.type,x.reason,x.effectiveTo]),[['listing_block','Synthetic block',null]]);
  const clean=await broker();
  assert.equal((await command(clean,'suspended',200)).canSuspend,true);
  assert.equal((await command(clean,'active',200)).canReactivate,true);
  const history=(await get(`${ROOT}/${clean.id}/status-history?limit=1`)).json();
  assert.deepEqual([history.items[0].from,history.items[0].to,history.items[0].reason,history.items[0].actorName,history.hasMore],['suspended','active','Synthetic check',actors.owner.email,true]);
  const earlier=(await get(`${ROOT}/${clean.id}/status-history?cursor=${history.nextCursor}`)).json();
  assert.deepEqual(earlier.items.map(x=>x.to),['suspended']);

  // ---- applications and documents stay with their broker ----
  const application=async(party,type,status,user)=>{
   const a=await one("INSERT INTO applications(application_number,party_id,application_type,status,current_revision,submitted_at,approved_at) VALUES($1,$2,$3,$4,1,now(),$5) RETURNING id",[randomUUID().slice(0,30),party,type,status,status==='approved'?new Date():null]);
   const v=await one("INSERT INTO application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,submitted_by,content_hash) VALUES($1,1,'\\x00','test',$2,$3) RETURNING id",[a.id,user,'a'.repeat(64)]);
   return {id:a.id,version:v.id};
  };
  const bytes=Buffer.from('%PDF-1.4\nsynthetic trading licence\n%%EOF');
  const document=async(party,link,o={})=>{
   const saved=await store.save(bytes,'application/pdf');
   const d=await one("INSERT INTO documents(owner_party_id,document_type,status,created_by) VALUES($1,'trade_licence','active',$2) RETURNING id",[party,o.user??actors.owner.id]);
   const v=await one("INSERT INTO document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by) VALUES($1,1,$2,'application/pdf',$3,$4,$5,$6,$7,$8) RETURNING id",[d.id,o.file??'licence.pdf',bytes.length,saved.sha256,saved.storageKey,saved.keyId,o.scan??'clean',o.user??actors.owner.id]);
   const c=await owner.connect();
   try{
    await c.query('BEGIN');await c.query('SET LOCAL session_replication_role=replica');
    await c.query(`INSERT INTO document_links(document_version_id,${link.listing?'listing_version_id':'application_version_id'},purpose,linked_by) VALUES($1,$2,'trading_evidence',$3)`,[v.id,link.listing??link.version,actors.owner.id]);
    await c.query('COMMIT');
   }finally{c.release();}
   return {id:v.id,key:saved.storageKey};
  };
  const mine=await application(alpha.id,'manager_registration','approved',alpha.user),theirs=await application(bravo.id,'manager_registration','approved',bravo.user);
  await application(alpha.id,'kyc_renewal','draft',alpha.user);
  const own=await document(alpha.id,mine,{user:alpha.user}),unscanned=await document(alpha.id,mine,{scan:'pending',file:'later.pdf'});
  const foreign=await document(bravo.id,theirs,{user:bravo.user});
  const listingDoc=await document(alpha.id,{listing:(await listing(alpha.id,'draft','100000')).revision},{user:alpha.user});
  const files=(await get(`${ROOT}/${alpha.id}/documents`)).json();
  assert.deepEqual(files.items.map(x=>[x.versionId,x.scanStatus,x.uploadedBy]),[[unscanned.id,'pending','staff'],[own.id,'clean','applicant']]);
  assert.equal(files.items[1].sizeBytes,String(bytes.length));
  assert.doesNotMatch(JSON.stringify(files),/storage|sha256|encryption/i);
  const paged=(await get(`${ROOT}/${alpha.id}/documents?limit=1`)).json();
  assert.deepEqual([paged.items.length,paged.hasMore,paged.nextCursor],[1,true,unscanned.id]);
  const accesses=async id=>(await one('SELECT count(*)::int n FROM document_access_logs WHERE document_version_id=$1',[id])).n;
  const download=await get(`${ROOT}/${alpha.id}/documents/${own.id}`);
  assert.deepEqual(download.rawPayload,bytes);
  assert.equal(download.headers['content-type'],'application/pdf');assert.equal(download.headers['cache-control'],'no-store');
  assert.match(download.headers['content-disposition'],/^attachment/);assert.equal(download.headers['x-content-type-options'],'nosniff');
  assert.equal(await accesses(own.id),1);
  assert.equal((await one("SELECT count(*)::int n FROM audit_logs WHERE action='manager.document_view' AND entity_id=$1",[own.id])).n,1);
  for(const doc of [foreign,unscanned,listingDoc])await get(`${ROOT}/${alpha.id}/documents/${doc.id}`,404);
  await get(`${ROOT}/${bravo.id}/documents/${own.id}`,404);
  assert.equal(await accesses(foreign.id),0);
  await unlink(join(root,own.key));
  assert.equal((await get(`${ROOT}/${alpha.id}/documents/${own.id}`,503)).json().code,'evidence_missing');
  assert.equal(await accesses(own.id),1,'a failed download is not recorded as one');
  const apps=(await get(`${ROOT}/${alpha.id}/applications`)).json().items;
  assert.deepEqual(apps.map(x=>[x.id,x.applicationType,x.status,x.revision,x.decidedAt!==null]),[[mine.id,'manager_registration','approved',1,true]],'drafts stay private');

  // ---- bank accounts are masked and scoped ----
  const bank=(party,last)=>one("INSERT INTO party_bank_accounts(party_id,bank_name,bank_country_id,account_holder_name,account_number_encrypted,account_last_four,account_fingerprint,encryption_key_id,currency_code,verification_status) VALUES($1,'Synthetic Bank',$2,'Synthetic Holder','\\x01',$3,$4,'test','USD','pending') RETURNING id",[party,home,last,randomUUID()]);
  const account=await bank(alpha.id,'4321');await bank(bravo.id,'9999');
  const banks=await get(`${ROOT}/${alpha.id}/bank-accounts`);
  assert.deepEqual(banks.json().items.map(x=>[x.id,x.lastFour,x.status,x.isActive]),[[account.id,'4321','pending',true]]);
  assert.deepEqual(Object.keys(banks.json().items[0]).sort(),['accountHolderName','bankCountryId','bankName','id','isActive','isDefault','lastFour','status','submittedAt']);

  await assert.rejects(runtime.query('SELECT 1 FROM public.party_bank_accounts'),e=>e.code==='42501');
 }finally{
  if(app)await app.close();
  const c=await owner.connect();
  try{
   await c.query('BEGIN');await c.query('SET LOCAL session_replication_role=replica');
   await c.query('DELETE FROM document_links WHERE listing_version_id IN (SELECT id FROM listing_versions WHERE listing_id=ANY($1))',[listingIds]);
   await c.query('DELETE FROM listing_versions WHERE listing_id=ANY($1)',[listingIds]);
   await c.query('DELETE FROM listings WHERE id=ANY($1)',[listingIds]);
   await c.query('UPDATE countries SET is_active=false WHERE id=ANY($1)',[countryIds]);
   await c.query('COMMIT');
  }finally{c.release();}
  await runtime.end();await owner.end();
  await rm(root,{recursive:true,force:true});
 }
});
