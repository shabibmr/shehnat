import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID,randomBytes} from 'node:crypto';
import {Pool} from 'pg';
import {buildApp} from '../dist/app.js';
import {assertRestrictedRuntime} from '../dist/db.js';

const runtimeUrl=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const ownerUrl=process.env.DATABASE_URL;

test('restricted Broker deal lists: opportunities, active deals and current shipments',
 {skip:!runtimeUrl||!ownerUrl},async()=>{
 for(const u of [new URL(runtimeUrl),new URL(ownerUrl)]){
  assert.ok(['127.0.0.1','localhost','[::1]'].includes(u.hostname));
  assert.ok(['/shehnat_ci','/adm006_validation'].includes(u.pathname));
 }
 const owner=new Pool({connectionString:ownerUrl}),runtime=new Pool({connectionString:runtimeUrl});
 const issuer='https://broker-deals-ci.invalid/';
 const config={databaseUrl:runtimeUrl,issuer,audience:'ci',jwksUrl:issuer+'jwks',port:8080,swagger:false};
 const one=async(sql,values)=>(await owner.query(sql,values)).rows[0];
 const tag='zd'+randomBytes(4).toString('hex');
 let app;
 try{
  await assertRestrictedRuntime(runtime);
  const actors={};
  let n=0;
  for(const [key,role,type] of [['boss','owner','staff'],['reviewer','reviewer','staff'],['customer','customer','customer']]){
   const token=randomUUID();
   const u=await one("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'!ci',$2,'active',$3,$4) RETURNING id",[token+'@example.invalid',type,issuer,token]);
   await owner.query('INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code=$2',[u.id,role]);
   actors[key]={id:u.id,token,n:n++};
  }
  const boss=actors.boss;
  const countries=(await owner.query("SELECT iso2,id FROM countries WHERE iso2 IN ('IN','AE','GB')")).rows;
  const country=code=>countries.find(x=>x.iso2===code).id;
  const category=(await one('SELECT id FROM product_categories ORDER BY code LIMIT 1',[])).id;
  const step=await one("SELECT s.id,s.workflow_id FROM approval_workflow_steps s JOIN approval_workflows w ON w.id=s.workflow_id WHERE w.code='listing_review' ORDER BY w.revision,s.sequence_no LIMIT 1",[]);
  const stages=(await owner.query('SELECT stage_no,id FROM shipment_stages')).rows;

  // Fixtures skip foreign keys and workflow triggers; only the reads are under test.
  const raw=async work=>{
   const c=await owner.connect();
   try{await c.query('BEGIN');await c.query('SET LOCAL session_replication_role=replica');await work(c);await c.query('COMMIT');}
   catch(e){await c.query('ROLLBACK');throw e;}finally{c.release();}
  };
  const broker=async suffix=>{
   const u=await one("INSERT INTO users(email,password_hash,account_type,status) VALUES($1,'!ci','customer','active') RETURNING id",[`${tag}${suffix}@example.invalid`]);
   const p=await one("INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at) VALUES($1,$2,'Test',$3,'1990-01-01',$4,$4,'active','approved',now()) RETURNING id",[u.id,`${tag}-${suffix}`,`Person ${tag} ${suffix}`,country('IN')]);
   await owner.query('INSERT INTO manager_profiles(party_id,trading_name,exposure_limit,approved_at) VALUES($1,$2,100000000,now())',[p.id,`${tag} Trading ${suffix}`]);
   return p.id;
  };
  const alpha=await broker('a'),bravo=await broker('b');

  // One listing per status, ids ascending so that newest-first is predictable.
  const listing=async(partyId,status,o={})=>{
   const id=(await one('SELECT uuidv7() id',[])).id,version=randomUUID(),request=randomUUID(),subject=randomUUID();
   const approved=['approved','live','completed'].includes(status);
   await raw(async c=>{
    await c.query('INSERT INTO listings(id,listing_number,manager_party_id,status,current_revision,approved_version_id,created_by,live_at) VALUES($1,$2,$3,$4,1,$5,$3,$6)',[id,`${tag}-L${id.slice(-8)}`,partyId,status,approved?version:null,status==='live'?new Date(Date.now()-90*86400000):null]);
    await c.query("INSERT INTO listing_versions(id,listing_id,revision,name,category_id,origin_country_id,destination_country_id,manager_capital_pct,investor_profit_pct,minimum_investment_cents,funding_target_cents,expected_sale_cents,cycle_days,financial_rule_version_id,terms_snapshot,created_by) VALUES($1,$2,1,$3,$4,$5,$6,20,40,100,100000,150000,10,$4,'{}',$4)",[version,id,o.name??`${tag} ${status}`,category,country('IN'),country(o.destination??'AE')]);
    if(status!=='draft'){
     await c.query("INSERT INTO approval_subjects(id,subject_type,listing_version_id) VALUES($1,'listing_review',$2)",[subject,version]);
     await c.query("INSERT INTO approval_requests(id,subject_id,subject_type,workflow_id,requested_by,current_step_id,status,requested_at,decided_at) VALUES($1,$2,'listing_review',$3,$4,$5,$6,'2026-12-05T10:00:00Z',$7)",[request,subject,step.workflow_id,partyId,step.id,status==='in_review'?'pending':'approved',status==='in_review'?null:'2026-12-06T10:00:00Z']);
    }
   });
   return {id,version};
  };
  const draft=await listing(alpha,'draft');
  const review=await listing(alpha,'in_review',{name:`${tag} Basmati`,destination:'GB'});
  const funding=await listing(alpha,'approved');
  const live=await listing(alpha,'live');
  const done=await listing(bravo,'completed');

  const money=async(listingId,version,source,amount,o={})=>{
   const id=randomUUID(),request=source==='treasury'?randomUUID():null;
   await raw(async c=>{
    if(request)await c.query("INSERT INTO funding_requests(id,listing_id,listing_version_id,request_type,amount_cents,reason,requested_by,status,overrun_request_id) VALUES($1,$2,$3,$4,$5,'Synthetic',$6,'executed',$7)",[request,listingId,version,o.type??'overdue_fill',amount,boss.id,o.type==='overrun_fill'?randomUUID():null]);
    await c.query('INSERT INTO contributions(id,listing_id,listing_version_id,source,party_id,funding_request_id,source_account_id,amount_cents,ledger_transaction_id,created_by,created_at) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$7,$10)',[id,listingId,version,source,source==='treasury'?null:alpha,request,randomUUID(),amount,randomUUID(),new Date(Date.now()-90*86400000)]);
    if(o.refund)await c.query("INSERT INTO contribution_refunds(contribution_id,listing_id,amount_cents,ledger_transaction_id,reason,created_by) VALUES($1,$2,$3,$4,'Synthetic',$5)",[id,listingId,o.refund,randomUUID(),boss.id]);
   });
  };
  // Approved: 20,000 + 40,000 less a 15,000 refund. Live: fully funded plus an overrun top-up.
  await money(funding.id,funding.version,'manager',20000);
  await money(funding.id,funding.version,'investor',40000,{refund:15000});
  await money(live.id,live.version,'manager',30000);
  await money(live.id,live.version,'investor',60000);
  await money(live.id,live.version,'treasury',10000);
  await money(live.id,live.version,'treasury',5000,{type:'overrun_fill'});

  const shipment=async(version,number,steps)=>{
   const id=(await one('SELECT uuidv7() id',[])).id,ids=[];
   await raw(async c=>{
    await c.query('INSERT INTO shipments(id,listing_version_id,shipment_number,name,expected_goods_cost_cents,expected_sale_cents) VALUES($1,$2,$3,$4,1000,2000)',[id,version,number,'Container '+number]);
    for(const [i,s] of steps.entries()){
     const stepId=randomUUID();ids.push(stepId);
     await c.query("INSERT INTO shipment_steps(id,shipment_id,sequence_no,name,owner_kind,planned_duration_days,stage_id,verification_required,status,completed_by,completed_at,verified_by,verified_at) VALUES($1,$2,$3,$4,'operations',1,$5,$6,$7,$8,$9,$10,$11)",[stepId,id,i+1,s.name,stages.find(x=>x.stage_no===s.stage).id,s.verify??false,s.status,
      ...(['done','verified'].includes(s.status)?[boss.id,new Date(Date.now()-80*86400000)]:[null,null]),...(s.status==='verified'?[boss.id,new Date(Date.now()-79*86400000)]:[null,null])]);
    }
   });
   return {id,steps:ids};
  };
  const waiting=await shipment(funding.version,1,[{name:'Purchase',stage:1,status:'pending'}]);
  const sailing=await shipment(live.version,1,[{name:'Purchase',stage:1,status:'verified',verify:true},{name:'Loading',stage:2,status:'done',verify:true},{name:'Sea',stage:3,status:'pending'}]);
  const finished=await shipment(done.version,1,[{name:'Purchase',stage:1,status:'verified'}]);
  await raw(c=>c.query("INSERT INTO shipment_expenses(shipment_id,category_id,expense_kind,description,status,created_by) VALUES($1,$2,'unplanned','Synthetic','proposed',$3)",[sailing.id,randomUUID(),boss.id]));

  app=await buildApp(config,runtime,async token=>({issuer,subject:token,email:token+'@example.invalid',emailVerified:true,requireStaffMfa:true,secondFactor:'totp'}));
  const call=(who,url)=>app.inject({method:'GET',url,remoteAddress:'127.0.3.'+(who.n+10),headers:{authorization:'Bearer '+who.token}});
  const list=async(path,query)=>{const r=await call(boss,`/api/v1/staff/${path}?${new URLSearchParams(query)}`);assert.equal(r.statusCode,200,path+' '+r.body);assert.equal(r.headers['cache-control'],'no-store');return r.json();};
  const ids=async(path,query)=>(await list(path,query)).items.map(x=>x.id);

  // ---- opportunities: everything but drafts ----
  const all=[done.id,live.id,funding.id,review.id];
  assert.deepEqual(await ids('opportunities',{broker:tag}),all);
  assert.ok(!all.includes(draft.id));
  const seen=[];let cursor;
  for(;;){
   const page=await list('opportunities',{broker:tag,limit:'1',...(cursor?{cursor}:{})});
   seen.push(...page.items.map(x=>x.id));
   if(!page.hasMore){assert.equal(page.nextCursor,null);break;}
   cursor=page.nextCursor;
  }
  assert.deepEqual(seen,all,'no duplicate or skipped row across pages');
  assert.deepEqual(await ids('opportunities',{brokerId:bravo}),[done.id]);
  assert.deepEqual(await ids('opportunities',{broker:tag.toUpperCase(),status:'live'}),[live.id]);
  assert.deepEqual(await ids('opportunities',{q:`${tag} basmati`}),[review.id]);
  assert.deepEqual(await ids('opportunities',{brokerId:alpha,destinationCountryId:country('GB'),originCountryId:country('IN'),categoryId:category}),[review.id]);
  const row=(await list('opportunities',{brokerId:alpha,status:'in_review'})).items[0];
  assert.equal(row.fundingTargetCents,'100000');assert.equal(row.brokerName,`${tag} Trading a`);assert.match(row.submittedAt,/^2026-12-05T10:00:00/);
  assert.equal(row.canOpen,true,'owner may open a pending review by override');

  // ---- active deals: approved and live only ----
  assert.deepEqual(await ids('active-deals',{broker:tag}),[live.id,funding.id]);
  const [full,partial]=(await list('active-deals',{broker:tag})).items;
  assert.deepEqual([full.targetCents,full.fundedCents,full.remainingCents,full.fundedPercent],['100000','100000','0',100],'the overrun top-up is not funding');
  assert.deepEqual([full.brokerCents,full.investorCents,full.treasuryCents],['30000','60000','10000']);
  assert.ok(full.liveAt&&!partial.liveAt);
  assert.deepEqual([partial.fundedCents,partial.remainingCents,partial.fundedPercent,partial.investorCents],['45000','55000',45,'25000']);
  assert.deepEqual(await ids('active-deals',{broker:tag,funding:'full'}),[live.id]);
  assert.deepEqual(await ids('active-deals',{broker:tag,funding:'partial'}),[funding.id]);

  // ---- current shipments ----
  assert.deepEqual(await ids('shipments',{broker:tag}),[sailing.id,waiting.id],'closed listings leave the list');
  assert.ok(!(await ids('shipments',{broker:tag})).includes(finished.id));
  const [at,next]=(await list('shipments',{broker:tag})).items;
  assert.deepEqual([at.stageNo,at.currentStep,at.late,at.awaitingVerification,at.expensesAwaiting,at.changesAwaiting],[1,'Loading',true,1,1,0],'a step awaiting verification is still current');
  assert.equal(at.stageName,'Goods purchased');assert.ok(at.plannedAt);
  assert.deepEqual([next.stageNo,next.currentStep,next.late,next.plannedAt],[0,'Purchase',false,null],'no dates before full funding');
  assert.deepEqual(await ids('shipments',{broker:tag,lateOnly:'true'}),[sailing.id]);
  assert.deepEqual(await ids('shipments',{broker:tag,stage:'0'}),[waiting.id]);
  assert.deepEqual(await ids('shipments',{brokerId:bravo}),[]);

  // ---- access and validation ----
  for(const path of ['opportunities','active-deals','shipments']){
   for(const who of [actors.reviewer,actors.customer])assert.equal((await call(who,'/api/v1/staff/'+path)).statusCode,403,path);
   assert.equal((await app.inject('/api/v1/staff/'+path)).statusCode,401,path);
   for(const bad of ['limit=101','broker=a','cursor=x'])assert.equal((await call(boss,`/api/v1/staff/${path}?${bad}`)).statusCode,400,path+' '+bad);
  }
  assert.equal((await call(boss,'/api/v1/staff/opportunities?status=draft')).statusCode,400);
  assert.equal((await call(boss,'/api/v1/staff/shipments?stage=7')).statusCode,400);
 }finally{
  if(app)await app.close();
  await runtime.end();await owner.end();
 }
});
