import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';

const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',
  jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
const actorId='01900000-0000-7000-8000-000000000001';
const target='01900000-0000-7000-8000-000000000002';
const headers={authorization:'Bearer synthetic','idempotency-key':'iam-matrix'};
const base='/api/v1/staff';
const read=(path,permission)=>({method:'GET',url:base+path,permission});
const write=(method,path,permission,payload)=>({method,url:base+path,permission,payload});
// Explicit independent expected permission inventory for the IAM/KYC surface,
// plus listing, configuration and Treasury permission-guarded routes. Do not derive expected access from UI.
const routes=[
  read('/approvals','application.review'),
  read('/approval-queue','application.review'),
  read('/approvals/'+target+'/reviewers','application.review'),
  write('POST','/approvals/'+target+'/actions','application.review',{action:'assign',assigneeId:actorId,version:1}),
  read('/approvals/'+target+'/history','application.review'),
  read('/approvals/'+target+'/comments','application.review'),
  write('POST','/approvals/'+target+'/comments','application.review',{version:1,body:'Synthetic comment',visibility:'internal'}),
  write('POST','/investors','application.review',{email:'synthetic@example.invalid',firstName:'Synthetic',displayName:'Synthetic'}),
  read('/investors/'+target+'/kyc-preparation','application.review'),
  write('POST','/investors/'+target+'/kyc-details','application.review',{version:1,firstName:'Synthetic'}),
  write('POST','/investors/'+target+'/kyc-documents','application.review',{documentType:'photo_id',mimeType:'application/pdf',filename:'a.pdf',base64:'JVBERi0='}),
  read('/broker-registrations','application.review'),
  write('POST','/broker-registrations','application.review',{email:'synthetic@example.invalid',firstName:'Synthetic',displayName:'Synthetic'}),
  read('/broker-registrations/'+target,'application.review'),
  write('POST','/broker-registrations/'+target,'application.review'),
  write('POST','/broker-registrations/'+target+'/documents','application.review',{documentType:'broker_agreement',mimeType:'application/pdf',filename:'a.pdf',base64:'JVBERi0='}),
  write('POST','/broker-registrations/'+target+'/submission','application.review',{version:1,traderType:'individual',tradingName:'Synthetic',registrationCountryId:target,activities:'Synthetic',yearsOfExperience:1,previousShipmentCount:1,documentVersionId:target,agreementVersionId:target,acknowledged:true}),
  read('/kyc/'+target,'application.review'),
  read('/kyc/'+target+'/documents/'+target,'application.review'),
  write('POST','/kyc/'+target+'/checks','application.approve',{version:1,checkType:'identity',result:'pass',notes:'Synthetic check'}),
  write('POST','/kyc/'+target+'/decision','application.approve',{version:1,action:'return',reason:'Synthetic reason'}),
  read('/manager-applications/'+target,'application.review'),
  read('/manager-applications/'+target+'/documents/'+target,'application.review'),
  write('POST','/manager-applications/'+target+'/decision','application.approve',{version:1,action:'return',reason:'Synthetic reason'}),
  read('/registrations/rejected','application.approve'),
  write('POST','/registrations/'+target+'/reopen','application.approve',{version:1,reason:'Synthetic reason'}),
  read('/settings','settings.manage'),
  read('/treasury/requests','treasury.manage'),
  write('POST','/treasury/requests/'+target+'/execute','treasury.manage',undefined),
  read('/listings','listing.review'),
  read('/listings/'+target+'/funding-reconciliation','listing.review'),
  read('/listing-reviews/'+target,'listing.review'),
  read('/listing-reviews/'+target+'/documents/'+target,'listing.review'),
  write('POST','/listing-reviews/'+target+'/assessment','listing.approve',{version:1,marketPriceCents:'100',assessment:'Synthetic',outcome:'review'}),
  write('POST','/listing-reviews/'+target+'/terms-offer','listing.approve',{version:1,managerCapitalPct:20,investorProfitPct:40,minimumInvestmentCents:'100',reason:'Synthetic'}),
  write('POST','/listing-reviews/'+target+'/decision','listing.approve',{version:1,action:'return',reason:'Synthetic'}),
  read('/configuration/financial-rules','settings.manage'),
  read('/configuration/proposals','settings.manage'),
  read('/configuration/proposals/baseline','settings.manage'),
  read('/configuration/templates/workflow/'+target,'settings.manage'),
  read('/configuration/templates/options','settings.manage'),
  write('POST','/configuration/proposals','settings.manage',{requestId:target,baseId:target,baseRevision:1,changes:{shareholderShareBps:7501},reason:'Synthetic denial',supersedesId:null}),
  write('POST','/configuration/proposals/reconcile','settings.manage',{requestId:target,baseId:target,baseRevision:1,changes:{shareholderShareBps:7501},reason:'Synthetic denial',supersedesId:null}),
  write('POST','/configuration/templates/drafts','settings.manage',{requestId:target,kind:'step',code:'synthetic',name:'Synthetic',subjectType:null,expected:null,items:[{sequence:1,name:'Synthetic Step',plannedDurationDays:1,stageId:null,verificationRequired:false}],reason:'Synthetic denial'}),
  write('POST','/configuration/templates/reconcile','settings.manage',{requestId:target,kind:'step',code:'synthetic',name:'Synthetic',subjectType:null,expected:null,items:[{sequence:1,name:'Synthetic Step',plannedDurationDays:1,stageId:null,verificationRequired:false}],reason:'Synthetic denial'}),
  read('/master-data/products','settings.manage'),
  write('POST','/master-data/products','settings.manage',{code:'synthetic',name:'Synthetic',categoryId:target,unit:'bag',active:true,reason:'Synthetic'}),
  read('/master-data/countries','settings.manage'),
  write('POST','/master-data/countries','settings.manage',{iso2:'ZZ',iso3:'ZZZ',name:'Synthetic',active:true,reason:'Synthetic'}),
  read('/master-data/currencies','settings.manage'),
  write('POST','/master-data/currencies','settings.manage',{code:'ZZZ',name:'Synthetic',minorUnits:2,active:true,reason:'Synthetic'}),
  read('/master-data/ports','settings.manage'),
  write('POST','/master-data/ports','settings.manage',{code:'INSYN',name:'Synthetic',countryId:target,active:true,reason:'Synthetic'}),
  read('/master-data/units','settings.manage'),
  write('POST','/master-data/units','settings.manage',{code:'synthetic',name:'Synthetic',active:true,reason:'Synthetic'}),
  read('/master-data/product-categories','settings.manage'),
  write('POST','/master-data/product-categories/categories','settings.manage',{code:'synthetic',name:'Synthetic',active:true,sortOrder:0,reason:'Synthetic'}),
  write('POST','/master-data/country-restrictions','settings.manage',{countryId:target,restrictionType:'registration',reason:'Synthetic'}),
  write('POST','/master-data/country-restrictions/'+target+'/revoke','settings.manage',{version:1,reason:'Synthetic'}),
  write('POST','/master-data/prohibited-goods','settings.manage',{name:'Synthetic',active:true,reason:'Synthetic'}),
  read('/shareholders','settings.manage'),
  read('/shareholder-candidates','settings.manage'),
  write('PATCH','/shareholders/'+target,'settings.manage',{version:1,active:false,reason:'Synthetic'}),
  write('POST','/shareholders/'+target,'settings.manage',{version:1,status:'suspended',reason:'Synthetic'}),
  write('POST','/shareholders/'+target+'/capital','settings.manage',{kind:'opening_balance',amountCents:'100',effectiveDate:'2026-12-01',reason:'Synthetic'}),
  write('PATCH','/settings/manager-default-exposure','settings.manage',{version:1,exposureLimitCents:'100',reason:'Synthetic'}),
  read('/listings/'+target+'/waiver-assessment?buyerPartyId='+target,'treasury.manage'),
  read('/treasury/overdue','treasury.manage'),
  write('POST','/treasury/requests','treasury.manage',{listingId:target,amountCents:'100',reason:'Synthetic'}),
  read('/treasury/requests/'+target,'treasury.manage'),
  write('POST','/treasury/requests/'+target+'/decision','treasury.manage',{version:1,action:'reject',reason:'Synthetic'}),
  write('POST','/treasury/requests/'+target+'/cancel','treasury.manage',{version:1,reason:'Synthetic'}),
  read('/cancellations','treasury.manage'),
  read('/listings/'+target+'/cancellation','treasury.manage'),
  write('POST','/listings/'+target+'/cancellation','treasury.manage',{version:1,action:'propose',reason:'Synthetic'}),
  read('/reports/treasury-exposure','treasury.manage'),
  read('/withdrawals','treasury.manage'),
  read('/withdrawals/'+target+'/approval-history','treasury.manage'),
  write('POST','/withdrawals/'+target+'/decision','treasury.manage',{version:1,action:'reject',reason:'Synthetic'}),
  write('POST','/expenses/'+target+'/decision','treasury.manage',{version:1,action:'reject',reason:'Synthetic'}),
  read('/bank-accounts','bank.verify'),
  read('/bank-accounts/'+target,'bank.verify'),
  read('/bank-accounts/'+target+'/proof','bank.verify'),
  write('POST','/bank-accounts/'+target+'/decision','bank.verify',{version:1,action:'reject',reason:'Synthetic'}),
  read('/manual-topups/options','treasury.manage'),
  read('/manual-topups/parties?q=synthetic','treasury.manage'),
  write('POST','/manual-topups/proof','treasury.manage',{partyId:target,filename:'proof.pdf',mimeType:'application/pdf',base64:'JVBERi0='}),
  write('POST','/manual-topups','treasury.manage',{partyId:target,amountCents:'100',receivingAccountRef:'SYNTHETIC',bankReference:'SYNTHETIC',payerName:'Synthetic',receivedOn:'2026-12-01',proofDocumentVersionId:target}),
  read('/manual-topups','treasury.manage'),
  read('/manual-topups/'+target,'treasury.manage'),
  read('/manual-topups/funding-requests','treasury.manage'),
  read('/manual-topups/funding-requests/'+target+'/proof','treasury.manage'),
  read('/manual-topups/'+target+'/proof','treasury.manage'),
  write('POST','/manual-topups/'+target+'/decision','treasury.manage',{version:1,action:'approve'}),
  read('/withdrawals/'+target+'/payout','treasury.manage'),
  read('/withdrawals/'+target+'/payout/proof','treasury.manage'),
  write('POST','/withdrawals/'+target+'/payout/proof','treasury.manage',{filename:'proof.pdf',mimeType:'application/pdf',base64:'JVBERi0='}),
  write('POST','/withdrawals/'+target+'/payout','treasury.manage',{version:1,action:'confirm'}),
  read('/manual-topups/reversals','treasury.manage'),
  read('/manual-topups/'+target+'/reversal','treasury.manage'),
  write('POST','/manual-topups/'+target+'/reversal','treasury.manage',{reason:'Synthetic'}),
  write('POST','/manual-topups/reversals/'+target+'/decision','treasury.manage',{version:1,action:'approve'}),
  ...['/investments','/wallet','/transactions','/transactions/'+target,'/statement?from=2026-01-01&to=2026-01-31'].map(path=>read('/investors/'+target+path,'treasury.manage')),
  read('/investments/options','treasury.manage'),
  write('POST','/investments/consent','treasury.manage',{partyId:target,filename:'consent.pdf',mimeType:'application/pdf',base64:'JVBERi0='}),
  write('POST','/investments','treasury.manage',{partyId:target,listingId:target,listingVersionId:target,amountCents:'100',consentSignedOn:'2026-12-01',consentDocumentVersionId:target}),
  read('/investments','treasury.manage'),
  read('/investments/'+target,'treasury.manage'),
  read('/investments/'+target+'/consent','treasury.manage'),
  write('POST','/investments/'+target+'/decision','treasury.manage',{version:1,action:'approve',consentConfirmed:true}),
  read('/identity',null),
  read('/directory',null),
  write('PATCH','/directory/'+target,null,{version:1,action:'grant_role',value:'reviewer',reason:'Synthetic reason'}),
  write('POST','/directory',null,{username:'synthetic',password:'synthetic-password',name:'Synthetic',role:'reviewer',reason:'Synthetic reason'}),
  write('POST','/directory/'+target+'/password',null,{version:1,password:'synthetic-password',reason:'Synthetic reason'}),
  read('/roles',null),
  write('POST','/roles',null,{name:'Synthetic',permissions:['bank.verify'],reason:'Synthetic reason'}),
  write('PATCH','/roles/'+target,null,{version:1,name:'Synthetic',permissions:['bank.verify'],active:true,reason:'Synthetic reason'}),
];
const owner=['application.review','application.approve','listing.review','listing.approve','settings.manage','treasury.manage','bank.verify'];
const reviewer=['application.review','application.approve','listing.review','listing.approve'];
const finance=['treasury.manage','bank.verify'];
const operations=[];
const staff=(permissions)=>({id:actorId,account_type:'staff',party_id:null,permissions});
const verify=async()=>({issuer:config.issuer,subject:'verified-subject',emailVerified:true});
function assertError(res,status,code,label){
  assert.equal(res.statusCode,status,label+' '+res.body);
  const body=res.json();
  assert.equal(body.code,code,label);
  assert.deepEqual(Object.keys(body).sort(),['code','requestId'],label);
  assert.ok(body.requestId,label);
}
async function denyBeforeDomain(name,account,selected,status,code,verifyIdentity=verify,authHeaders=headers){
  let lookups=0,domainCalls=0;
  const pool={
    query:async(sql,args)=>{
      if(sql.includes('FROM users u')){
        lookups++;
        assert.deepEqual(args,[config.issuer,'verified-subject']);
        return account?{rowCount:1,rows:[account]}:{rowCount:0,rows:[]};
      }
      domainCalls++;throw Error('Unexpected domain query');
    },
    connect:async()=>{domainCalls++;throw Error('Unexpected domain transaction');}
  };
  // A fresh app for each batch keeps the route list under the 100-a-minute rate limit.
  for(let start=0;start<selected.length;start+=100){
    const app=await buildApp(config,pool,verifyIdentity);
    try{
      for(const {permission,...route} of selected.slice(start,start+100)){
        assertError(await app.inject({...route,headers:authHeaders}),status,code,name+' '+route.method+' '+route.url);
      }
    }finally{await app.close()}
  }
  assert.equal(domainCalls,0,name+' must not access the domain');
  assert.equal(lookups,status===401?0:selected.length,name+' fresh actor lookup per authenticated request');
}
for(const [role,permissions] of Object.entries({owner,reviewer,operations,finance})){
  const denied=routes.filter(r=>r.permission&&!permissions.includes(r.permission));
  if(denied.length)test(role+' cannot reach other permission domains',()=>denyBeforeDomain(role,staff(permissions),denied,403,'forbidden'));
}
test('customer cannot access staff routes even with all tested staff permissions',()=>
  denyBeforeDomain('customer',{id:actorId,account_type:'customer',party_id:target,permissions:owner},routes,403,'staff_required'));
test('missing authentication cannot reach IAM or financial domain',()=>
  denyBeforeDomain('anonymous',null,routes,401,'authentication_required',verify,{}));
test('inactive or absent account cannot reach any tested staff route',()=>
  denyBeforeDomain('inactive',null,routes,403,'account_not_active'));
test('staff with required MFA but no TOTP cannot reach any tested route',()=>
  denyBeforeDomain('no MFA',staff(owner),routes,403,'staff_mfa_required',
    async()=>({...await verify(),requireStaffMfa:true})));
test('permission changes are resolved again for the same token',async()=>{
  let permissions=['application.review'],domainCalls=0;
  const pool={query:async(sql,args)=>{
    if(sql.includes('FROM users u'))return {rowCount:1,rows:[staff(permissions)]};
    assert.match(sql,/staff_approval_queue/);assert.deepEqual(args,[actorId]);domainCalls++;
    return {rows:[{result:[]}]};
  }};
  const app=await buildApp(config,pool,verify);
  try{
    const route={url:base+'/approvals',headers};
    assert.equal((await app.inject(route)).statusCode,200);
    permissions=[];
    assertError(await app.inject(route),403,'forbidden','revoked permission');
    assert.equal(domainCalls,1);
  }finally{await app.close()}
});
// This deliberately simulates SQLSTATE 42501. It proves actor binding,
// error mapping and rollback, NOT actual database owner/assignment enforcement.
for(const [role,permissions] of Object.entries({reviewer,operations,finance})){
  test(role+' owner-only IAM commands propagate database denial',async()=>{
    const calls=[];
    const query=async(sql,args)=>{
      if(sql.includes('FROM users u'))return {rowCount:1,rows:[staff(permissions)]};
      if(sql.startsWith('BEGIN')||sql==='ROLLBACK'||sql==='COMMIT'){calls.push(sql);return {rows:[]}}
      assert.match(sql,/public\.(owner_staff_(directory|manage)|staff_role_(list|save))/);
      assert.equal(args[0],actorId);
      calls.push(sql.match(/directory|manage|role_list|role_save/)[0]);
      throw Object.assign(Error('synthetic denial'),{code:'42501'});
    };
    const pool={query,connect:async()=>({query,release(){calls.push('release')}})};
    const app=await buildApp(config,pool,verify);
    try{
      assertError(await app.inject({url:base+'/directory',headers}),403,'forbidden',role+' directory');
      assertError(await app.inject({method:'PATCH',url:base+'/directory/'+target,headers,
        payload:{version:1,action:'grant_role',value:'reviewer',reason:'Synthetic reason'}}),403,'forbidden',role+' manage');
      assertError(await app.inject({url:base+'/roles',headers}),403,'forbidden',role+' role list');
      assertError(await app.inject({method:'POST',url:base+'/roles',headers,
        payload:{name:'Synthetic',permissions:['bank.verify'],reason:'Synthetic reason'}}),403,'forbidden',role+' role save');
      assert.deepEqual(calls,['directory','BEGIN ISOLATION LEVEL READ COMMITTED','manage','ROLLBACK','release',
        'role_list','BEGIN ISOLATION LEVEL READ COMMITTED','role_save','ROLLBACK','release']);
    }finally{await app.close()}
  });
}

const period='?from=2026-01-01&until=2026-01-02';
const reason='Synthetic denial fixture';
const versioned={version:1,reason};
// Explicitly enumerate the remaining staff operations. Some commands use
// the current actor's domain capability in SQL rather than a generic staff
// guard. The SQL mock below tests delegation, not the actual role policy.
const delegated=[
  // The database opens every listing to owner, operations and finance, and keeps reviewers to their own.
  read('/listings/'+target,'staff_required'),
  read('/opportunities','staff_required'),
  read('/active-deals','staff_required'),
  read('/shipments','staff_required'),
  read('/deals/'+target,'staff_required'),
  read('/deals/'+target+'/escrow','staff_required'),
  read('/deals/'+target+'/payout','staff_required'),
  write('POST','/deals/'+target+'/payout','staff_required',{revision:0}),
  write('POST','/deals/'+target+'/payout/decision','staff_required',{proposalId:target,candidateHash:'a'.repeat(64),action:'return',reason}),
  write('POST','/deals/'+target+'/payout/payment','staff_required',{proposalId:target}),
  read('/investors','staff_required'),
  read('/investors/hub','staff_required'),
  read('/investors/'+target,'staff_required'),
  read('/deal-brokers','staff_required'),
  read('/deal-brokers/'+target,'staff_required'),
  read('/deal-brokers/'+target+'/documents','staff_required'),
  read('/deal-brokers/'+target+'/bank-accounts','staff_required'),
  read('/deal-brokers/'+target+'/applications','staff_required'),
  read('/deal-brokers/'+target+'/status-history','staff_required'),
  read('/deal-brokers/'+target+'/documents/'+target,'staff_required'),
  read('/deal-brokers/'+target+'/exposure-history','staff_required'),
  write('PATCH','/deal-brokers/'+target+'/exposure','staff_required',{profileVersion:1,roleVersion:1,exposureLimitCents:'100',reason}),
  write('PATCH','/deal-brokers/'+target+'/status','staff_required',{profileVersion:1,roleVersion:1,status:'suspended',reason}),
  read('/audit-log','staff_required'),
  write('POST','/audit-log/export','staff_required',{from:'2026-01-01T00:00:00Z',to:'2026-01-02T00:00:00Z',reason}),
  read('/notifications','staff_required'),
  write('POST','/notifications/'+target+'/read','staff_required'),
  read('/listing-reviews/'+target+'/shareholder','staff_required'),
  write('POST','/listing-reviews/'+target+'/shareholder','staff_required',{version:1,waiverRequested:false,reason}),
  write('POST','/shipment-amendments/'+target+'/decision','sql',{...versioned,action:'reject'}),
  write('POST','/shipment-incidents/'+target+'/decision','sql',{...versioned,action:'reject'}),
  write('POST','/shipment-incidents/'+target+'/execute-zero-writeoff','sql',versioned),
  write('POST','/shipment-incidents/'+target+'/resale-preflight','sql',{version:1,buyerName:'Synthetic',buyerCountryId:target,amountCents:'100',documentVersionId:target}),
  write('POST','/financial-command-outcomes','staff_required',{family:'sales',key:'synthetic',kind:'receipt_decision',targetId:target,payload:{...versioned,action:'confirm'}}),
  read('/overrun/capabilities','staff_required'),
  write('POST','/exports','staff_required',{report:'investors',format:'pdf',rows:1}),
  read('/overrun/discovery','staff_required'),
  write('POST','/expenses/'+target+'/overrun-requests','sql',{expenseVersion:1,reason,documentVersionId:target,quoteDigest:'a'.repeat(64)}),
  write('POST','/overrun-requests/'+target+'/decision','sql',{...versioned,action:'reject'}),
  read('/overrun/commands','staff_required'),
  write('POST','/overrun/commands','staff_required',{key:'synthetic',kind:'decision',targetId:target,payload:{version:1,action:'reject',reason}}),
  write('POST','/overrun/commands/'+target+'/run','staff_required'),
  write('POST','/overrun/commands/'+target+'/abandon','staff_required',versioned),
  write('POST','/sales/'+target+'/confirm','sql',versioned),
  write('POST','/receipts/'+target+'/decision','sql',{...versioned,action:'reject'}),
  write('POST','/sales/'+target+'/shortfalls','sql',{...versioned,documentVersionId:target}),
  write('POST','/shortfalls/'+target+'/decision','sql',{action:'reject',reason}),
  write('POST','/sales/'+target+'/return','sql',versioned),
  read('/listings/'+target+'/sales-summary','sql'),
  read('/sale-receiving-accounts','sql'),
  read('/shipments/'+target+'/reconciliation','sql'),
  read('/sales/'+target+'/payment-exceptions','sql'),
  read('/sales/command-access?kind=invoice&targetId='+target,'staff_required'),
  read('/sales/commands','staff_required'),
  write('POST','/sales/commands','staff_required',{key:'synthetic',kind:'invoice_confirm',targetId:target,payload:versioned}),
  write('POST','/sales/commands/'+target+'/run','staff_required'),
  write('POST','/sales/commands/'+target+'/abandon','staff_required',versioned),
  read('/sales/'+target+'/receiving-accounts','staff_required'),
  read('/proceeds-utilizations/'+target+'/evidence-context','staff_required'),
  read('/listings/'+target+'/settlement-diagnostics','forbidden'),
  read('/reports/treasury-export-jobs','forbidden'),
  write('POST','/reports/treasury-export-jobs','forbidden',{requestKey:target,from:'2026-01-01',until:'2026-01-02'}),
  read('/reports/treasury-export-jobs/'+target,'forbidden'),
  write('POST','/reports/treasury-export-jobs/'+target+'/cancel','forbidden'),
  read('/reports/treasury-export-jobs/'+target+'/download','forbidden'),
  read('/reports/management-overview','forbidden'),
  read('/reports/compliance-overview','forbidden'),
  read('/reports/operations-overview','forbidden'),
  read('/reports/financial-overview','forbidden'),
  read('/reports/treasury-overview','forbidden'),
  read('/reports/financial-activity'+period,'forbidden'),
  read('/reports/treasury-activity'+period,'forbidden'),
  read('/reports/listing-activity'+period,'forbidden'),
  read('/reports/listing-activity.csv'+period,'forbidden'),
  read('/reports/operations-activity'+period,'forbidden'),
  read('/reports/compliance-activity'+period,'forbidden'),
  read('/reports/treasury-activity-full.csv'+period,'forbidden'),
  read('/reports/operations-overdue','staff_required'),
];

test('staff authorization fixture inventory reconciles every registered staff operation',async()=>{
  const fail=async()=>{throw Error('Inventory must not access DB or identity')};
  const app=await buildApp(config,{query:fail,connect:fail},fail);
  try{
    await app.ready();
    const expected=[];
    for(const [path,methods] of Object.entries(app.swagger().paths)){
      if(!path.startsWith(base+'/'))continue;
      const concrete=path.replace(/\{kind\}/g,path.includes('/configuration/templates/')?'workflow':path.includes('/configuration/')?'financial-rules':'product-categories').replace(/\{[^}]+\}/g,target);
      for(const method of Object.keys(methods)){
        if(['get','post','patch','put','delete'].includes(method))expected.push(method.toUpperCase()+' '+concrete);
      }
    }
    const actual=[...routes,...delegated].map(r=>r.method+' '+r.url.split('?')[0]);
    assert.equal(new Set(actual).size,actual.length,'duplicate authorization fixture');
    assert.deepEqual(actual.sort(),expected.sort(),'staff authorization inventory drift');
    console.log('IAM staff authorization inventory: '+actual.length+' operations');
  }finally{await app.close()}
});
test('all remaining staff operations deny anonymous requests',()=>
  denyBeforeDomain('anonymous remaining',null,delegated,401,'authentication_required',verify,{}));
test('all remaining staff operations deny inactive accounts',()=>
  denyBeforeDomain('inactive remaining',null,delegated,403,'account_not_active'));
test('all remaining staff operations deny missing required TOTP',()=>
  denyBeforeDomain('MFA remaining',staff(owner),delegated,403,'staff_mfa_required',
    async()=>({...await verify(),requireStaffMfa:true})));
for(const code of ['staff_required','forbidden']){
  test('remaining explicit staff guards reject customer: '+code,()=>
    denyBeforeDomain('customer remaining',{id:actorId,account_type:'customer',party_id:target,permissions:owner},
      delegated.filter(r=>r.permission===code),403,code));
}
test('SQL-delegated staff commands bind the verified actor and propagate denial without commit',async()=>{
  let calls=0,commits=0;
  const query=async(sql,args)=>{
    if(sql.includes('FROM users u'))return {rowCount:1,rows:[{id:actorId,account_type:'customer',party_id:target,permissions:owner}]};
    if(sql.startsWith('BEGIN')||sql==='ROLLBACK')return {rows:[]};
    if(sql==='COMMIT'){commits++;throw Error('Unexpected commit after SQL denial')}
    assert.match(sql,/^SELECT public\./);
    assert.equal(args[0],actorId);
    calls++;
    throw Object.assign(Error('synthetic SQL denial'),{code:'42501'});
  };
  const app=await buildApp(config,{query,connect:async()=>({query,release(){}})},verify);
  try{
    const selected=delegated.filter(r=>r.permission==='sql');
    for(const {permission,...route} of selected){
      assertError(await app.inject({...route,headers}),403,'forbidden',route.method+' '+route.url);
    }
    assert.equal(calls,selected.length);
    assert.equal(commits,0);
  }finally{await app.close()}
});
