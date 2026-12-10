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
 const request=(await getJson(page,'reviewer-a','/api/v1/staff/approvals')).items.find(r=>r.id===records.kyc.id);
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
 await page.getByLabel('Reason (required)').fill('ADM006 synthetic plan correction');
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
