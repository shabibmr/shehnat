import {test,expect} from '@playwright/test';
import {readFileSync} from 'node:fs';
import {setTimeout as delay} from 'node:timers/promises';
import {execFileSync} from 'node:child_process';
import {token} from '../identity.mjs';
const listings=JSON.parse(readFileSync(new URL('../.state/listings.json',import.meta.url)));
const records=JSON.parse(readFileSync(new URL('../.state/records.json',import.meta.url)));
function dbScalar(sql){
 return execFileSync('psql',['postgresql://adm006_owner:adm006-disposable-owner@127.0.0.1:55418/adm006_browser','-X','-At','-v','ON_ERROR_STOP=1','-c',sql],{encoding:'utf8'}).trim();
}
function requestRow(page,id){return page.getByRole('row').filter({has:page.getByRole('cell',{name:id,exact:true})});}
function uuid(value){if(!/^[0-9a-f-]{36}$/i.test(value))throw Error('Invalid fixture UUID');return "'"+value+"'::uuid";}
// All browser traffic and API calls share the production 100/minute limiter on loopback.
// Pace pairs of scenarios rather than changing the production limiter or retrying mutations.
let scenarioNumber=0;
test.beforeEach(async({},info)=>{
 info.setTimeout(120000);
 if(scenarioNumber++%2===0)await delay(61000);
});
const auth=subject=>({Authorization:'Bearer '+token(subject)});
async function getJson(page,subject,path){
 const r=await page.request.get(path,{headers:auth(subject)});
 expect(r.status()).toBe(200);
 return r.json();
}
async function command(page,subject,path,data,status=200){
 const r=await page.request.post(path,{headers:auth(subject),data});
 expect(r.status()).toBe(status);
 return r.json();
}
async function login(page,subject,overrides={}){
 await page.goto('/approvals');
 await page.getByLabel('Bearer token').fill(token(subject,overrides));
 await page.getByRole('button',{name:'Use token'}).click();
}
test('real owner identity and settings; sign out',async({page})=>{
 await login(page,'owner');
 await expect(page.getByRole('heading',{name:'Review queue'})).toBeVisible();
 await page.getByRole('link',{name:'Settings',exact:true}).click();
 await expect(page.getByRole('heading',{name:'Settings',exact:true})).toBeVisible();
 await expect(page.getByText('platform.base_currency',{exact:true})).toBeVisible();
 await page.getByRole('button',{name:'Sign out'}).click();
 await expect(page.getByRole('heading',{name:'Shehnat Admin'})).toBeVisible();
});
test('customer and suspended staff denied',async({page})=>{
 await login(page,'investor');await expect(page.getByRole('alert')).toContainText('not a staff account');
 await login(page,'suspended');await expect(page.getByRole('alert')).toBeVisible();
 await expect(page.getByRole('navigation',{name:'Main'})).toHaveCount(0);
});
test('actual signed stale token rejected and reviewer denied settings',async({page})=>{
 await login(page,'reviewer-a',{iat:Math.floor(Date.now()/1000)-1000});
 await expect(page.getByRole('alert')).toBeVisible();
 await login(page,'reviewer-a');
 await expect(page.getByRole('heading',{name:'Review queue'})).toBeVisible();
 await expect(page.getByRole('link',{name:'Settings',exact:true})).toHaveCount(0);
 const denied=await page.request.get('/api/v1/staff/settings',{headers:{Authorization:'Bearer '+token('reviewer-a')}});
 expect(denied.status()).toBe(403);
 for(const overrides of [{iss:'https://foreign.invalid'},{aud:'foreign'},{exp:Math.floor(Date.now()/1000)-1},{firebase:{}}]){
  const r=await page.request.get('/api/v1/me',{headers:{Authorization:'Bearer '+token('reviewer-a',overrides)}});
  expect(r.status()).toBe(overrides.firebase?403:401);
 }
 const malformed=await page.request.get('/api/v1/me',{headers:{Authorization:'Bearer malformed'}});
 expect(malformed.status()).toBe(401);
});
test('reviewer assigns real KYC request and opens submitted details',async({page})=>{
 await login(page,'reviewer-a');
 const row=requestRow(page,records.kyc.id);
 await expect(row).toHaveCount(1);
 await expect(row).toContainText('Unassigned');
 const request=(await getJson(page,'reviewer-a','/api/v1/staff/approval-queue?type=identity_kyc&assignment=unassigned')).items.find(r=>r.id===records.kyc.id);
 expect(request).toBeTruthy();
 expect(request.applicant_name).toBeTruthy();
 expect(request.step_name).toBeTruthy();
 expect(Number.isFinite(Date.parse(request.requested_at))).toBe(true);
 await page.getByLabel('Request type').selectOption('identity_kyc');
 await page.getByLabel('Assignment').selectOption('unassigned');
 await expect(row).toHaveCount(1);
 await expect(row).toContainText(request.applicant_name);
 await expect(row).toContainText(request.step_name);
 await page.getByRole('button',{name:'Clear filters'}).click();
 const [a,b]=await Promise.all(['reviewer-a','reviewer-b'].map(subject=>getJson(page,subject,'/api/v1/me')));
 const path='/api/v1/staff/approvals/'+records.kyc.id+'/actions';
 const outcomes=await Promise.all([['reviewer-a',a],['reviewer-b',b]].map(([subject,me])=>page.request.post(path,{headers:auth(subject),data:{action:'assign',assigneeId:me.id,version:request.version}})));
 expect(outcomes.filter(r=>r.status()===200)).toHaveLength(1);
 expect(outcomes.filter(r=>[403,409].includes(r.status()))).toHaveLength(1);
 const winner=outcomes[0].status()===200?'reviewer-a':'reviewer-b';
 const assigned=(await getJson(page,winner,'/api/v1/staff/approvals')).items.find(r=>r.id===records.kyc.id);
 expect(assigned.assigned_to).toBe(winner==='reviewer-a'?a.id:b.id);
 await command(page,winner,path,{action:'unassign',version:assigned.version});
 await page.getByRole('button',{name:'Refresh',exact:true}).click();
 await expect(row).toContainText('Unassigned');
 await row.getByRole('button',{name:/Assign .* to me/i}).click();
 await expect(row).toContainText('You');
 await row.getByRole('link',{name:/Open review/}).click();
 await expect(page.getByRole('heading',{name:/Identity review:/})).toBeVisible();
 await expect(page.getByRole('heading',{name:'Compliance checks'})).toBeVisible();
 const response=await page.request.get('/api/v1/staff/kyc/'+records.kyc.id+'/documents/'+records.kyc.docs[0],{headers:{Authorization:'Bearer '+token('reviewer-a')}});
 expect(response.status()).toBe(200);expect((await response.body()).subarray(0,5).toString()).toBe('%PDF-');
 const denied=await page.request.get('/api/v1/staff/kyc/'+records.kyc.id+'/documents/'+records.kyc.docs[0],{headers:{Authorization:'Bearer '+token('reviewer-b')}});
 expect(denied.status()).toBe(403);
 expect(dbScalar("SELECT u.oidc_subject FROM approval_requests r JOIN users u ON u.id=r.assigned_to WHERE r.id="+uuid(records.kyc.id))).toBe('reviewer-a');
 // Exercise a single client transport failure, then retry against the actual backend.
 // The recovery request is not intercepted or mocked.
 const detail=await getJson(page,'reviewer-a','/api/v1/staff/kyc/'+records.kyc.id);
 const photo=detail.documents.find(d=>d.document_type==='photo_id');
 expect(photo).toBeTruthy();
 expect(records.kyc.docs).toContain(photo.id);
 const evidencePath='/api/v1/staff/kyc/'+records.kyc.id+'/documents/'+photo.id;
 const evidenceCard=page.locator('section.card').filter({has:page.getByRole('heading',{name:'Documents',exact:true})});
 const evidenceButton=evidenceCard.getByRole('button',{name:'Open Photo id',exact:true});
 const alert=evidenceCard.getByRole('alert');
 const downloads=()=>dbScalar("SELECT count(*) FROM document_access_logs WHERE document_version_id="+uuid(photo.id)+" AND action='download'");
 const before=Number(downloads());
 const match=request=>request.method()==='GET'&&new URL(request.url()).pathname===evidencePath;
 const routeMatch=url=>url.pathname===evidencePath;
 let intercepted=0;
 await page.route(routeMatch,async route=>{expect(match(route.request())).toBe(true);intercepted++;await route.abort('failed');},{times:1});
 const failed=page.waitForEvent('requestfailed',match);
 await evidenceButton.click();
 const failure=await failed;
 expect(failure.failure()?.errorText).toBeTruthy();
 expect(intercepted).toBe(1);
 await expect(alert).toHaveText(/^Error\s+The server could not be reached\.$/);
 expect(Number(downloads())).toBe(before);
 await page.unroute(routeMatch);
 // Observe the actual application Blob at the viewer handoff, not DevTools'
 // response-body cache. Do not stub fetch, response.blob, URL creation or navigation.
 await page.evaluate(()=>{
  const original=URL.createObjectURL;
  window.__adm006Evidence=null;
  URL.createObjectURL=function(blob){
   const url=original.call(URL,blob);
   if(blob instanceof Blob){
    URL.createObjectURL=original;
    window.__adm006Evidence=blob.arrayBuffer().then(bytes=>({type:blob.type,size:blob.size,bytes:Array.from(new Uint8Array(bytes))}));
   }
   return url;
  };
 });
 const download=page.waitForResponse(r=>match(r.request()));
 await evidenceButton.click();
 const recovered=await download;
 expect(recovered.status()).toBe(200);
 await expect.poll(()=>page.evaluate(()=>window.__adm006Evidence!==null)).toBe(true);
 const actual=await page.evaluate(()=>window.__adm006Evidence);
 const expected=Buffer.from('%PDF-1.4\nSynthetic ADM006 evidence\n%%EOF\n');
 expect(actual.type).toBe('application/pdf');
 expect(actual.size).toBe(expected.length);
 expect(Buffer.from(actual.bytes)).toEqual(expected);
 expect(Buffer.from(actual.bytes)).toEqual(await response.body());
 expect(recovered.headers()['cache-control']).toBe('no-store');
 expect(Number(downloads())).toBe(before+1);
 await expect(alert).toHaveCount(0);
 // Exercise the actual private preview and scoped review history, separately
 // from the original open/download journey and its byte-level assertions.
 await evidenceCard.getByRole('button',{name:'Preview Photo id',exact:true}).click();
 const frame=page.locator('iframe[title="PDF preview: Photo id"]');
 await expect(frame).toHaveCount(1);
 await expect(frame).toHaveAttribute('sandbox','');
 await expect(frame).toHaveAttribute('src',/^blob:/);
 await evidenceCard.getByRole('button',{name:'Close preview: Photo id',exact:true}).click();
 await expect(frame).toHaveCount(0);
 await page.getByRole('button',{name:'Show history',exact:true}).click();
 const history=page.locator('section.card').filter({has:page.getByRole('heading',{name:'Review history',exact:true})});
 await expect(history).toContainText('Assign');
 await page.getByRole('button',{name:'Hide history',exact:true}).click();
 await expect(history.getByText('Request status:',{exact:false})).toHaveCount(0);

});

test('real Broker registration and evidence',async({page})=>{
 await login(page,'reviewer-b');
 const row=requestRow(page,records.brokerReview.id);
 await expect(row).toContainText('Unassigned');
 await row.getByRole('button',{name:/Assign .* to me/i}).click();
 await expect(row).toContainText('You');
 await row.getByRole('link',{name:/Open review/}).click();
 await expect(page.getByRole('heading',{name:/Deal Broker registration: ADM006 Individual Trader/})).toBeVisible();
 await expect(page.getByRole('heading',{name:'Trading evidence'})).toBeVisible();
 const response=await page.request.get('/api/v1/staff/manager-applications/'+records.brokerReview.id+'/documents/'+records.brokerReview.docs[0],{headers:{Authorization:'Bearer '+token('reviewer-b')}});
 expect(response.status()).toBe(200);
 expect(dbScalar("SELECT u.oidc_subject FROM approval_requests r JOIN users u ON u.id=r.assigned_to WHERE r.id="+uuid(records.brokerReview.id))).toBe('reviewer-b');
});
test('ordinary listing and closed shareholder funding state through browser',async({page})=>{
 await login(page,'owner');
 for(const scenario of ['ordinary','shareholder']){
  const row=requestRow(page,listings[scenario]);
  await expect(row).toHaveCount(1);
  await expect(row).toContainText('Unassigned');
  await row.getByRole('button',{name:/Assign .* to me/i}).click();
  await expect(row).toContainText('You');
  await row.getByRole('link',{name:/Open review/}).click();
  await expect(page.getByRole('heading',{name:'Market assessment'})).toBeVisible();
  await expect(page.getByRole('heading',{name:'Shareholder review'})).toBeVisible();
  if(scenario==='ordinary'){
   await expect(page.getByRole('heading',{name:'Shipment 1: ADM006 shipment 1',exact:true})).toBeVisible();
   await expect(page.getByRole('heading',{name:'Shipment 2: ADM006 shipment 2',exact:true})).toBeVisible();
   expect(dbScalar("SELECT count(*) FROM shipments s JOIN approval_subjects a ON a.listing_version_id=s.listing_version_id JOIN approval_requests r ON r.subject_id=a.id WHERE r.id="+uuid(listings.ordinary))).toBe('2');
  }
  if(scenario==='shareholder'){
   await expect(page.getByText('Financial execution disabled; Shareholder approval is blocked.')).toBeVisible();
   await page.getByRole('radio',{name:'Approve',exact:true}).check();
   await expect(page.getByRole('button',{name:'Confirm: approve'})).toBeDisabled();
  }
  await page.getByRole('link',{name:'Review queue',exact:true}).click();
 }
});

test('reviewer records KYC check and returns application through actual UI',async({page})=>{
 await login(page,'reviewer-a');
 await page.goto('/kyc/'+records.kyc.id);
 await expect(page.getByRole('heading',{name:/Identity review:/})).toBeVisible();
 await page.getByRole('combobox',{name:'Check',exact:true}).selectOption('identity');
 await page.getByRole('combobox',{name:'Result',exact:true}).selectOption('pass');
 await page.getByLabel('Notes (required)').fill('Synthetic local identity check');
 const checkResponse=page.waitForResponse(r=>r.request().method()==='POST'&&r.url().endsWith('/kyc/'+records.kyc.id+'/checks'));
 await page.getByRole('button',{name:'Record check'}).click();
 const recorded=await checkResponse;
 expect(recorded.status(),await recorded.text()).toBe(200);
 await expect(page.getByText('Synthetic local identity check',{exact:true})).toBeVisible();
 expect(dbScalar("SELECT count(*) FROM compliance_checks c JOIN approval_subjects s ON s.application_version_id=c.application_version_id JOIN approval_requests r ON r.subject_id=s.id WHERE r.id="+uuid(records.kyc.id)+" AND c.check_type='identity' AND c.result='pass' AND c.notes='Synthetic local identity check'")).toBe('1');
 await page.getByRole('radio',{name:'Return for changes'}).check();
 await page.getByLabel('Reason (required)').fill('Synthetic local return');
 const decisionResponse=page.waitForResponse(r=>r.request().method()==='POST'&&r.url().endsWith('/decision'));
 await page.getByRole('button',{name:'Confirm: return for changes'}).click();
 const decided=await decisionResponse;
 expect(decided.status(),await decided.text()).toBe(200);
 await expect(page.getByRole('heading',{name:'Review queue'})).toBeVisible();
 expect(dbScalar("SELECT status FROM applications WHERE id="+uuid(records.kyc.applicationId))).toBe('returned');
});

test('Broker approval requires evidence attestation and preserves exact default exposure',async({page})=>{
 await login(page,'reviewer-b');
 await page.goto('/deal-broker-registrations/'+records.brokerReview.id);
 await expect(page.getByRole('heading',{name:/Deal Broker registration: ADM006 Individual Trader/})).toBeVisible();
 await page.getByRole('radio',{name:'Approve',exact:true}).check();
 await expect(page.getByRole('button',{name:'Confirm: approve'})).toBeDisabled();
 await expect(page.getByLabel('Override platform default')).toHaveCount(0);
 await page.getByLabel('Trading evidence verified').check();
 await expect(page.getByRole('button',{name:'Confirm: approve'})).toBeEnabled();
 await page.getByRole('button',{name:'Confirm: approve'}).click();
 await expect(page.getByRole('heading',{name:'Review queue'})).toBeVisible();
 const profile=await getJson(page,'broker','/api/v1/me/manager-profile');
 expect(profile.role).toBe('active');
 expect(String(profile.profile.exposure_limit)).toBe('50000000');
});

test('ordinary listing assessment and return persist; shareholder approval remains disabled',async({page})=>{
 await login(page,'owner');
 const id=listings.ordinary;
 await page.goto('/listing-reviews/'+id);
 await expect(page.getByRole('heading',{name:'Market assessment'})).toBeVisible();
 await page.getByLabel('Market price in USD').fill('1300.01');
 await page.getByRole('combobox',{name:'Outcome',exact:true}).selectOption('acceptable');
 await page.getByLabel('Assessment (required)').fill('ADM006 reviewed market evidence');
 const assessmentResponse=page.waitForResponse(r=>r.request().method()==='POST'&&r.url().endsWith('/listing-reviews/'+id+'/assessment'));
 await page.getByRole('button',{name:'Record assessment'}).click();
 const assessed=await assessmentResponse;
 expect(assessed.status(),await assessed.text()).toBe(200);
 await expect(page.getByText('ADM006 reviewed market evidence',{exact:true})).toBeVisible();
 await page.getByRole('radio',{name:'Return for changes'}).check();
 await page.locator('section.card').filter({has:page.getByRole('heading',{name:'Decision',exact:true})}).getByLabel('Reason (required)',{exact:true}).fill('ADM006 synthetic plan correction');
 const decisionResponse=page.waitForResponse(r=>r.request().method()==='POST'&&r.url().endsWith('/decision'));
 await page.getByRole('button',{name:'Confirm: return for changes'}).click();
 const decided=await decisionResponse;
 expect(decided.status(),await decided.text()).toBe(200);
 await expect(page.getByRole('heading',{name:'Review queue'})).toBeVisible();
 expect(dbScalar("SELECT status FROM approval_requests WHERE id="+uuid(id))).toBe('returned');
 await page.goto('/listing-reviews/'+listings.shareholder);
 await expect(page.getByText('Financial execution disabled; Shareholder approval is blocked.')).toBeVisible();
 await page.getByRole('radio',{name:'Approve',exact:true}).check();
 await expect(page.getByRole('button',{name:'Confirm: approve'})).toBeDisabled();
});

test('owner default exposure edit is persisted and stale or unauthorized writes rejected',async({page})=>{
 await login(page,'owner');
 await page.getByRole('link',{name:'Settings',exact:true}).click();
 const before=(await getJson(page,'owner','/api/v1/staff/settings')).items.find(s=>s.key==='manager.default_exposure_limit');
 const card=page.locator('section.card').filter({has:page.getByRole('heading',{name:'Default Deal Broker exposure',exact:true})});
 await card.getByRole('button',{name:'Edit current version'}).click();
 await card.getByLabel('New exposure (USD)').fill('500001.001');
 await card.getByLabel('Audit reason (required)').fill('ADM006 synthetic exposure update');
 await expect(card.getByRole('button',{name:'Save exposure'})).toBeDisabled();
 await card.getByLabel('New exposure (USD)').fill('500001.01');
 await card.getByRole('button',{name:'Save exposure'}).click();
 await expect(card.getByRole('button',{name:'Save exposure'})).toHaveCount(0);
 const after=(await getJson(page,'owner','/api/v1/staff/settings')).items.find(s=>s.key==='manager.default_exposure_limit');
 expect(after.version).toBe(before.version+1);
 expect(String(after.value)).toBe('50000101');
 expect(dbScalar("SELECT count(*) FROM audit_logs a JOIN system_settings s ON s.id=a.entity_id JOIN users u ON u.id=a.actor_id WHERE s.key='manager.default_exposure_limit' AND u.oidc_subject='owner' AND a.action='manager.default_exposure.update' AND a.details->>'reason'='ADM006 synthetic exposure update' AND a.details->>'newCents'='50000101'")).toBe('1');
 const endpoint='/api/v1/staff/settings/manager-default-exposure';
 const data={version:before.version,exposureLimitCents:'50000102',reason:'ADM006 stale test'};
 expect((await page.request.patch(endpoint,{headers:auth('owner'),data})).status()).toBe(409);
 expect((await page.request.patch(endpoint,{headers:auth('reviewer-a'),data:{...data,version:after.version}})).status()).toBe(403);
});

async function assignReview(page,subject,id){
 const me=await getJson(page,subject,'/api/v1/me');
 const entry=(await getJson(page,subject,'/api/v1/staff/approvals')).items.find(x=>x.id===id);
 expect(entry).toBeTruthy();
 return command(page,subject,'/api/v1/staff/approvals/'+id+'/actions',{action:'assign',assigneeId:me.id,version:entry.version});
}
async function kycPayload(page,subject,docs,version){
 const legal=(await getJson(page,subject,'/api/v1/me/kyc/legal-documents')).items;
 const countries=(await getJson(page,subject,'/api/v1/meta/countries')).items;
 const country=countries.find(x=>x.iso2==='IN').id;
 return {firstName:'Synthetic',lastName:subject==='investor'?'Investor':'Company',mobile:'+919999999999',address:{line1:'Synthetic corrected address',city:'Test city'},legalDocumentIds:legal.map(x=>x.id),version,dateOfBirth:'1990-01-01',nationalityId:country,residenceId:country,occupation:'Test',sourceOfFunds:'Test',idType:'passport',idNumber:subject==='investor'?'ADM006-SYNTHETIC':'ADM006-COMPANY',idExpiryDate:'2099-12-31',documentVersionIds:docs,acknowledged:true};
}
async function uploadEvidence(page,subject,documentType){
 return command(page,subject,'/api/v1/me/documents',{documentType,mimeType:'application/pdf',filename:'synthetic-acceptance.pdf',base64:Buffer.from('%PDF-1.4\nSynthetic ADM006 acceptance evidence\n%%EOF\n').toString('base64')},201);
}
async function openAssigned(page,id){
 const row=requestRow(page,id);
 await expect(row).toHaveCount(1);
 await expect(row).toContainText('You');
 await row.getByRole('link',{name:/Open review/}).click();
}
test('returned KYC evidence recovery, rejection, exceptional reopening and resubmission',async({page})=>{
 const id=records.kyc.applicationId,subject='investor';
 const own=async()=> (await getJson(page,subject,'/api/v1/me/applications')).items.find(x=>x.id===id);
 let entry=await own();
 expect(entry.status).toBe('returned');
 const recovered=await getJson(page,subject,'/api/v1/me/kyc/evidence');
 expect(recovered.items.map(x=>x.documentVersionId).sort()).toEqual([...records.kyc.docs].sort());
 const foreign=await uploadEvidence(page,'foreign-investor','photo_id');
 const isolated=await getJson(page,'foreign-investor','/api/v1/me/kyc/evidence');
 expect(isolated.items.map(x=>x.documentVersionId)).toEqual([foreign.documentVersionId]);
 const payload=await kycPayload(page,subject,records.kyc.docs,entry.version);
 const endpoint='/api/v1/me/applications/'+id+'/submit';
 await command(page,subject,endpoint,{...payload,documentVersionIds:[foreign.documentVersionId,records.kyc.docs[1]]},422);
 const submitted=await command(page,subject,endpoint,payload);
 expect(submitted.approvalRequestId).not.toBe(records.kyc.id);
 await assignReview(page,'reviewer-a',submitted.approvalRequestId);
 await login(page,'reviewer-a');
 await openAssigned(page,submitted.approvalRequestId);
 await expect(page.getByRole('heading',{name:/Identity review:/})).toBeVisible();
 await page.getByRole('radio',{name:'Reject',exact:true}).check();
 await page.getByLabel('Reason (required)').fill('Synthetic rejection for correction');
 await page.getByRole('button',{name:'Confirm: reject'}).click();
 await expect(page.getByRole('heading',{name:'Review queue'})).toBeVisible();
 entry=await own();expect(entry.status).toBe('rejected');
 await command(page,subject,endpoint,{...payload,version:entry.version},409);
 await page.getByRole('button',{name:'Sign out'}).click();
 await login(page,'owner');
 await page.getByRole('link',{name:'Rejected registrations',exact:true}).click();
 const card=page.locator('section.card').filter({hasText:'Synthetic rejection for correction'});
 await card.getByLabel('Reason for exceptional reopening (required)').fill('ADM006 synthetic owner correction');
 await card.getByRole('button',{name:'Reopen for correction'}).click();
 await expect(card).toHaveCount(0);
 entry=await own();expect(entry.status).toBe('returned');
 const final=await command(page,subject,endpoint,{...payload,version:entry.version});
 expect(final.approvalRequestId).not.toBe(submitted.approvalRequestId);
 expect(dbScalar("SELECT count(*) FROM application_versions WHERE application_id="+uuid(id))).toBe('3');
});
test('resubmitted KYC approval requires all three checks and activates investor',async({page})=>{
 const id=records.kyc.applicationId;
 const requestId=dbScalar("SELECT r.id FROM approval_requests r JOIN approval_subjects s ON s.id=r.subject_id JOIN application_versions v ON v.id=s.application_version_id JOIN applications a ON a.id=v.application_id WHERE a.id="+uuid(id)+" AND v.revision=a.current_revision AND r.status='pending'");
 await assignReview(page,'reviewer-a',requestId);
 await login(page,'reviewer-a');
 await openAssigned(page,requestId);
 const review='/api/v1/staff/kyc/'+requestId;
 const before=await getJson(page,'reviewer-a',review);
 await command(page,'reviewer-a',review+'/decision',{action:'approve',version:before.version},422);
 for(const checkType of ['identity','address','sanctions']){
  await page.getByRole('combobox',{name:'Check',exact:true}).selectOption(checkType);
  await page.getByRole('combobox',{name:'Result',exact:true}).selectOption('pass');
  const note='ADM006 approval '+checkType;
  const isSanctions=checkType==='sanctions';
  if(isSanctions)await expect(page.getByRole('button',{name:'Record check'})).toBeDisabled();
  await page.getByLabel(isSanctions?'Sanctions lookup reference (required)':'Notes (required)').fill(note);
  await page.getByRole('button',{name:'Record check'}).click();
  await expect(page.getByText(isSanctions?'Manual lookup reference: '+note:note,{exact:true})).toBeVisible();
 }
 await page.getByRole('radio',{name:'Approve',exact:true}).check();
 await page.getByRole('button',{name:'Confirm: approve'}).click();
 await expect(page.getByRole('heading',{name:'Review queue'})).toBeVisible();
 expect((await getJson(page,'investor','/api/v1/me/party')).kyc_status).toBe('approved');
 expect(dbScalar("SELECT status FROM applications WHERE id="+uuid(id))).toBe('approved');
});
test('registered trading company return, rejection, reopen and owner-only exposure override',async({page},info)=>{
 info.setTimeout(240000);
 const subject='foreign-investor';
 const docs=[];
 for(const type of ['photo_id','proof_of_address'])docs.push((await uploadEvidence(page,subject,type)).documentVersionId);
 const kyc=await command(page,subject,'/api/v1/me/applications',{applicationType:'identity_kyc'},201);
 const payload=await kycPayload(page,subject,docs,kyc.version);
 const submitted=await command(page,subject,'/api/v1/me/applications/'+kyc.id+'/submit',payload);
 let version=(await assignReview(page,'reviewer-a',submitted.approvalRequestId)).version;
 const review='/api/v1/staff/kyc/'+submitted.approvalRequestId;
 for(const checkType of ['identity','address','sanctions']){
  const evidence=checkType==='sanctions'?{lookupReference:'ADM006 synthetic company lookup'}:{notes:'ADM006 synthetic company prerequisite'};
  version=(await command(page,'reviewer-a',review+'/checks',{version,checkType,result:'pass',...evidence})).version;
 }
 expect((await command(page,'reviewer-a',review+'/decision',{version,action:'approve'})).investorActivated).toBe(true);
 const doc=await uploadEvidence(page,subject,'trading_profile');
 const draft=await command(page,subject,'/api/v1/me/applications',{applicationType:'manager_registration'},201);
 const brokerEndpoint='/api/v1/me/manager-applications/'+draft.id+'/submit';
 const brokerPayload={version:draft.version,tradingName:'ADM006 Registered Company',registrationNumber:'ADM006-COMPANY-001',registrationCountryId:payload.nationalityId,activities:'Synthetic export goods',yearsOfExperience:5,previousShipmentCount:10,documentVersionId:doc.documentVersionId,acknowledged:true};
 const broker=await command(page,subject,brokerEndpoint,brokerPayload);
 await assignReview(page,'owner',broker.approvalRequestId);
 await login(page,'owner');await openAssigned(page,broker.approvalRequestId);
 await expect(page.getByText('ADM006-COMPANY-001',{exact:true})).toBeVisible();
 await page.getByRole('radio',{name:'Return for changes',exact:true}).check();
 await page.getByLabel('Reason (required)').fill('ADM006 synthetic company return');
 await page.getByRole('button',{name:'Confirm: return for changes'}).click();
 await expect(page.getByRole('heading',{name:'Review queue'})).toBeVisible();
 const ownBroker=async()=> (await getJson(page,subject,'/api/v1/me/applications')).items.find(x=>x.id===draft.id);
 let entry=await ownBroker();
 expect(entry.status).toBe('returned');
 // A distinct rate-limit window for the subsequent lifecycle, not a mutation retry.
 await delay(61000);
 const revised=await command(page,subject,brokerEndpoint,{...brokerPayload,version:entry.version,activities:'Corrected synthetic export goods'});
 await assignReview(page,'owner',revised.approvalRequestId);
 await page.getByRole('button',{name:'Refresh',exact:true}).click();
 await openAssigned(page,revised.approvalRequestId);
 await page.getByRole('radio',{name:'Reject',exact:true}).check();
 await page.getByLabel('Reason (required)').fill('ADM006 synthetic company rejection');
 await page.getByRole('button',{name:'Confirm: reject'}).click();
 await expect(page.getByRole('heading',{name:'Review queue'})).toBeVisible();
 entry=await ownBroker();expect(entry.status).toBe('rejected');
 await command(page,subject,brokerEndpoint,{...brokerPayload,version:entry.version},409);
 await page.getByRole('link',{name:'Rejected registrations',exact:true}).click();
 const rejectedCard=page.locator('section.card').filter({hasText:'ADM006 synthetic company rejection'});
 await rejectedCard.getByLabel('Reason for exceptional reopening (required)').fill('ADM006 synthetic owner reopening');
 await rejectedCard.getByRole('button',{name:'Reopen for correction'}).click();
 await expect(rejectedCard).toHaveCount(0);
 entry=await ownBroker();expect(entry.status).toBe('returned');
 const finalBroker=await command(page,subject,brokerEndpoint,{...brokerPayload,version:entry.version,activities:'Final synthetic export goods'});
 await assignReview(page,'owner',finalBroker.approvalRequestId);
 await page.getByRole('link',{name:'Review queue',exact:true}).click();
 await openAssigned(page,finalBroker.approvalRequestId);
 expect(dbScalar("SELECT count(*) FROM application_versions WHERE application_id="+uuid(draft.id))).toBe('3');

 await page.getByRole('radio',{name:'Approve',exact:true}).check();
 await page.getByLabel('Trading evidence verified').check();
 await page.getByLabel('Override platform default').check();
 await page.getByLabel('Custom exposure limit (USD)').fill('600000.001');
 await page.getByLabel('Reason (required)').fill('ADM006 synthetic company exposure');
 await expect(page.getByRole('button',{name:'Confirm: approve'})).toBeDisabled();
 await page.getByLabel('Custom exposure limit (USD)').fill('600000.01');
 await page.getByRole('button',{name:'Confirm: approve'}).click();
 await expect(page.getByRole('heading',{name:'Review queue'})).toBeVisible();
 const profile=await getJson(page,subject,'/api/v1/me/manager-profile');
 expect(profile.role).toBe('active');expect(String(profile.profile.exposure_limit)).toBe('60000001');
});
test('ordinary listing approval and rejection preserve closed financial gates',async({page})=>{
 await login(page,'owner');
 for(const [scenario,action] of [['approval','approve'],['rejection','reject']]){
  const id=listings[scenario];
  const before=financialSnapshot();
  const listingId=dbScalar('SELECT listing_id FROM adm006_listing_fixture WHERE request_id='+uuid(id));
  expect(before.ledger_accounts.filter(a=>a.listing_id===listingId&&a.kind==='escrow')).toEqual([]);
  const row=requestRow(page,id);
  await row.getByRole('button',{name:/Assign .* to me/i}).click();
  await expect(row).toContainText('You');await openAssigned(page,id);
  await expect(page.getByRole('heading',{name:'Market assessment'})).toBeVisible();
  await page.getByRole('radio',{name:action==='approve'?'Approve':'Reject',exact:true}).check();
  if(action==='reject')await page.locator('section.card').filter({has:page.getByRole('heading',{name:'Decision',exact:true})}).getByLabel('Reason (required)',{exact:true}).fill('ADM006 synthetic listing rejection');
  const result=page.waitForResponse(r=>r.request().method()==='POST'&&r.url().endsWith('/listing-reviews/'+id+'/decision'));
  await page.getByRole('button',{name:'Confirm: '+action}).click();
  const response=await result;expect(response.status(),await response.text()).toBe(200);
  await expect(page.getByRole('heading',{name:'Review queue'})).toBeVisible();
  expect(dbScalar("SELECT l.status FROM listings l JOIN listing_versions v ON v.listing_id=l.id JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id WHERE r.id="+uuid(id))).toBe(action==='approve'?'approved':'rejected');
  const after=financialSnapshot();
  if(action==='reject'){
   expect(after).toEqual(before);
  }else{
   // Ordinary approval provisions one empty escrow account, not a financial posting.
   // Assert the exact sanctioned delta; preserve every previously existing row.
   const existingIds=new Set(before.ledger_accounts.map(a=>a.id));
   const created=after.ledger_accounts.filter(a=>!existingIds.has(a.id));
   expect(created).toHaveLength(1);
   expect(created[0]).toEqual({
    id:expect.stringMatching(/^[0-9a-f-]{36}$/i),
    code:'escrow:'+listingId,kind:'escrow',listing_id:listingId,
    party_id:null,currency_code:'USD',allow_negative:false,
    created_at:expect.any(String)
   });
   expect(Number.isFinite(Date.parse(created[0].created_at))).toBe(true);
   expect(after.ledger_entries.filter(e=>e.account_id===created[0].id)).toEqual([]);
   expect({...after,ledger_accounts:after.ledger_accounts.filter(a=>existingIds.has(a.id))}).toEqual(before);
  }
 }
});
test('owner master-data creation, edit, revocation and denial are audited',async({page})=>{
 await login(page,'owner');await page.getByRole('link',{name:'Settings',exact:true}).click();
 const cardFor=name=>page.locator('section.card').filter({has:page.getByRole('heading',{name,exact:true})});
 for(const [name,item] of [['Product categories','ADM006 Synthetic category'],['Prohibited goods','ADM006 Synthetic goods']]){
  const card=cardFor(name);
  await card.getByLabel('Name',{exact:true}).fill(item);
  if(name==='Product categories')await card.getByLabel('Code (immutable after creation)').fill('adm006_test');
  await card.getByLabel('Audit reason (required)').fill('ADM006 master create');
  await card.getByRole('button',{name:'Save',exact:true}).click();
  const row=card.getByRole('row').filter({hasText:item});
  await expect(row).toContainText('Active');await row.getByRole('button',{name:'Edit',exact:true}).click();
  await card.getByLabel('Active',{exact:true}).uncheck();
  await card.getByLabel('Audit reason (required)').fill('ADM006 master deactivate');
  await card.getByRole('button',{name:'Save',exact:true}).click();
  await expect(row).toContainText('Inactive');
 }
 const country=cardFor('Country restrictions');
 const countries=(await getJson(page,'owner','/api/v1/meta/countries')).items;
 const chosen=countries.find(x=>x.iso2==='AE');
 await country.getByRole('combobox').nth(0).selectOption(chosen.id);
 await country.getByRole('combobox').nth(1).selectOption('banking');
 await country.getByLabel('Audit reason (required)').fill('ADM006 synthetic restriction');
 await country.getByRole('button',{name:'Save',exact:true}).click();
 const row=country.getByRole('row').filter({hasText:chosen.name+' · Banking'});
 await expect(row).toContainText('Not revoked');await row.getByRole('button',{name:'Revoke',exact:true}).click();
 await country.getByLabel('Audit reason (required)').fill('ADM006 synthetic revocation');
 await country.getByRole('button',{name:'Confirm revoke'}).click();
 await expect(row.getByRole('cell',{name:'Revoked',exact:true})).toBeVisible();
 await command(page,'reviewer-a','/api/v1/staff/master-data/prohibited-goods',{name:'ADM006 denied',active:true,reason:'Denied synthetic mutation'},403);
 expect(dbScalar("SELECT count(*) FROM audit_logs WHERE action IN ('master.category.save','master.goods.save','master.country.block','master.country.revoke')")).toBe('6');
});

// Exact persisted synthetic financial state, not merely row counts.
// Read-only assertions in the disposable database; no gate or ledger mutation.
function financialSnapshot(){
 const tables=['ledger_transactions','ledger_entries','ledger_accounts','contributions','listing_shareholder_approvals'];
 return Object.fromEntries(tables.map(table=>[table,JSON.parse(dbScalar("SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text),'[]'::jsonb) FROM "+table+" t"))]));
}
test('independent Shareholder gate rejection leaves financial state unchanged',async({page})=>{
 const id=listings.shareholder,endpoint='/api/v1/staff/listing-reviews/'+id;
 const before=financialSnapshot();
 const owner=await getJson(page,'owner',endpoint);
 await command(page,'owner','/api/v1/staff/approvals/'+id+'/actions',{version:owner.version,action:'unassign'});
 const assigned=await assignReview(page,'reviewer-a',id);
 const independent=await getJson(page,'reviewer-a',endpoint+'/shareholder');
 expect(independent.independentApprover).toBe(true);
 expect(independent.financialExecutionEnabled).toBe(false);
 const state=()=>JSON.parse(dbScalar("SELECT jsonb_build_object('financial', (SELECT to_jsonb(r) FROM approval_requests r WHERE r.id="+uuid(id)+"), 'actions',(SELECT coalesce(jsonb_agg(to_jsonb(a) ORDER BY to_jsonb(a)::text),'[]'::jsonb) FROM approval_actions a WHERE a.request_id="+uuid(id)+"), 'listing',(SELECT to_jsonb(l) FROM listings l JOIN adm006_listing_fixture f ON f.listing_id=l.id WHERE f.request_id="+uuid(id)+"))"));
 const beforeDecision=state();
 expect(financialSnapshot()).toEqual(before);
 const denied=await command(page,'reviewer-a',endpoint+'/decision',{version:assigned.version,action:'approve'},422);
 expect(denied.code).toBe('listing_decision_rejected');
 expect(state()).toEqual(beforeDecision);
 expect(financialSnapshot()).toEqual(before);
});


test('staff assignment inbox is recipient-scoped, read marking is durable, and switching staff clears the previous inbox',async({page})=>{
 await login(page,'reviewer-b');
 const subject='reviewer-b',other='reviewer-a';
 const me=await getJson(page,subject,'/api/v1/me');
 const endpoint='/api/v1/staff/notifications';
 const unread=await getJson(page,subject,endpoint+'?unread=true');
 expect(BigInt(unread.unreadCount)>0n).toBe(true);
 const notice=unread.items.find(n=>n.kind==='approval_assigned');
 expect(notice).toBeTruthy();
 // UI ordering is the actual recipient's unread page ordering.
 expect(unread.items[0].id).toBeTruthy();
 const first=unread.items[0];
 expect(first.read_at).toBeNull();
 expect(dbScalar('SELECT recipient_user_id FROM notifications WHERE id='+uuid(first.id))).toBe(me.id);
 const foreign=await getJson(page,other,endpoint);
 expect(foreign.items.some(n=>n.id===first.id)).toBe(false);
 const readPath=endpoint+'/'+first.id+'/read';
 expect((await page.request.post(readPath,{headers:auth(other)})).status()).toBe(404);
 expect((await page.request.get(endpoint,{headers:auth('investor')})).status()).toBe(403);
 expect((await page.request.post(readPath,{headers:auth('investor')})).status()).toBe(403);
 await page.getByRole('link',{name:/^Notifications/}).click();
 await expect(page.getByRole('heading',{name:'Notifications',exact:true})).toBeVisible();
 const inboxFilter=page.getByRole('combobox',{name:'Show',exact:true});
 await expect(inboxFilter).toBeVisible();
 await expect(inboxFilter).toBeEnabled();
 await expect(inboxFilter).toHaveValue('all');
 await inboxFilter.selectOption('unread');
 await expect(inboxFilter).toHaveValue('unread');
 await expect(page.getByText(unread.unreadCount+' unread notifications',{exact:true})).toBeVisible();
 const marked=page.waitForResponse(r=>r.request().method()==='POST'&&new URL(r.url()).pathname===readPath);
 await page.getByRole('button',{name:'Mark as read',exact:true}).first().click();
 const response=await marked;
 expect(response.status()).toBe(200);
 const receipt=await response.json();
 expect(receipt.id).toBe(first.id);
 const remaining=(BigInt(unread.unreadCount)-1n).toString();
 await expect(page.getByText(remaining+' unread notifications',{exact:true})).toBeVisible();
 expect(dbScalar('SELECT count(*) FROM notifications WHERE id='+uuid(first.id)+' AND read_at IS NOT NULL')).toBe('1');
 expect(await command(page,subject,readPath,undefined)).toEqual(receipt);
 await page.getByRole('button',{name:'Sign out'}).click();
 await login(page,other);
 await page.getByRole('link',{name:/^Notifications/}).click();
 await expect(page.getByText(foreign.unreadCount+' unread notifications',{exact:true})).toBeVisible();
 const now=await getJson(page,other,endpoint);
 expect(now.items.some(n=>n.id===first.id)).toBe(false);
});
