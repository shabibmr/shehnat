import {test,expect} from '@playwright/test';
import {readFileSync} from 'node:fs';
import {token} from '../identity.mjs';
const listings=JSON.parse(readFileSync(new URL('../.state/listings.json',import.meta.url)));
const records=JSON.parse(readFileSync(new URL('../.state/records.json',import.meta.url)));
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
});
test('reviewer assigns real KYC request and opens submitted details',async({page})=>{
 await login(page,'reviewer-a');
 const row=page.getByRole('row').filter({hasText:records.kyc.id.slice(0,8)});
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
});

test('real Broker registration and evidence',async({page})=>{
 await login(page,'reviewer-b');
 const row=page.getByRole('row').filter({hasText:records.brokerReview.id.slice(0,8)});
 await expect(row).toContainText('Unassigned');
 await row.getByRole('button',{name:/Assign .* to me/i}).click();
 await expect(row).toContainText('You');
 await row.getByRole('link',{name:/Open review/}).click();
 await expect(page.getByRole('heading',{name:/Deal Broker registration: ADM006 Individual Trader/})).toBeVisible();
 await expect(page.getByRole('heading',{name:'Trading evidence'})).toBeVisible();
 const response=await page.request.get('/api/v1/staff/manager-applications/'+records.brokerReview.id+'/documents/'+records.brokerReview.docs[0],{headers:{Authorization:'Bearer '+token('reviewer-b')}});
 expect(response.status()).toBe(200);
});
test('ordinary listing and closed shareholder funding state through browser',async({page})=>{
 await login(page,'owner');
 for(const scenario of ['ordinary','shareholder']){
  const row=page.getByRole('row').filter({hasText:listings[scenario].slice(0,8)});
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
