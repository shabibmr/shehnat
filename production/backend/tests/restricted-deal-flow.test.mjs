import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID,randomBytes} from 'node:crypto';
import {Pool} from 'pg';
import {buildApp} from '../dist/app.js';
import {assertRestrictedRuntime} from '../dist/db.js';
import {readSettlementSnapshot} from '../dist/settlement-snapshot.js';

const runtimeUrl=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const ownerUrl=process.env.DATABASE_URL;
const gates=['finance.internal_funding_enabled','trade.shipment_execution_enabled','finance.expense_payments_enabled','finance.sale_receipts_enabled','finance.v11_general_settlement_approval_enabled','finance.v11_general_settlement_execution_enabled'];

// One synthetic deal through the restricted runtime: posting approved, escrow opened with the
// Broker contribution, funded, shipment, sale, receipt and payout. Deletes nothing; all money is test money.
test('restricted deal flow: approval, escrow, shipment, receipt and payout',{skip:!runtimeUrl||!ownerUrl},async t=>{
 for(const u of [new URL(runtimeUrl),new URL(ownerUrl)]){
  assert.ok(['127.0.0.1','localhost','[::1]'].includes(u.hostname));
  assert.ok(['/shehnat_ci','/adm006_validation'].includes(u.pathname));
 }
 const owner=new Pool({connectionString:ownerUrl}),runtime=new Pool({connectionString:runtimeUrl});
 const issuer='https://deal-flow-ci.invalid/';
 const config={databaseUrl:runtimeUrl,issuer,audience:'ci',jwksUrl:issuer+'jwks',port:8080,swagger:false};
 const one=async(sql,values=[])=>(await owner.query(sql,values)).rows[0];
 const fn=async(name,...values)=>(await one(`SELECT public.${name}(${values.map((_,i)=>'$'+(i+1)).join(',')}) r`,values)).r;
 const gate=(key,value)=>owner.query('UPDATE system_settings SET value=$2::jsonb WHERE key=$1',[key,JSON.stringify(value)]);
 const before=(await owner.query('SELECT key,value FROM system_settings WHERE key=ANY($1)',[gates])).rows;
 const tag='zf'+randomBytes(4).toString('hex');
 let app;
 try{
  await assertRestrictedRuntime(runtime);
  const country=async code=>(await one('SELECT id FROM countries WHERE iso2=$1',[code])).id;
  const origin=await country('IN'),destination=await country('AE');
  const actors={};
  for(const [key,role,type] of [['boss','owner','staff'],['ops','operations','staff'],['finance','finance','staff'],['finance2','finance','staff'],['reviewer','reviewer','staff'],['broker','customer','customer'],['investor','customer','customer']]){
   const token=randomUUID();
   const u=await one("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'!ci',$2,'active',$3,$4) RETURNING id",[`${tag}-${key}@example.invalid`,type,issuer,token]);
   await owner.query('INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code=$2',[u.id,role]);
   actors[key]={id:u.id,token};
   if(type==='customer'){
    const p=await one("INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at) VALUES($1,$2,'Test',$3,'1990-01-01',$4,$4,'active','approved',now()) RETURNING id",[u.id,`${tag}-${key}`,`${tag} ${key}`,origin]);
    actors[key].party=p.id;
    await owner.query("INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES($1,$2,'active',$3,now())",[p.id,key==='broker'?'manager':'investor',actors.boss.id]);
   }
  }
  const {boss,ops,finance,finance2,reviewer,broker,investor}=actors;
  await owner.query('INSERT INTO manager_profiles(party_id,trading_name,exposure_limit,approved_at) VALUES($1,$2,1000000,now())',[broker.party,`${tag} Trading`]);
  const rule=(await one(`INSERT INTO financial_rule_versions(code,revision,name,parameters,calculation_version,status,effective_from,approved_by,approved_at,created_by) VALUES($1,1,'Synthetic v1.1','{"policy":"SHEHNAT-FBR-001-v1.1"}','SHEHNAT-FBR-001-v1.1','approved',now()-interval '1 day',$2,now(),$2) RETURNING id`,[tag,boss.id])).id;
  const category=(await one("SELECT id FROM product_categories WHERE code='food'")).id;
  await owner.query("UPDATE approval_workflows SET status='published',published_at=now() WHERE code='listing_review' AND status='draft'");
  const step=await one("SELECT s.id,s.workflow_id FROM approval_workflow_steps s JOIN approval_workflows w ON w.id=s.workflow_id WHERE w.code='listing_review' AND w.status='published' ORDER BY s.sequence_no LIMIT 1");

  // A posting waiting for its review decision: USD 1,000.01 wanted, 20% from the Deal Broker.
  const posting=async()=>{
   const listing=(await one('INSERT INTO listings(manager_party_id,listing_number,created_by) VALUES($1,$2,$3) RETURNING id',[broker.party,`${tag}-${randomBytes(3).toString('hex')}`,broker.id])).id;
   const version=(await one("INSERT INTO listing_versions(listing_id,revision,name,category_id,origin_country_id,destination_country_id,manager_capital_pct,investor_profit_pct,minimum_investment_cents,funding_target_cents,expected_sale_cents,cycle_days,financial_rule_version_id,terms_snapshot,created_by) VALUES($1,1,$2,$3,$4,$5,20,60,10000,100001,130000,5,$6,'{}',$7) RETURNING id",[listing,`${tag} rice`,category,origin,destination,rule,broker.id])).id;
   await owner.query('UPDATE listings SET current_revision=1,version=2 WHERE id=$1',[listing]);
   await owner.query("INSERT INTO listing_parties(listing_version_id,role_code,party_id) VALUES($1,'manager',$2)",[version,broker.party]);
   await owner.query("INSERT INTO listing_parties(listing_version_id,role_code,counterparty_name,country_id) VALUES($1,'buyer','Synthetic buyer',$2)",[version,destination]);
   const shipment=(await one("INSERT INTO shipments(listing_version_id,shipment_number,name,planned_start_days,expected_goods_cost_cents,expected_sale_cents) VALUES($1,1,'Synthetic shipment',0,100001,130000) RETURNING id",[version])).id;
   await owner.query("INSERT INTO shipment_steps(shipment_id,sequence_no,name,owner_kind,planned_duration_days,stage_id) SELECT $1,stage_no,'Stage '||stage_no,'manager',1,id FROM shipment_stages WHERE stage_no BETWEEN 1 AND 5",[shipment]);
   await fn('trade_submit_draft',listing,broker.id,2);
   const subject=(await one("INSERT INTO approval_subjects(subject_type,listing_version_id) VALUES('listing_review',$1) RETURNING id",[version])).id;
   const request=(await one("INSERT INTO approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id) VALUES($1,'listing_review',$2,$3,$4) RETURNING id",[subject,step.workflow_id,broker.id,step.id])).id;
   await owner.query("INSERT INTO listing_market_assessments(listing_version_id,assessed_by,market_price_cents,assessment,outcome) VALUES($1,$2,130000,'Synthetic','acceptable')",[version,boss.id]);
   return {listing,version,shipment,request};
  };
  const credit=async(party,cents)=>{
   const account=async(sql,v)=>(await one(sql,v)).id;
   const wallet=await account("SELECT id FROM ledger_accounts WHERE party_id=$1 AND kind='wallet'",[party]),external=await account("SELECT id FROM ledger_accounts WHERE code='external:clearing'",[]);
   await owner.query("SELECT ledger_post('synthetic_test_credit',$1,$2)",['test:'+randomUUID(),JSON.stringify([{account_id:external,amount_cents:String(-cents)},{account_id:wallet,amount_cents:String(cents)}])]);
  };
  const wallet=async party=>Number((await one("SELECT coalesce(sum(balance_cents),0) b FROM ledger_balances WHERE party_id=$1 AND kind='wallet'",[party])).b);

  app=await buildApp(config,runtime,async token=>({issuer,subject:token,email:token+'@example.invalid',emailVerified:true}));
  const http=async(who,method,path,payload,status=200)=>{
   const r=await app.inject({method,url:'/api/v1'+path,headers:{authorization:'Bearer '+who.token,'idempotency-key':randomUUID()},payload});
   assert.equal(r.statusCode,status,`${method} ${path} ${r.body}`);return r.json();
  };
  const get=(who,path,status)=>http(who,'GET',path,undefined,status);
  for(const key of gates.slice(0,4))await gate(key,true);

  // Every Broker Hub number must equal what the list behind its tile shows.
  const rows=async path=>{const all=[];let cursor=null;do{const page=await get(boss,path+(path.includes('?')?'&':'?')+'limit=100'+(cursor?'&cursor='+cursor:''));all.push(...page.items);cursor=page.nextCursor;}while(cursor);return all;};
  const hub=async()=>{
   const h=await get(boss,'/staff/deal-brokers/overview');
   const listings=await rows('/staff/opportunities'),deals=await rows('/staff/active-deals'),late=await rows('/staff/shipments?lateOnly=true'),brokers=await rows('/staff/deal-brokers');
   const sum=(items,key)=>items.reduce((a,x)=>a+BigInt(x[key]),0n).toString(),per=(items,key)=>items.reduce((a,x)=>({...a,[x[key]]:(a[x[key]]??0)+1}),{});
   assert.deepEqual(h.listingsByStatus,per(listings,'status'));
   assert.deepEqual(h.activeDeals,{count:deals.length,targetCents:sum(deals,'targetCents'),fundedCents:sum(deals,'fundedCents')});
   assert.equal(h.brokerContributionsCents,sum(deals.filter(x=>x.status==='live'),'brokerCents'));
   assert.equal(h.lateShipments,late.length);
   assert.deepEqual(h.brokers,{active:0,suspended:0,revoked:0,...per(brokers,'role_status')});
   const active=brokers.filter(x=>x.role_status==='active');
   assert.deepEqual(h.exposure,{limitCents:sum(active.map(x=>({v:x.exposure_limit_cents??'0'})),'v'),usedCents:sum(active,'exposure_used_cents')});
   return h;
  };
  let deal,start;
  await t.test('a short wallet returns the posting and opens no escrow',async()=>{
   const p=await posting();
   await credit(broker.party,20000);
   const r=await http(boss,'POST',`/staff/listing-reviews/${p.request}/decision`,{version:1,action:'approve',reason:'Synthetic'});
   assert.equal(r.status,'returned');assert.equal(r.listingStatus,'returned');assert.equal(r.walletShortCents,'1');
   assert.equal((await one('SELECT count(*)::int n FROM ledger_accounts WHERE listing_id=$1',[p.listing])).n,0);
   assert.equal(await wallet(broker.party),20000);
   assert.equal((await get(broker,`/me/listings/${p.listing}/lifecycle`)).walletShortCents,'1');
   const d=await get(finance,'/staff/deals/'+p.listing);
   assert.match(d.decisionReason,/^Returned automatically/);assert.equal(d.escrow,null);
   assert.deepEqual((await get(finance,`/staff/deals/${p.listing}/escrow`)).items,[]);
  });

  await t.test('approval opens the escrow and credits the Broker contribution',async()=>{
   start=await hub();
   deal=await posting();
   await credit(broker.party,15001);
   assert.equal((await hub()).pendingListingReviews,start.pendingListingReviews+1);
   // Operations and finance read a posting still in review, without the reviewer's own flags.
   assert.equal((await get(ops,'/staff/listings/'+deal.listing)).shareholder,undefined);
   const r=await http(boss,'POST',`/staff/listing-reviews/${deal.request}/decision`,{version:1,action:'approve',reason:'Synthetic'});
   assert.deepEqual([r.status,r.listingStatus,r.walletShortCents],['approved','live',null]);
   assert.equal(await wallet(broker.party),15000);
   const d=await get(ops,'/staff/deals/'+deal.listing);
   assert.deepEqual([d.status,d.brokerCents,d.fundedCents,d.remainingCents,d.escrow.balanceCents],['live','20001','20001','80000','20001']);
   assert.equal(d.shipments[0].opened,false);
   const s=await get(finance,`/staff/deals/${deal.listing}/escrow`);
   assert.deepEqual(s.items.map(x=>[x.kind,x.amountCents,x.balanceCents,x.otherSide]),[['listing_manager_funding','20001','20001',`${tag} broker`]]);
   assert.deepEqual((await get(ops,`/staff/active-deals?broker=${tag}`)).items.map(x=>x.id),[deal.listing]);
   assert.deepEqual((await get(ops,`/staff/shipments?broker=${tag}`)).items,[]);
   const h=await hub();
   assert.equal(h.pendingListingReviews,start.pendingListingReviews);
   assert.equal(h.activeDeals.count,start.activeDeals.count+1);
   assert.equal(BigInt(h.brokerContributionsCents)-BigInt(start.brokerContributionsCents),20001n);
   await get(ops,'/staff/deal-brokers/overview',403);
   await get(reviewer,'/staff/deal-brokers/overview',403);
  });

  await t.test('the last dollar turns the opportunity into a shipment',async()=>{
   await credit(investor.party,100000);
   await fn('fund_listing',deal.listing,investor.id,'investor',70000,'part');
   assert.equal((await one('SELECT count(*)::int n FROM shipment_execution_runs WHERE shipment_id=$1',[deal.shipment])).n,0);
   await fn('fund_listing',deal.listing,investor.id,'investor',10000,'rest');
   const e=await get(broker,`/shipments/${deal.shipment}/execution`);
   assert.equal(e.version,1);assert.equal(e.derivedStage,0);
   assert.deepEqual(e.history.map(h=>[h.action,h.actor_id]),[['activate',null]]);
   assert.equal((await get(finance,`/shipments/${deal.shipment}/execution`)).version,1);
   await get(reviewer,`/shipments/${deal.shipment}/execution`,403);
   const s=(await get(finance,`/staff/shipments?broker=${tag}&status=live`)).items;
   assert.deepEqual(s.map(x=>[x.listingId,x.opened,x.stageNo]),[[deal.listing,true,0]]);
   const h=await hub();
   assert.equal(BigInt(h.activeDeals.fundedCents)-BigInt(start.activeDeals.fundedCents),100001n);
   // Backdate this deal's funding so it is past its cycle, count it as late, then put the dates back.
   const dates=(await owner.query('SELECT id,created_at::text at FROM contributions WHERE listing_id=$1',[deal.listing])).rows;
   const backdate=async at=>{const c=await owner.connect();try{await c.query('BEGIN');await c.query("SET LOCAL session_replication_role='replica'");for(const d of dates)await c.query('UPDATE contributions SET created_at=$2 WHERE id=$1',[d.id,at??d.at]);await c.query('COMMIT');}catch(e){await c.query('ROLLBACK');throw e;}finally{c.release();}};
   await backdate('2000-01-01T00:00:00Z');
   try{assert.equal((await hub()).lateShipments,h.lateShipments+1);}finally{await backdate();}
   // Opening it by hand a second time changes nothing.
   await assert.rejects(fn('shipment_execute',ops.id,deal.shipment,null,0,'activate','[]'));
  });

  await t.test('reviewers keep only their own listings',async()=>{
   for(const path of ['/staff/opportunities','/staff/active-deals','/staff/shipments',`/staff/deals/${deal.listing}`,`/staff/deals/${deal.listing}/escrow`,`/staff/deals/${deal.listing}/payout`])await get(reviewer,path,403);
   await get(reviewer,'/staff/listings/'+deal.listing,404);
   for(const who of [boss,ops,finance])assert.equal((await get(who,'/staff/listings/'+deal.listing)).listing.id,deal.listing);
   await get(broker,'/staff/deals/'+deal.listing,403);
   assert.equal((await get(ops,`/staff/opportunities?broker=${tag}`)).items.length,2);
  });

  const payout=who=>get(who,`/staff/deals/${deal.listing}/payout`);
  const evidence=async(purpose,sha)=>(await fn('sale_evidence_upload',broker.id,deal.shipment,purpose,'proof.pdf','application/pdf',10,sha.repeat(64),randomBytes(32).toString('hex').slice(0,64),'test')).documentVersionId;
  await t.test('payout stays blocked until the sale is collected',async()=>{
   const p=await payout(ops);
   assert.ok(p.blockers.includes('shipment_resolution_incomplete'),p.blockers.join());
   assert.equal(p.canPropose,false);assert.equal(p.calculation,null);assert.equal(p.proposal,null);
   await http(ops,'POST',`/staff/deals/${deal.listing}/payout`,{revision:0},422);
   for(let n=1;n<=5;n++){
    const s=(await one('SELECT id,verification_required v FROM shipment_steps WHERE shipment_id=$1 AND sequence_no=$2',[deal.shipment,n]));
    for(const action of ['start','complete'])await fn('shipment_execute',broker.id,deal.shipment,s.id,(await one('SELECT version FROM shipment_execution_runs WHERE shipment_id=$1',[deal.shipment])).version,action,'[]');
    if(s.v)await fn('shipment_execute',ops.id,deal.shipment,s.id,(await one('SELECT version FROM shipment_execution_runs WHERE shipment_id=$1',[deal.shipment])).version,'verify','[]');
   }
   const account='ci-bank:'+deal.listing;await owner.query('INSERT INTO sale_receiving_accounts VALUES($1,true)',[account]);
   const sale=await fn('sale_propose',broker.id,deal.shipment,tag+'-invoice',new Date().toISOString().slice(0,10),130000,await evidence('sale_invoice','a'));
   await fn('sale_confirm',finance.id,sale.id,1,'Synthetic');
   const receipt=await fn('sale_receipt_submit',broker.id,sale.id,130000,new Date(),account,tag,'Synthetic buyer',await evidence('sale_receipt','b'),tag);
   await fn('sale_receipt_decide',finance.id,receipt.id,1,'confirm','Synthetic');
   assert.equal((await get(finance,`/staff/deals/${deal.listing}/escrow`)).items[0].balanceCents,'230001');
  });

  await t.test('the database evidence equals the operator snapshot',async()=>{
   const js=await readSettlementSnapshot(owner,deal.listing),db=await fn('payout_source',deal.listing);
   const plain=JSON.parse(JSON.stringify(js));
   for(const k of ['effective_from','effective_to'])for(const x of [plain,db])x.snapshot.listing[k]=x.snapshot.listing[k]&&new Date(x.snapshot.listing[k]).toISOString();
   assert.deepEqual(db.snapshot,plain.snapshot);
   assert.deepEqual(db.blockers,plain.blockers);assert.equal(db.expectedEscrowCents,plain.expectedEscrowCents);
   assert.deepEqual(Object.keys(db).sort(),Object.keys(plain).sort());
  });

  let p;
  await t.test('operations proposes and cannot approve',async()=>{
   p=await payout(ops);
   assert.deepEqual([p.blockers,p.canPropose,p.canDecide,p.canPay],[[],true,false,false]);
   // No expense was paid here, so the whole sale is gross: 1,300.00 less the 1% fee, then 40% Broker and 60% investors.
   assert.deepEqual(p.calculation,{capitalCents:'100001',salesReceivedCents:'130000',expensesPaidCents:'0',grossCents:'130000',feeCents:'1300',netCents:'128700',brokerShareCents:'51480',investorPoolCents:'77220',payoutCents:'230001'});
   assert.equal((await payout(finance)).canPropose,false);
   await http(finance,'POST',`/staff/deals/${deal.listing}/payout`,{revision:p.revision},403);
   const made=await http(ops,'POST',`/staff/deals/${deal.listing}/payout`,{revision:p.revision});
   await http(ops,'POST',`/staff/deals/${deal.listing}/payout`,{revision:made.revision},409);
   p=await payout(finance);
   assert.deepEqual([p.proposal.id,p.proposal.state,p.canDecide,p.canPropose],[made.id,'proposed',true,false]);
   assert.equal(p.proposal.payees.reduce((a,x)=>a+Number(x.amountCents),0),230001);
   await http(ops,'POST',`/staff/deals/${deal.listing}/payout/decision`,{proposalId:made.id,candidateHash:made.candidateHash,action:'approve',reason:'Synthetic'},403);
  });
  const decide=(who,action,status,x=p.proposal)=>http(who,'POST',`/staff/deals/${deal.listing}/payout/decision`,{proposalId:x.id,candidateHash:x.candidateHash,action,reason:'Synthetic '+action},status);

  await t.test('approval needs its switch, an unchanged deal and another person',async()=>{
   await decide(finance,'approve',503);
   for(const key of gates.slice(4))await gate(key,true);
   const doc=(await one("WITH d AS (INSERT INTO documents(owner_party_id,document_type,created_by) VALUES($1,'expense_evidence',$2) RETURNING id) INSERT INTO document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by) SELECT id,1,'x.pdf','application/pdf',10,repeat('c',64),$3,'test','clean',$2 FROM d RETURNING id",[broker.party,broker.id,randomUUID()])).id;
   const expense=await fn('expense_propose',broker.id,deal.shipment,null,(await one('SELECT id FROM expense_categories WHERE is_active LIMIT 1')).id,'goods','Synthetic',1000,doc,tag);
   const changed=await payout(finance);
   assert.equal(changed.proposal.state,'stale');assert.equal(changed.canDecide,false);assert.ok(changed.blockers.length>0);
   await decide(finance,'approve',409);
   await fn('expense_decide',finance.id,expense.id,1,'reject','Synthetic',null);
   await decide(finance,'return',200);
   const back=await payout(ops);
   assert.deepEqual([back.proposal.state,back.proposal.decisionReason,back.canPropose],['returned','Synthetic return',true]);
   // The owner may propose, and then somebody else must approve.
   await http(boss,'POST',`/staff/deals/${deal.listing}/payout`,{revision:back.revision});
   p=await payout(boss);assert.equal(p.canDecide,false);assert.equal(p.proposal.proposedByYou,true);
   assert.equal((await decide(boss,'approve',403)).code,'independent_approval_required');
  });

  await t.test('a different person approves and everyone is paid once',async()=>{
   assert.deepEqual(await decide(finance,'approve',200),{id:p.proposal.id,state:'approved'});
   assert.equal((await payout(finance)).canPay,true);
   await http(boss,'POST',`/staff/deals/${deal.listing}/payout/payment`,{proposalId:p.proposal.id},403);
   await http(ops,'POST',`/staff/deals/${deal.listing}/payout/payment`,{proposalId:p.proposal.id},403);
   await gate(gates[5],false);
   assert.equal((await payout(finance)).canPay,false);
   await http(finance2,'POST',`/staff/deals/${deal.listing}/payout/payment`,{proposalId:p.proposal.id},503);
   await gate(gates[5],true);
   const wallets=[await wallet(broker.party),await wallet(investor.party)];
   const first=await http(finance2,'POST',`/staff/deals/${deal.listing}/payout/payment`,{proposalId:p.proposal.id});
   assert.deepEqual(await http(finance2,'POST',`/staff/deals/${deal.listing}/payout/payment`,{proposalId:p.proposal.id}),first);
   const done=await payout(ops);
   assert.deepEqual([done.listingStatus,done.proposal.state,done.canPropose,done.canPay,done.blockers],['completed','paid',false,false,[]]);
   const owed=party=>done.proposal.payees.filter(x=>x.partyId===party).reduce((a,x)=>a+Number(x.amountCents),0);
   assert.deepEqual([await wallet(broker.party)-wallets[0],await wallet(investor.party)-wallets[1]],[owed(broker.party),owed(investor.party)]);
   assert.ok(owed(broker.party)>20001+51480&&owed(investor.party)>80000);
   const d=await get(ops,'/staff/deals/'+deal.listing);
   assert.deepEqual([d.status,d.escrow.balanceCents,d.escrow.inCents,d.escrow.outCents,d.shipments[0].stageNo],['completed','0','230001','230001',6]);
   const all=(await get(finance,`/staff/deals/${deal.listing}/escrow`)).items;
   assert.deepEqual(all.map(x=>x.balanceCents),['0','230001','100001','90001','20001']);
   const cut=await get(finance,`/staff/deals/${deal.listing}/escrow?limit=2`);assert.equal(cut.hasMore,true);
   assert.deepEqual((await get(finance,`/staff/deals/${deal.listing}/escrow?limit=5&cursor=${cut.nextCursor}`)).items,all.slice(2));
   assert.deepEqual((await get(ops,`/staff/shipments?broker=${tag}&status=completed`)).items.map(x=>x.listingId),[deal.listing]);
   const h=await hub();
   assert.deepEqual([h.activeDeals,h.brokerContributionsCents],[start.activeDeals,start.brokerContributionsCents]);
   assert.equal(h.listingsByStatus.completed,(start.listingsByStatus.completed??0)+1);
   // A tile that cannot be computed reaches the screen as null, never as zero.
   await owner.query('ALTER FUNCTION public.deal_funding(uuid) RENAME TO deal_funding_gone');
   try{
    const broken=await get(boss,'/staff/deal-brokers/overview');
    assert.deepEqual([broken.activeDeals,broken.brokerContributionsCents,broken.brokers],[null,null,h.brokers]);
   }finally{await owner.query('ALTER FUNCTION public.deal_funding_gone(uuid) RENAME TO deal_funding');}
  });
 }finally{
  for(const row of before)await gate(row.key,row.value);
  if(app)await app.close();await owner.end();await runtime.end();
 }
});
