import {test,expect} from '@playwright/test';
const id='00000000-0000-4000-8000-000000000001';
const staff='00000000-0000-4000-8000-000000000002';
const step='00000000-0000-4000-8000-000000000003';
const requestedAt='2026-01-01T00:00:00.000Z';
const me={id:staff,accountType:'staff',partyId:null,permissions:['application.review'],canReopenRegistrations:false};
const identity={id:staff,email:'reviewer@example.invalid',username:null,displayName:'Synthetic reviewer',roles:['reviewer'],roleNames:['reviewer']};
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
test('registration history opens older actions and returns to the latest page',async({page})=>{
 const cursor='00000000-0000-4000-8000-000000000004';
 const older='00000000-0000-4000-8000-000000000005';
 const requests=[];
 await page.route('**/api/v1/**',async route=>{
  const url=new URL(route.request().url()),path=url.pathname;
  if(await shared(route,path))return;
  if(path==='/api/v1/staff/kyc/'+id)return route.fulfill({json:{applicationId:id,revision:1,version:2,displayName:'Synthetic applicant',submission:{},documents:[],checks:[]}});
  if(path==='/api/v1/staff/approvals/'+id+'/history'){
   const before=url.searchParams.get('before');requests.push(before);
   const item={id:before?older:cursor,step_id:step,actor_id:staff,action:'assign',assignee_id:staff,reason:before?'Older recorded action':'Latest recorded action',created_at:requestedAt};
   return route.fulfill({json:{items:[item],hasMore:!before,nextCursor:before?null:cursor,status:'pending',version:2}});
  }
  return route.fulfill({status:404,json:{code:'not_found',requestId:'history-fixture'}});
 });
 await signIn(page,'/kyc/'+id);
 await page.getByRole('button',{name:'Show history'}).click();
 await expect(page.getByText('Latest recorded action')).toBeVisible();
 await page.getByRole('button',{name:'Older actions'}).click();
 await expect(page.getByText('Older recorded action')).toBeVisible();
 await expect(page.getByRole('button',{name:'Older actions'})).toHaveCount(0);
 await page.getByRole('button',{name:'Newer actions'}).click();
 await expect(page.getByText('Latest recorded action')).toBeVisible();
 expect(requests).toEqual([null,cursor,null]);
});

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
const eligibleId='00000000-0000-4000-8000-000000000014';
const proposalId='00000000-0000-4000-8000-000000000015';
const expenseProofId='00000000-0000-4000-8000-000000000016';
const expenseProposalId='00000000-0000-4000-8000-000000000017';
async function amendedShipment(page,{operations=true,revision=3,invalidReceipt=false,pendingStep=false,assigneeMismatch=false,existingEvidence=false,loseUploadResponse=false,scannerReject=false,trace}={}){
 const commands=[],uploads=[],proposals=[],assigneeReads=[],expenseUploads=[],expenseProposals=[];
 if(trace)Object.assign(trace,{uploads,proposals,assigneeReads,expenseUploads,expenseProposals});
 let version=2,stepStatus=pendingStep?'pending':'in_progress',stored=existingEvidence,expenseStored=false;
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
  const scoped=shipmentPath+'/steps/'+addedId;
  if(p===scoped+'/eligible-assignees'){
   const query=new URL(route.request().url()).searchParams;
   assigneeReads.push(Object.fromEntries(query));expect(query.get('planRevision')).toBe('3');expect(query.get('executionVersion')).toBe(String(version));expect(query.get('limit')).toBe('50');
   return reply({shipmentId,stepId:assigneeMismatch?step:addedId,planRevision:3,executionVersion:version,ownerKind:'manager',currentAssignee:null,canClear:false,items:[{id:eligibleId,displayName:'Eligible Broker'}],hasMore:false});
  }
  if(p===scoped+'/evidence'){
   if(route.request().method()==='POST'){
    const body=route.request().postDataJSON();uploads.push(body);
    expect(body).toMatchObject({planRevision:3,executionVersion:2,documentType:'inspection_report',mimeType:'application/pdf'});
    if(scannerReject)return route.fulfill({status:422,json:{code:'unsafe_document',requestId:'synthetic-scanner'}});
    const replayed=stored;stored=true;
    if(loseUploadResponse&&uploads.length===1)return route.abort('failed');
    return route.fulfill({status:replayed?200:201,json:{shipmentId,stepId:addedId,documentType:'inspection_report',documentVersionId:evidenceId,scanStatus:'clean',replayed}});
   }
   const query=new URL(route.request().url()).searchParams;
   expect(query.get('planRevision')).toBe('3');expect(query.get('executionVersion')).toBe(String(version));
   return reply({shipmentId,stepId:addedId,planRevision:3,executionVersion:version,requirements:[{documentType:'inspection_report',required:true}],items:stored?[{documentVersionId:evidenceId,documentType:'inspection_report',filename:'inspection.pdf',mimeType:'application/pdf',sizeBytes:'15',uploadedAt:requestedAt}]:[],hasMore:false});
  }
  if(p===shipmentPath+'/amendments'&&route.request().method()==='POST'){
   proposals.push({body:route.request().postDataJSON(),key:route.request().headers()['idempotency-key']});
   return route.fulfill({status:201,json:{id:proposalId,status:'proposed',version:1,replayed:false,financeRequired:false}});
  }
  if(p===shipmentPath+'/amendments')return reply({shipmentId,planRevision:revision,effectiveCycleDays:5,
   operationsTakeover:true,schedule:null,stepSchedule:[],executionEnabled:false,
   effectivePlan:{steps:[{id:step,name:'Skipped predecessor',sequenceNo:1,ownerKind:'operations',
    ownerUserId:null,durationDays:0,costCents:'0',requiredDocuments:[]},
    {id:addedId,name:'Added inspection',sequenceNo:2,ownerKind:'manager',ownerUserId:null,
     durationDays:1,costCents:'0',requiredDocuments:['inspection_report']}]},
   items:[],incidents:[],hasMore:false,incidentsHasMore:false});
  if(p===shipmentPath+'/expense-evidence'){
   if(route.request().method()==='POST'){
    expenseUploads.push(route.request().postDataJSON());
    const replayed=expenseStored;expenseStored=true;
    return route.fulfill({status:replayed?200:201,json:{shipmentId,documentVersionId:expenseProofId,scanStatus:'clean',replayed}});
   }
   return reply({shipmentId,items:expenseStored?[{documentVersionId:expenseProofId,filename:'expense.pdf',mimeType:'application/pdf',sizeBytes:'12',uploadedAt:requestedAt}]:[],hasMore:false});
  }
  if(p===shipmentPath+'/expenses'){
   if(route.request().method()==='POST'){
    expenseProposals.push({body:route.request().postDataJSON(),key:route.request().headers()['idempotency-key']});
    return route.fulfill({status:201,json:{id:expenseProposalId,status:'proposed',version:1,replayed:false}});
   }
   return reply({items:[],paidCents:'0',hasMore:false,executionEnabled:false});
  }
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

test('eligible assignee selection submits only the reviewed scoped candidate',async({page})=>{
 const trace={};
 const commands=await amendedShipment(page,{pendingStep:true,trace});
 const form=page.getByRole('region',{name:'Amendment proposal'});
 await form.getByLabel('Pending Step').selectOption(addedId);
 await form.getByLabel('Change',{exact:true}).selectOption('assigned_user');
 const picker=form.getByLabel('Current eligible assignees');
 await expect(picker).toBeEnabled();
 await expect(picker.locator('option')).toHaveCount(2);
 await expect(picker.locator('option').filter({hasText:'Eligible Broker'})).toHaveAttribute('value',eligibleId);
 await picker.selectOption(eligibleId);
 await form.getByLabel('Reason',{exact:true}).fill('Assign eligible Broker');
 await form.getByLabel('Clean evidence document version UUID').fill(evidenceId);
 await form.getByLabel('Confirm this proposal and its evidence').check();
 await form.getByRole('button',{name:'Submit proposal',exact:true}).click();
 await expect(form.getByRole('status')).toContainText(proposalId);
 expect(trace.proposals).toHaveLength(1);
 expect(trace.proposals[0].body).toEqual({stepId:addedId,planRevision:3,executionVersion:2,kind:'assigned_user',value:eligibleId,reason:'Assign eligible Broker',documentVersionId:evidenceId});
 expect(trace.proposals[0].key).toMatch(/^[0-9a-f-]{36}$/i);
 expect(commands).toEqual([]);
});

test('foreign assignee discovery fails closed and never submits a proposal',async({page})=>{
 const trace={};await amendedShipment(page,{pendingStep:true,assigneeMismatch:true,trace});
 const form=page.getByRole('region',{name:'Amendment proposal'});
 await form.getByLabel('Pending Step').selectOption(addedId);
 await form.getByLabel('Change',{exact:true}).selectOption('assigned_user');
 await expect(form.getByRole('alert')).toBeVisible();
 await expect(form.getByLabel('Current eligible assignees')).toBeDisabled();
 await form.getByLabel('Reason',{exact:true}).fill('No authoritative candidate');
 await form.getByLabel('Clean evidence document version UUID').fill(evidenceId);
 await expect(form.getByRole('button',{name:'Submit proposal',exact:true})).toBeDisabled();
 expect(trace.proposals).toEqual([]);
});

test('selecting discovered clean Step evidence does not upload or transition until confirmation',async({page})=>{
 const trace={};const commands=await amendedShipment(page,{existingEvidence:true,trace});
 await page.getByRole('button',{name:'Review complete',exact:true}).click();
 const panel=page.getByRole('group',{name:'Step-scoped evidence discovery and upload'});
 const confirm=page.getByRole('button',{name:'Confirm transition',exact:true});
 await expect(confirm).toBeDisabled();
 await panel.getByRole('button',{name:'Use clean evidence'}).click();
 await expect(page.getByLabel('inspection_report (required)',{exact:true})).toHaveValue(evidenceId);
 expect(trace.uploads).toEqual([]);expect(commands).toEqual([]);
 await confirm.click();
 await expect(page.getByText(/Execution version 3 · Effective plan revision 3/)).toBeVisible();
 expect(commands).toEqual([{version:2,action:'complete',stepId:addedId,evidence:[{documentType:'inspection_report',documentVersionId:evidenceId}]}]);
});

test('Step evidence recovery survives reload, rejects changed content, and reuses the same request key',async({page})=>{
 const trace={};const commands=await amendedShipment(page,{loseUploadResponse:true,trace});
 await page.getByRole('button',{name:'Review complete',exact:true}).click();
 const panel=page.getByRole('group',{name:'Step-scoped evidence discovery and upload'});
 const file={name:'inspection.pdf',mimeType:'application/pdf',buffer:Buffer.from('%PDF-synthetic1')};
 await panel.getByLabel('Required document type').selectOption('inspection_report');
 await panel.getByLabel('Step evidence file').setInputFiles(file);
 await panel.getByRole('button',{name:'Upload and scan',exact:true}).click();
 await expect(panel.getByRole('alert')).toBeVisible();
 expect(trace.uploads).toHaveLength(1);
 const saved=await page.evaluate(()=>Object.entries(sessionStorage).filter(([k])=>k.includes('step-evidence:')).map(([,v])=>JSON.parse(v)));
 expect(saved).toHaveLength(1);expect(saved[0].requestKey).toBe(trace.uploads[0].requestKey);expect(saved[0].sha256).toMatch(/^[0-9a-f]{64}$/);expect(saved[0]).not.toHaveProperty('base64');
 await page.reload();
 await page.getByRole('button',{name:'Load execution and expenses'}).click();
 await page.getByRole('button',{name:'Review complete',exact:true}).click();
 await expect(panel.getByText(/Reselect the saved file to recover/)).toBeVisible();
 await panel.getByLabel('Step evidence file').setInputFiles({...file,buffer:Buffer.from('%PDF-synthetic2')});
 await panel.getByRole('button',{name:'Recover same upload',exact:true}).click();
 await expect(panel.getByRole('alert')).toBeVisible();
 expect(trace.uploads).toHaveLength(1);
 await panel.getByRole('button',{name:'Clear local file',exact:true}).click();
 await panel.getByLabel('Step evidence file').setInputFiles(file);
 await panel.getByRole('button',{name:'Recover same upload',exact:true}).click();
 await expect(page.getByLabel('inspection_report (required)',{exact:true})).toHaveValue(evidenceId);
 expect(trace.uploads).toHaveLength(2);expect(trace.uploads[1]).toEqual(trace.uploads[0]);
 expect(await page.evaluate(()=>Object.keys(sessionStorage).filter(k=>k.includes('step-evidence:')))).toEqual([]);
 expect(commands).toEqual([]);
});

test('scanner rejection never selects evidence or authorizes a completion',async({page})=>{
 const trace={};const commands=await amendedShipment(page,{scannerReject:true,trace});
 await page.getByRole('button',{name:'Review complete',exact:true}).click();
 const panel=page.getByRole('group',{name:'Step-scoped evidence discovery and upload'});
 await panel.getByLabel('Required document type').selectOption('inspection_report');
 await panel.getByLabel('Step evidence file').setInputFiles({name:'inspection.pdf',mimeType:'application/pdf',buffer:Buffer.from('%PDF-synthetic')});
 await panel.getByRole('button',{name:'Upload and scan',exact:true}).click();
 await expect(panel.getByRole('alert')).toContainText('Reference: synthetic-scanner');
 await expect(page.getByLabel('inspection_report (required)',{exact:true})).toHaveValue('');
 await expect(page.getByRole('button',{name:'Confirm transition',exact:true})).toBeDisabled();
 expect(trace.uploads).toHaveLength(1);expect(commands).toEqual([]);
});

test('scoped expense evidence upload remains nonfinancial until explicit unplanned expense proposal',async({page})=>{
 const trace={};const commands=await amendedShipment(page,{trace});
 const form=page.getByRole('region',{name:'Unplanned expense proposal'});
 const panel=form.getByRole('group',{name:'Shipment-scoped expense evidence'});
 await panel.getByLabel('Expense evidence file').setInputFiles({name:'expense.pdf',mimeType:'application/pdf',buffer:Buffer.from('%PDF-expense')});
 await panel.getByRole('button',{name:'Upload and scan expense evidence'}).click();
 await expect(form.getByLabel('Clean expense evidence version UUID')).toHaveValue(expenseProofId);
 expect(trace.expenseUploads).toHaveLength(1);expect(trace.expenseProposals).toEqual([]);expect(commands).toEqual([]);
 await form.getByLabel('Active expense category UUID').fill(id);
 await form.getByLabel('Description',{exact:true}).fill('Synthetic unplanned cost');
 await form.getByLabel('Amount (USD)').fill('1.25');
 await form.getByLabel('Confirm expense proposal, category and evidence').check();
 await form.getByRole('button',{name:'Submit proposal',exact:true}).click();
 await expect(form.getByRole('status')).toContainText(expenseProposalId);
 expect(trace.expenseProposals).toHaveLength(1);
 expect(trace.expenseProposals[0].body).toEqual({categoryId:id,kind:'unplanned',description:'Synthetic unplanned cost',amountCents:'125',documentVersionId:expenseProofId});
 expect(trace.expenseProposals[0].key).toMatch(/^[0-9a-f-]{36}$/i);
 expect(commands).toEqual([]);
});
