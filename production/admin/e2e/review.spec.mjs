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
async function signIn(page){
 await page.goto('/approvals');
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
