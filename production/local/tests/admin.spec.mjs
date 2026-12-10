import {test,expect} from '@playwright/test';
import {readFileSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
import {token} from '../identity.mjs';
const listings=JSON.parse(readFileSync(new URL('../.state/listings.json',import.meta.url)));
const records=JSON.parse(readFileSync(new URL('../.state/records.json',import.meta.url)));
function dbScalar(sql){
 return execFileSync('psql',['postgresql://adm006_owner:adm006-disposable-owner@127.0.0.1:55418/adm006_browser','-X','-At','-v','ON_ERROR_STOP=1','-c',sql],{encoding:'utf8'}).trim();
}
function requestRow(page,id){return page.getByRole('row').filter({has:page.getByRole('cell',{name:id,exact:true})});}
function uuid(value){if(!/^[0-9a-f-]{36}$/i.test(value))throw Error('Invalid fixture UUID');return "'"+value+"'::uuid";}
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
  if(scenario==='shareholder')await expect(page.getByText('Financial execution disabled; Shareholder approval is blocked.')).toBeVisible();
  await page.getByRole('link',{name:'Review queue',exact:true}).click();
 }
});

test('reviewer records KYC check and returns application through actual UI',async({page})=>{
 await login(page,'reviewer-a');
 await page.goto('/kyc/'+records.kyc.id);
 await expect(page.getByRole('heading',{name:/Identity review:/})).toBeVisible();
 await page.getByLabel('Check',{exact:true}).selectOption('identity');
 await page.getByLabel('Result',{exact:true}).selectOption('pass');
 await page.getByLabel('Notes (required)').fill('Synthetic local identity check');
 await page.getByRole('button',{name:'Record check'}).click();
 await expect(page.getByText('Synthetic local identity check',{exact:true})).toBeVisible();
 await page.getByRole('radio',{name:'Return for changes'}).check();
 await page.getByLabel('Reason (required)').fill('Synthetic local return');
 await page.getByRole('button',{name:'Confirm: return for changes'}).click();
 await expect(page.getByRole('heading',{name:'Review queue'})).toBeVisible();
 expect(dbScalar("SELECT status FROM applications WHERE id="+uuid(records.kyc.applicationId))).toBe('returned');
});
