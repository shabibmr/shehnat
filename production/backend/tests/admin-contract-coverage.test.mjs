import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';

// ADM-010 operation identity is HTTP METHOD + normalized OpenAPI path, not
// a path alone, a schema object, a frontend wrapper, or an error status.
// Keep staff coverage distinct from common and shared Admin-consumed routes.
const staffContractedBaseline = new Set([
  // BE-20 decision routes extend the accepted Admin inventory.
  "POST /api/v1/staff/shipment-amendments/{id}/decision",
  "POST /api/v1/staff/shipment-incidents/{id}/decision",
  "POST /api/v1/staff/shipment-incidents/{id}/execute-zero-writeoff",
  "POST /api/v1/staff/shipment-incidents/{id}/resale-preflight",
  // Batch 1 additive staff routes, all required in the combined candidate.
  "GET /api/v1/staff/approval-queue",
  "GET /api/v1/staff/audit-log",
  "GET /api/v1/staff/deal-brokers",
  "GET /api/v1/staff/deal-brokers/{id}",
  "GET /api/v1/staff/deal-brokers/{id}/documents",
  "GET /api/v1/staff/deal-brokers/{id}/documents/{versionId}",
  "GET /api/v1/staff/deal-brokers/{id}/bank-accounts",
  "GET /api/v1/staff/deal-brokers/{id}/applications",
  "GET /api/v1/staff/deal-brokers/{id}/status-history",
  "GET /api/v1/staff/deal-brokers/{id}/exposure-history",
  "GET /api/v1/staff/broker-registrations",
  "POST /api/v1/staff/broker-registrations",
  "GET /api/v1/staff/broker-registrations/{id}",
  "POST /api/v1/staff/broker-registrations/{id}",
  "POST /api/v1/staff/broker-registrations/{id}/documents",
  "POST /api/v1/staff/broker-registrations/{id}/submission",
  "GET /api/v1/staff/directory",
  "POST /api/v1/staff/directory",
  "POST /api/v1/staff/directory/{id}/password",
  "GET /api/v1/staff/roles",
  "POST /api/v1/staff/roles",
  "PATCH /api/v1/staff/roles/{id}",
  "GET /api/v1/staff/investors",
  "GET /api/v1/staff/investors/hub",
  "GET /api/v1/staff/investors/{id}",
  "GET /api/v1/staff/investors/{id}/kyc-preparation",
  "POST /api/v1/staff/investors",
  "POST /api/v1/staff/investors/{id}/kyc-details",
  "POST /api/v1/staff/investors/{id}/kyc-documents",
  "GET /api/v1/staff/investors/{id}/investments",
  "GET /api/v1/staff/investors/{id}/wallet",
  "GET /api/v1/staff/investors/{id}/transactions",
  "GET /api/v1/staff/investors/{id}/transactions/{transactionId}",
  "GET /api/v1/staff/investors/{id}/statement",
  "GET /api/v1/staff/investments",
  "GET /api/v1/staff/investments/options",
  "GET /api/v1/staff/investments/{id}",
  "GET /api/v1/staff/investments/{id}/consent",
  "POST /api/v1/staff/exports",
  "POST /api/v1/staff/investments",
  "POST /api/v1/staff/investments/consent",
  "POST /api/v1/staff/investments/{id}/decision",
  "GET /api/v1/staff/opportunities",
  "GET /api/v1/staff/active-deals",
  "GET /api/v1/staff/shipments",
  "GET /api/v1/staff/deals/{id}",
  "GET /api/v1/staff/deals/{id}/escrow",
  "GET /api/v1/staff/deals/{id}/payout",
  "POST /api/v1/staff/deals/{id}/payout",
  "POST /api/v1/staff/deals/{id}/payout/decision",
  "POST /api/v1/staff/deals/{id}/payout/payment",
  "GET /api/v1/staff/identity",
  "GET /api/v1/staff/notifications",
  "PATCH /api/v1/staff/deal-brokers/{id}/exposure",
  "PATCH /api/v1/staff/deal-brokers/{id}/status",
  "PATCH /api/v1/staff/directory/{id}",
  "POST /api/v1/staff/audit-log/export",
  "POST /api/v1/staff/notifications/{id}/read",
  "GET /api/v1/staff/approvals",
  "GET /api/v1/staff/approvals/{id}/history",
  "GET /api/v1/staff/approvals/{id}/reviewers",
  "GET /api/v1/staff/kyc/{id}",
  "GET /api/v1/staff/kyc/{id}/documents/{documentId}",
  "GET /api/v1/staff/listing-reviews/{id}",
  "GET /api/v1/staff/listing-reviews/{id}/documents/{documentId}",
  "GET /api/v1/staff/listing-reviews/{id}/shareholder",
  "GET /api/v1/staff/listings",
  "GET /api/v1/staff/listings/{id}",
  "GET /api/v1/staff/listings/{id}/funding-reconciliation",
  "GET /api/v1/staff/listings/{id}/sales-summary",
  "GET /api/v1/staff/listings/{id}/waiver-assessment",
  "GET /api/v1/staff/manager-applications/{id}",
  "GET /api/v1/staff/manager-applications/{id}/documents/{documentId}",
  "GET /api/v1/staff/master-data/countries",
  "GET /api/v1/staff/master-data/currencies",
  "GET /api/v1/staff/master-data/ports",
  "GET /api/v1/staff/master-data/products",
  "GET /api/v1/staff/master-data/units",
  "GET /api/v1/staff/master-data/{kind}",
  "GET /api/v1/staff/overrun/capabilities",
  "GET /api/v1/staff/overrun/commands",
  "GET /api/v1/staff/overrun/discovery",
  "GET /api/v1/staff/proceeds-utilizations/{id}/evidence-context",
  "GET /api/v1/staff/registrations/rejected",
  "GET /api/v1/staff/sale-receiving-accounts",
  "GET /api/v1/staff/sales/command-access",
  "GET /api/v1/staff/sales/commands",
  "GET /api/v1/staff/sales/{id}/payment-exceptions",
  "GET /api/v1/staff/sales/{id}/receiving-accounts",
  "GET /api/v1/staff/settings",
  "GET /api/v1/staff/shareholder-candidates",
  "GET /api/v1/staff/shareholders",
  "GET /api/v1/staff/shipments/{id}/reconciliation",
  "GET /api/v1/staff/treasury/overdue",
  "GET /api/v1/staff/treasury/requests",
  "GET /api/v1/staff/treasury/requests/{id}",
  "GET /api/v1/staff/withdrawals",
  "PATCH /api/v1/staff/settings/manager-default-exposure",
  "PATCH /api/v1/staff/shareholders/{id}",
  "POST /api/v1/staff/approvals/{id}/actions",
  "POST /api/v1/staff/expenses/{id}/decision",
  "POST /api/v1/staff/expenses/{id}/overrun-requests",
  "POST /api/v1/staff/kyc/{id}/checks",
  "POST /api/v1/staff/kyc/{id}/decision",
  "POST /api/v1/staff/listing-reviews/{id}/assessment",
  "POST /api/v1/staff/listing-reviews/{id}/decision",
  "POST /api/v1/staff/listing-reviews/{id}/shareholder",
  "POST /api/v1/staff/listing-reviews/{id}/terms-offer",
  "POST /api/v1/staff/listings/{id}/cancellation",
  "POST /api/v1/staff/manager-applications/{id}/decision",
  "POST /api/v1/staff/master-data/country-restrictions",
  "POST /api/v1/staff/master-data/country-restrictions/{id}/revoke",
  "POST /api/v1/staff/master-data/countries",
  "POST /api/v1/staff/master-data/currencies",
  "POST /api/v1/staff/master-data/ports",
  "POST /api/v1/staff/master-data/products",
  "POST /api/v1/staff/master-data/units",
  "POST /api/v1/staff/master-data/prohibited-goods",
  "POST /api/v1/staff/master-data/{kind}/categories",
  "POST /api/v1/staff/overrun-requests/{id}/decision",
  "POST /api/v1/staff/overrun/commands",
  "POST /api/v1/staff/overrun/commands/{id}/abandon",
  "POST /api/v1/staff/overrun/commands/{id}/run",
  "POST /api/v1/staff/receipts/{id}/decision",
  "POST /api/v1/staff/registrations/{id}/reopen",
  "POST /api/v1/staff/sales/commands",
  "POST /api/v1/staff/sales/commands/{id}/abandon",
  "POST /api/v1/staff/sales/commands/{id}/run",
  "POST /api/v1/staff/sales/{id}/confirm",
  "POST /api/v1/staff/sales/{id}/return",
  "POST /api/v1/staff/sales/{id}/shortfalls",
  "POST /api/v1/staff/shareholders/{id}",
  "POST /api/v1/staff/shortfalls/{id}/decision",
  "POST /api/v1/staff/treasury/requests",
  "POST /api/v1/staff/treasury/requests/{id}/cancel",
  "POST /api/v1/staff/treasury/requests/{id}/decision",
  "POST /api/v1/staff/treasury/requests/{id}/execute",
  "POST /api/v1/staff/withdrawals/{id}/decision"
]);
const staffOutstanding = new Set();
const commonAdmin = new Set([
  "GET /api/v1/me",
  "GET /api/v1/meta/categories",
  "GET /api/v1/meta/countries"
]);
// Shared operations actually referenced by Admin overrun.ts and sales.ts.
// These are not part of the 70 staff operations or the original 28 gaps.
const sharedAdmin = new Set([
  "GET /api/v1/expenses/{id}/overrun-quote",
  "GET /api/v1/listings/{id}/overrun-requests",
  "GET /api/v1/listings/{id}/proceeds-utilizations",
  "GET /api/v1/sales/{id}/receipts",
  "GET /api/v1/sales/{id}/shortfalls",
  "GET /api/v1/shipments/{id}/expenses",
  "GET /api/v1/shipments/{id}/sale-evidence/{documentId}",
  "GET /api/v1/shipments/{id}/sales",
  "POST /api/v1/shipments/{id}/sale-evidence"
]);
const sharedOutstanding = new Set();
// Group 01: six additional Admin-consumed shared operations. Retain all
// operation identities and require zero missing contracts; candidate acceptance
// depends on actual producer serialization and generated declaration checks.
const sharedBatch2Admin = new Set([
  "GET /api/v1/shipments/{id}/execution",
  "POST /api/v1/shipments/{id}/execution",
  "GET /api/v1/shipments/{id}/amendments",
  "POST /api/v1/shipments/{id}/amendments",
  "POST /api/v1/shipments/{id}/incidents",
  "POST /api/v1/shipments/{id}/expenses"
]);
const sharedBatch2Outstanding = new Set();
const methods = new Set(['get','put','post','delete','options','head','patch','trace']);
const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'offline',
  jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
const fail=async()=>{throw Error('Contract inventory must not access DB or identity')};
const sort=values=>[...values].sort();

function inventory(spec){
  const operations=new Map();
  for(const [path,entry] of Object.entries(spec.paths??{})){
    for(const [method,operation] of Object.entries(entry)){
      if(!methods.has(method)) continue;
      const key=method.toUpperCase()+' '+path;
      assert.ok(!operations.has(key),'Duplicate operation '+key);
      const declared=Object.entries(operation.responses??{}).some(([status,response])=>
        /^2[0-9]{2}$/.test(status) && (
          status==='204' || Object.values(response.content??{}).some(media=>
            media.schema && Object.keys(media.schema).length>0)
        ));
      operations.set(key,{path,declared});
    }
  }
  return operations;
}
function checkScope(operations,keys,expectedMissing,label){
  for(const key of keys) assert.ok(operations.has(key),label+' route missing: '+key);
  const missing=sort([...keys].filter(key=>!operations.get(key).declared));
  // Both directions matter: reject a new gap AND a stale outstanding entry.
  assert.deepEqual(missing,sort(expectedMissing),label+' outstanding inventory differs; reconcile actual producer contracts and baseline');
  const count=keys.size,paths=new Set([...keys].map(key=>operations.get(key).path)).size;
  console.log(`${label}: ${count-missing.length}/${count} operations contracted; ${missing.length} outstanding; ${paths} unique paths`);
  for(const key of missing) console.log('Outstanding: '+key);
  return {total:count,covered:count-missing.length,missing:missing.length};
}

test('staff and Admin shared API operation counts reconcile without coverage regression', async()=>{
  const app=await buildApp(config,{query:fail,connect:fail},fail);
  try {
    await app.ready();
    const spec=app.swagger();
    const operations=inventory(spec);
    // A 201-only declaration would hide current-state replay; a 200-only
    // declaration would hide the initial receipt. Require both explicitly.
    for(const key of sharedBatch2Admin){
      const [method,path]=key.split(' ');
      const statuses=method==='POST'&&!path.endsWith('/execution')?[200,201]:[200];
      for(const status of statuses){
        const schema=spec.paths[path][method.toLowerCase()].responses[status]?.content?.['application/json']?.schema;
        assert.ok(schema&&Object.keys(schema).length,key+' missing JSON success '+status);
      }
    }
    const staff=new Set([...operations].filter(([,v])=>v.path.startsWith('/api/v1/staff/')).map(([key])=>key));
    // Every previously audited staff method/path must remain registered.
    for(const key of [...staffContractedBaseline,...staffOutstanding])
      assert.ok(staff.has(key),'Previously audited staff operation removed: '+key);
    assert.equal(staffContractedBaseline.size,142,'Combined staff baseline (82 accepted + 4 BE-20 + 19 investor workspace + 2 product master + 2 staff logins + 3 staff roles + 1 export record + 2 unit master + 9 deals and payout + 2 port master + 4 country and currency masters + 6 Deal Broker profile reads + 6 broker registrations)');
    const a=checkScope(operations,staff,staffOutstanding,'ADM-010 staff success contracts');
    const b=checkScope(operations,commonAdmin,new Set(),'ADM-010 common session/metadata contracts');
    const c=checkScope(operations,sharedAdmin,sharedOutstanding,'ADM-010 shared Admin-consumed contracts');
    const d=checkScope(operations,sharedBatch2Admin,sharedBatch2Outstanding,'ENG-03 Batch 2 shared Admin contracts');
    const scoped=[...staff,...commonAdmin,...sharedAdmin,...sharedBatch2Admin];
    assert.equal(new Set(scoped).size,scoped.length,'Admin operation scopes overlap');
    console.log(`ADM-010 original scope (staff + common): ${a.covered+b.covered}/${a.total+b.total}; ${a.missing+b.missing} outstanding`);
    console.log(`ADM-010 expanded audited Admin scope (including shared and Batch 2 gaps): ${a.covered+b.covered+c.covered+d.covered}/${a.total+b.total+c.total+d.total}; ${a.missing+b.missing+c.missing+d.missing} outstanding`);
  } finally { await app.close(); }
});


test('overrun and sales contracts preserve exact cents, recovery variants and evidence bytes',async()=>{
  const {default:Fastify}=await import('fastify');
  const {adminOverrunResponses:o,adminSalesResponses:s}=await import('../dist/admin-read-contracts.js');
  const app=Fastify();
  const id='01900000-0000-7000-8000-000000000001',date='2026-01-01T00:00:00Z';
  const receipt={id,status:'proposed',version:1,shortfallCents:'9007199254740993',replayed:false};
  const replay={...receipt,status:'executed',contributionId:id,journalId:null,replayed:true};
  const abandoned={id,status:'abandoned',version:2,reason:'Synthetic',replayed:true};
  const payload={expenseVersion:1,quoteDigest:'a'.repeat(64),reason:'Synthetic',documentVersionId:id};
  const fixtures=[
    [o.propose,201,receipt],[o.propose,200,replay],[o.prepare,200,{id,outcome:null}],
    [o.commands,200,{items:[{id,kind:'proposal',target_id:id,payload,created_at:date,outcome:abandoned,completed_at:date,version:2}],hasMore:false}],
    [s.prepare,200,{id,outcome:null}],[s.run,200,{id,status:'approved',amountCents:'9007199254740993',replayed:true}],
    [s.receiptDecision,200,{id,status:'reconciliation_required',version:2,exceptionType:'overpayment',replayed:false}],
    [s.receiptDecision,200,{id,status:'rejected',version:2,receiptId:null,journalId:null,replayed:false}],
    [s.shipment,200,{shipmentId:id,operationalStage:null,collection:{collectionStatus:'awaiting_sale',collectionClosed:false},sale:null,executionEnabled:false}],
    [s.upload,201,{documentVersionId:id,scanStatus:'clean'}],
  ];
  fixtures.forEach(([schema,status,value],i)=>app.get('/fixture/'+i,{schema:{response:schema}},async(req,reply)=>reply.code(status).send(value)));
  const bytes=Buffer.from([0,1,128,255,13,10]);
  for(const [i,mime] of ['application/pdf','image/jpeg','image/png'].entries())
    app.get('/evidence/'+i,{schema:{response:s.binary}},async(req,reply)=>reply.type(mime).send(bytes));
  try{
    for(const [i,[,status,value]] of fixtures.entries()){
      const r=await app.inject('/fixture/'+i);assert.equal(r.statusCode,status,r.body);assert.deepEqual(r.json(),value);
    }
    for(const [i,mime] of ['application/pdf','image/jpeg','image/png'].entries()){
      const r=await app.inject('/evidence/'+i);assert.equal(r.statusCode,200);assert.equal(r.headers['content-type'],mime);assert.deepEqual(r.rawPayload,bytes);
    }
  }finally{await app.close()}
});


test('listing and funding contracts preserve original snapshots, nullable values and JSON settings',async()=>{
  const {default:Fastify}=await import('fastify');
  const {adminRemainingResponses:s}=await import('../dist/admin-read-contracts.js');
  const app=Fastify();
  const id='01900000-0000-7000-8000-000000000001',date='2026-01-01T00:00:00Z';
  const listing={id,listing_number:'TEST',status:'in_review',current_revision:1,created_at:date,version:2};
  const plan={id,listing_id:id,revision:1,name:'Synthetic',category_id:id,origin_country_id:id,destination_country_id:id,
    manager_capital_pct:'20.0000',investor_profit_pct:'40.0000',minimum_investment_cents:'1000',funding_target_cents:'100000',
    expected_sale_cents:'9007199254740993',cycle_days:5,product_certificate:null,loading_port_id:id,discharge_port_id:null,loading_port_name:'Synthetic (INSYN)',discharge_port_name:null,financial_rule_version_id:id,
    terms_snapshot:{historical:{amount:'9007199254740993',approved:false}},created_by:id,created_at:date};
  const detail={listing,plan,shipments:[{id,shipment_number:1,name:'Synthetic',planned_start_days:0,
    expected_goods_cost_cents:'100000',expected_sale_cents:'9007199254740993',container_description:null,
    items:[{id,description:'Goods',quantity:'1.000000',unit:'box',product_id:id,product_name:'Synthetic dates'}],steps:[{id,sequence_no:1,name:'Step',owner_kind:'manager',
      planned_duration_days:5,planned_cost_cents:'0',stage_no:null,verification_required:false,status:'pending',requirements:[]}]}],
    parties:[{role_code:'buyer',counterparty_name:null,country_id:null}],evidence:[],
    totals:{calculated_target_cents:'100000',calculated_sale_cents:'9007199254740993',calculated_cycle_days:'5'},
    shareholder:{shareholderListing:false,managerShareholder:false,waiverRequested:false,financialExecutionEnabled:false}};
  const settings={items:[['string','value'],['number',5],['boolean',false],['object',{historical:'9007199254740993'}],['array',[1,'value']]].map(([value_type,value],i)=>({key:'setting'+i,value,value_type,category:'test',is_editable:false,version:1}))};
  const fixtures=[
    [s.listingDetail,200,detail],[s.listingDetail,200,{listing,plan:null,approvedShareholder:null}],
    [s.fundingReconciliation,200,{listingId:id,status:'draft',contributionCount:0,netContributedCents:'0',escrowBalanceCents:null,unmatchedContributionCount:0,fundingOnlyBalanceMatches:null}],
    [s.cancellation,201,{id,status:'proposed',version:1,replayed:false}],
    [s.cancellation,200,{id,status:'executed',version:2,replayed:true}],
    [s.settings,200,settings],
    [s.expenses,200,{items:[{id,expense_kind:'goods',description:'Synthetic',status:'proposed',version:1,planned_amount_cents:null,
      actual_amount_cents:'9007199254740993',paid_cents:null,ledger_transaction_id:null,created_at:date}],hasMore:false,executionEnabled:false,paidCents:'0'}],
    [s.proceeds,200,{listingId:id,receivedCents:'9007199254740993',reservedCents:'0',consumedCents:'0',availableCents:'9007199254740993',
      expectedEscrowCents:'9007199254740993',actualEscrowCents:null,capitalCommittedCents:'0',reconciliationStatus:'mismatch',
      items:[],hasMore:false,receipts:[],receiptsHasMore:false,executionEnabled:false}],
  ];
  fixtures.forEach(([schema,status,value],i)=>app.get('/fixture/'+i,{schema:{response:schema}},async(req,reply)=>reply.code(status).send(value)));
  try{for(const [i,[,status,value]] of fixtures.entries()){const r=await app.inject('/fixture/'+i);assert.equal(r.statusCode,status,r.body);assert.deepEqual(r.json(),value)}}finally{await app.close()}
});


test('shipment contracts preserve original/effective rows, nullable schedules and exact snapshots, plus initial/replay receipts',async()=>{
 const {default:Fastify}=await import('fastify');
 const {shipmentResponses:s}=await import('../dist/shipment-response-contracts.js');
 const app=Fastify(),id='01900000-0000-7000-8000-000000000001',
 stepId='01900000-0000-7000-8000-000000000002',date='2026-12-01T00:00:00Z';
 const schedule={originalCycleDays:10,effectiveCycleDays:12,fundedAt:null,revisedExpectedAt:null,late:false};
 const common={shipmentId:id,planRevision:2,effectiveCycleDays:12,operationsTakeover:true,schedule,
  stepSchedule:[{stepId,plannedEndAt:null,startedAt:null,expectedEndAt:null,late:false}]};
 const rawStep={id:stepId,shipment_id:id,template_item_id:null,sequence_no:4,name:'Synthetic inspection',
  owner_kind:'manager',owner_user_id:id,planned_duration_days:2,planned_cost_cents:100,stage_id:id,
  verification_required:true,status:'pending',completed_by:null,completed_at:null,verified_by:null,
  verified_at:null,skip_reason:null,created_at:date,amendment_origin_id:null,effective_duration_days:3,
  effective_owner_kind:'operations',effective_sequence_no:2,effective_stage_id:id,effective_cost_cents:120,
  effective_owner_user_id:null,extension:{future:'preserved'}};
 const history={id,shipment_id:id,step_id:null,actor_id:id,action:'activate',version:1,created_at:date};
 const execution={...common,version:1,derivedStage:0,steps:[rawStep],history:[history]};
 const emptyExecution={...common,schedule:null,version:0,derivedStage:null,steps:[],history:[],stepSchedule:[]};
 const before={steps:[{id:stepId,sequenceNo:4,ownerKind:'manager',ownerUserId:id,name:'Synthetic inspection',
  verificationRequired:true,requiredDocuments:['invoice'],durationDays:2,stageId:id,costCents:'9007199254740993'}]};
 const after={steps:[{...before.steps[0],sequenceNo:2,ownerKind:'operations',ownerUserId:null,
  durationDays:3,costCents:'9007199254740994'}]};
 const change={id,reason:'Synthetic',before_snapshot:before,after_snapshot:after,changes_cost:true,created_at:date,
  kind:'cost',status:'proposed',version:1,base_revision:2,applied_revision:null,evidence_version_id:id,
  reviewer_id:null,finance_id:null,decision_reason:null};
 const incident={id,incident_kind:'delay',proposed_outcome:null,reason:'Synthetic delay',
  evidence_version_id:id,status:'reported',version:1,created_at:date,decision_reason:null};
 const amendment={...common,effectivePlan:after,items:[change],hasMore:true,incidents:[incident],
  incidentsHasMore:false,executionEnabled:false};
 const base={id,status:'proposed',version:1,replayed:false};
 const fixtures=[
  [s.executionRead,200,execution],[s.executionRead,200,emptyExecution],
  [s.executionCommand,200,{shipmentId:id,version:2,derivedStage:1}],
  [s.executionCommand,200,{shipmentId:id,version:1,derivedStage:null}],
  [s.amendmentRead,200,amendment],
  [s.amendmentRead,200,{...amendment,schedule:null,stepSchedule:[],effectivePlan:{steps:[]},items:[],incidents:[],hasMore:false}],
  [s.amendmentProposal,201,{...base,financeRequired:true}],
  [s.amendmentProposal,201,{...base,financeRequired:false}],
  [s.amendmentProposal,200,{id,status:'cancelled',version:2,replayed:true}],
  [s.incidentProposal,201,{...base,status:'reported'}],
  [s.incidentProposal,200,{id,status:'reviewed',version:2,replayed:true}],
  [s.expenseProposal,201,base],[s.expenseProposal,200,{id,status:'approved',version:2,replayed:true}],
  [s.executionCommand,409,{code:'shipment_command_rejected',requestId:'synthetic'}],
  [s.amendmentProposal,403,{code:'forbidden',requestId:'synthetic'}],
  [s.expenseProposal,503,{code:'financial_execution_disabled',requestId:'synthetic'}]
 ];
 fixtures.forEach(([schema,status,value],i)=>app.get('/fixture/'+i,{schema:{response:schema}},async(req,reply)=>reply.code(status).send(value)));
 try{
  for(const [i,[,status,value]] of fixtures.entries()){
   const r=await app.inject('/fixture/'+i);
   assert.equal(r.statusCode,status,r.body);
   assert.deepEqual(r.json(),value,'fixture '+i+' changed during serialization');
  }
 }finally{await app.close()}
});
