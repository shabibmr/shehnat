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
  read('/listings/'+target,'listing.review'),
  read('/listings/'+target+'/funding-reconciliation','listing.review'),
  read('/listing-reviews/'+target,'listing.review'),
  read('/listing-reviews/'+target+'/documents/'+target,'listing.review'),
  write('POST','/listing-reviews/'+target+'/assessment','listing.approve',{version:1,marketPriceCents:'100',assessment:'Synthetic',outcome:'review'}),
  write('POST','/listing-reviews/'+target+'/terms-offer','listing.approve',{version:1,managerCapitalPct:20,investorProfitPct:40,minimumInvestmentCents:'100',reason:'Synthetic'}),
  write('POST','/listing-reviews/'+target+'/decision','listing.approve',{version:1,action:'return',reason:'Synthetic'}),
  read('/configuration/financial-rules','settings.manage'),
  read('/master-data/product-categories','settings.manage'),
  write('POST','/master-data/product-categories/categories','settings.manage',{code:'synthetic',name:'Synthetic',active:true,sortOrder:0,reason:'Synthetic'}),
  write('POST','/master-data/country-restrictions','settings.manage',{countryId:target,restrictionType:'registration',reason:'Synthetic'}),
  write('POST','/master-data/country-restrictions/'+target+'/revoke','settings.manage',{version:1,reason:'Synthetic'}),
  write('POST','/master-data/prohibited-goods','settings.manage',{name:'Synthetic',active:true,reason:'Synthetic'}),
  read('/shareholders','settings.manage'),
  read('/shareholder-candidates','settings.manage'),
  write('PATCH','/shareholders/'+target,'settings.manage',{version:1,active:false,reason:'Synthetic'}),
  write('POST','/shareholders/'+target,'settings.manage',{version:1,status:'suspended',reason:'Synthetic'}),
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
  write('POST','/withdrawals/'+target+'/decision','treasury.manage',{version:1,action:'reject',reason:'Synthetic'}),
  write('POST','/expenses/'+target+'/decision','treasury.manage',{version:1,action:'reject',reason:'Synthetic'}),
  read('/identity',null),
  read('/directory',null),
  write('PATCH','/directory/'+target,null,{version:1,action:'grant_role',value:'reviewer',reason:'Synthetic reason'}),
];
const owner=['application.review','application.approve','listing.review','listing.approve','settings.manage','treasury.manage'];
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
  const app=await buildApp(config,pool,verifyIdentity);
  try{
    for(const {permission,...route} of selected){
      assertError(await app.inject({...route,headers:authHeaders}),status,code,name+' '+route.method+' '+route.url);
    }
    assert.equal(domainCalls,0,name+' must not access the domain');
    assert.equal(lookups,status===401?0:selected.length,name+' fresh actor lookup per authenticated request');
  }finally{await app.close()}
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
      assert.match(sql,/public\.owner_staff_(directory|manage)/);
      assert.equal(args[0],actorId);
      calls.push(sql.includes('directory')?'directory':'manage');
      throw Object.assign(Error('synthetic denial'),{code:'42501'});
    };
    const pool={query,connect:async()=>({query,release(){calls.push('release')}})};
    const app=await buildApp(config,pool,verify);
    try{
      assertError(await app.inject({url:base+'/directory',headers}),403,'forbidden',role+' directory');
      assertError(await app.inject({method:'PATCH',url:base+'/directory/'+target,headers,
        payload:{version:1,action:'grant_role',value:'reviewer',reason:'Synthetic reason'}}),403,'forbidden',role+' manage');
      assert.deepEqual(calls,['directory','BEGIN ISOLATION LEVEL READ COMMITTED','manage','ROLLBACK','release']);
    }finally{await app.close()}
  });
}
