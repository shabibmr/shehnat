import {test,expect} from '@playwright/test';
const id='00000000-0000-4000-8000-000000000001';
const staff='00000000-0000-4000-8000-000000000002';
const step='00000000-0000-4000-8000-000000000003';
const requestedAt='2026-01-01T00:00:00.000Z';
const me={id:staff,accountType:'staff',partyId:null,permissions:['application.review'],canReopenRegistrations:false};
const identity={id:staff,email:'reviewer@example.invalid',displayName:'Synthetic reviewer',roles:['reviewer']};
const inbox={items:[],nextCursor:null,unreadCount:'0'};
async function shared(route,path){
 if(path==='/api/v1/me'){await route.fulfill({json:me});return true;}
 if(path==='/api/v1/staff/identity'){await route.fulfill({json:identity});return true;}
 if(path==='/api/v1/staff/notifications'){await route.fulfill({json:inbox});return true;}
 if(path==='/api/v1/staff/overrun/capabilities'){await route.fulfill({status:403,json:{code:'forbidden',requestId:'synthetic-capability'}});return true;}
 if(path.startsWith('/api/v1/meta/')){await route.fulfill({json:{items:[]}});return true;}
 return false;
}
async function signIn(page,path='/approvals'){
 await page.goto(path);
 await page.getByLabel('Bearer token').fill('synthetic-token');
 await page.getByRole('button',{name:'Use token'}).click();
}
for(const action of ['approve','return','reject']){
 test('review queue → assigned KYC → '+action,async({page})=>{
  let assigned=false,decided=false;
  let sent,assignment;
  await page.route('**/api/v1/**',async route=>{
   const url=new URL(route.request().url()),p=url.pathname;
   if(await shared(route,p))return;
   const item={id,subject_type:'identity_kyc',status:'pending',current_step_id:step,assigned_to:assigned?staff:null,version:assigned?2:1,requested_at:requestedAt,step_name:'Identity review',applicant_name:'Synthetic applicant'};
   const fulfill=(json,status=200)=>route.fulfill({json,status});
   if(p==='/api/v1/staff/approval-queue'){
    expect(url.searchParams.get('assignment')).toBe('all');
    expect(url.searchParams.get('limit')).toBe('100');
    return fulfill({items:decided?[]:[item],hasMore:false,nextCursor:null});
   }
   if(p==='/api/v1/staff/approvals/'+id+'/actions'&&route.request().method()==='POST'){
    assignment=route.request().postDataJSON();assigned=true;
    return fulfill({...item,assigned_to:staff,version:2});
   }
   if(p==='/api/v1/staff/kyc/'+id)return fulfill({applicationId:id,revision:1,version:2,displayName:'Synthetic applicant',submission:{},documents:[],checks:[]});
   if(p==='/api/v1/staff/kyc/'+id+'/decision'&&route.request().method()==='POST'){
    sent=route.request().postDataJSON();decided=true;return fulfill({version:3});
   }
   return fulfill({code:'not_found',requestId:'test-unexpected'},404);
  });
  await signIn(page);
  await page.getByRole('button',{name:/Assign .* to me/}).click();
  await page.getByRole('link',{name:/Open review/}).click();
  expect(assignment).toMatchObject({version:1,action:'assign'});
  const labels={approve:'Approve',return:'Return for changes',reject:'Reject'};
  await page.getByRole('radio',{name:labels[action],exact:true}).check();
  const confirm=page.getByRole('button',{name:/Confirm:/});
  if(action!=='approve'){
   await expect(confirm).toBeDisabled();
   await page.getByLabel('Reason (required)').fill('Synthetic reason');
  }
  await confirm.click();
  await expect(page.getByText('No requests match these filters on this page.')).toBeVisible();
  expect(sent).toEqual({version:2,action,...(action==='approve'?{}:{reason:'Synthetic reason'})});
 });
}
test('queue failure exposes a sanitized support reference',async({page})=>{
 await page.route('**/api/v1/**',async route=>{
  const p=new URL(route.request().url()).pathname;
  if(await shared(route,p))return;
  if(p==='/api/v1/staff/approval-queue')return route.fulfill({status:403,json:{code:'forbidden',requestId:'synthetic-request'}});
  return route.fulfill({status:404,json:{code:'not_found',requestId:'test-unexpected'}});
 });
 await signIn(page);
 await expect(page.getByRole('alert')).toContainText('Reference: synthetic-request');
 await page.getByRole('button',{name:'Show support reference'}).click();
 await expect(page.getByLabel('Copy this reference when contacting support')).toHaveValue('SHEHNAT Admin — HTTP 403; request ID: synthetic-request');
});


// All responses below are synthetic and intercepted by the existing local
// Playwright development harness. No live service or financial command is used.
const shipmentId='00000000-0000-4000-8000-000000000011';
const addedId='00000000-0000-4000-8000-000000000012';
const evidenceId='00000000-0000-4000-8000-000000000013';
async function amendedShipment(page,{operations=true,revision=3,invalidReceipt=false}={}){
 const commands=[];
 let version=2,stepStatus='in_progress';
 const listingPath='/listings/'+id,shipmentPath='/api/v1/shipments/'+shipmentId;
 await page.route('**/api/v1/**',async route=>{
  const p=new URL(route.request().url()).pathname;
  const reply=json=>route.fulfill({json});
  if(p==='/api/v1/me')return reply({...me,permissions:['listing.review']});
  if(p==='/api/v1/staff/overrun/capabilities')return reply({operations,finance:false});
  if(await shared(route,p))return;
  if(p==='/api/v1/staff/listings/'+id)return reply({
   listing:{id,status:'live',listing_number:'SYN-001'},
   plan:{name:'Amended listing',revision:1,category_id:id,origin_country_id:id,destination_country_id:id,
    funding_target_cents:'100',expected_sale_cents:'120',manager_capital_pct:'10',investor_profit_pct:'50',minimum_investment_cents:'10',cycle_days:5},
   parties:[],shipments:[{id:shipmentId,shipment_number:1,name:'Amended shipment',planned_start_days:0,
    expected_goods_cost_cents:'100',expected_sale_cents:'120',items:[],steps:[]}]
  });
  if(p===shipmentPath+'/execution'){
   if(route.request().method()==='POST'){
    commands.push(route.request().postDataJSON());
    if(invalidReceipt)return reply({shipmentId:id,version:3,derivedStage:1});
    version++;stepStatus='done';
    return reply({shipmentId,version,derivedStage:1});
   }
   return reply({shipmentId,version,planRevision:3,operationsTakeover:true,derivedStage:0,history:[],
    steps:[
     {id:step,name:'Skipped predecessor',effective_sequence_no:1,effective_owner_kind:'operations',
      effective_owner_user_id:null,status:'skipped',verification_required:false,completed_by:null},
     {id:addedId,name:'Added inspection',sequence_no:8,owner_kind:'manager',owner_user_id:staff,
      effective_sequence_no:2,effective_owner_kind:'manager',effective_owner_user_id:null,
      status:stepStatus,verification_required:true,completed_by:stepStatus==='done'?staff:null}
    ]});
  }
  if(p===shipmentPath+'/amendments')return reply({shipmentId,planRevision:revision,effectiveCycleDays:5,
   operationsTakeover:true,schedule:null,stepSchedule:[],executionEnabled:false,
   effectivePlan:{steps:[{id:step,name:'Skipped predecessor',sequenceNo:1,ownerKind:'operations',
    ownerUserId:null,durationDays:0,costCents:'0',requiredDocuments:[]},
    {id:addedId,name:'Added inspection',sequenceNo:2,ownerKind:'manager',ownerUserId:null,
     durationDays:1,costCents:'0',requiredDocuments:['inspection_report']}]},
   items:[],incidents:[],hasMore:false,incidentsHasMore:false});
  if(p===shipmentPath+'/expenses')return reply({items:[],paidCents:'0',hasMore:false,executionEnabled:false});
  return route.fulfill({status:404,json:{code:'not_found',requestId:'test-unexpected'}});
 });
 await signIn(page,listingPath);
 await page.getByRole('button',{name:'Load execution and expenses'}).click();
 await expect(page.getByText(/Execution version 2 · Effective plan revision 3/)).toBeVisible();
 await expect(page.getByRole('heading',{name:'Effective plan and schedule'})).toBeVisible();
 return commands;
}

test('effective added Step completion requires current evidence and a matching receipt',async({page})=>{
 const commands=await amendedShipment(page);
 await page.getByRole('button',{name:'Review complete',exact:true}).click();
 const confirm=page.getByRole('button',{name:'Confirm transition',exact:true});
 await expect(confirm).toBeDisabled();
 await page.getByLabel('inspection_report (required)',{exact:true}).fill(evidenceId);
 await expect(confirm).toBeEnabled();
 await confirm.click();
 await expect(page.getByText(/Execution version 3 · Effective plan revision 3/)).toBeVisible();
 await expect(confirm).toHaveCount(0);
 expect(commands).toEqual([{version:2,action:'complete',stepId:addedId,evidence:[{documentType:'inspection_report',documentVersionId:evidenceId}]}]);
});

test('read-only staff cannot submit an execution transition',async({page})=>{
 const commands=await amendedShipment(page,{operations:false});
 await expect(page.getByText('Execution controls are unavailable without a current operations capability.')).toBeVisible();
 await expect(page.getByRole('button',{name:'Review complete',exact:true})).toHaveCount(0);
 expect(commands).toEqual([]);
});

test('mismatched effective plan revision blocks completion',async({page})=>{
 const commands=await amendedShipment(page,{revision:2});
 await page.getByRole('button',{name:'Review complete',exact:true}).click();
 await expect(page.getByText('Current effective Step requirements unavailable; completion is blocked.')).toBeVisible();
 await expect(page.getByRole('button',{name:'Confirm transition',exact:true})).toBeDisabled();
 expect(commands).toEqual([]);
});

test('a foreign shipment receipt is not treated as successful completion',async({page})=>{
 const commands=await amendedShipment(page,{invalidReceipt:true});
 await page.getByRole('button',{name:'Review complete',exact:true}).click();
 await page.getByLabel('inspection_report (required)',{exact:true}).fill(evidenceId);
 await page.getByRole('button',{name:'Confirm transition',exact:true}).click();
 await expect(page.getByRole('alert').filter({hasText:'The server could not be reached.'})).toBeVisible();
 await expect(page.getByRole('button',{name:'Confirm transition',exact:true})).toBeVisible();
 await expect(page.getByText(/Execution version 2 · Effective plan revision 3/)).toBeVisible();
 expect(commands).toHaveLength(1);
});
