import {test,expect} from '@playwright/test';
for(const action of ['approve','return','reject']){
 test('review queue → assigned KYC → '+action,async({page})=>{
  const id='synthetic-review',staff='synthetic-staff';
  let assigned=false,decided=false;
  let sent;
  await page.route('**/api/v1/**',async route=>{
   const p=new URL(route.request().url()).pathname;
   const item={id,subject_type:'identity_kyc',status:'pending',current_step_id:'step',assigned_to:assigned?staff:null,version:assigned?2:1};
   const fulfill=(json,status=200)=>route.fulfill({json,status});
   if(p==='/api/v1/me')return fulfill({id:staff,accountType:'staff',partyId:null,permissions:['application.review'],canReopenRegistrations:false});
   if(p==='/api/v1/staff/approvals')return fulfill({items:decided?[]:[item]});
   if(p.endsWith('/actions')){assigned=true;return fulfill({...item,assigned_to:staff,version:2});}
   if(p==='/api/v1/staff/kyc/'+id)return fulfill({applicationId:id,revision:1,version:2,displayName:'Synthetic applicant',submission:{},documents:[],checks:[]});
   if(p.endsWith('/decision')){
    sent=route.request().postDataJSON();decided=true;return fulfill({version:3});
   }
   if(p.startsWith('/api/v1/meta/'))return fulfill({items:[]});
   return fulfill({code:'not_found',requestId:'test-unexpected'},404);
  });
  await page.goto('/approvals');
  await page.getByLabel('Bearer token').fill('synthetic-token');
  await page.getByRole('button',{name:'Use token'}).click();
  await page.getByRole('button',{name:/Assign .* to me/}).click();
  await page.getByRole('link',{name:/Open review/}).click();
  const labels={approve:'Approve',return:'Return for changes',reject:'Reject'};
  await page.getByRole('radio',{name:labels[action],exact:true}).check();
  const confirm=page.getByRole('button',{name:/Confirm:/});
  if(action!=='approve'){
   await expect(confirm).toBeDisabled();
   await page.getByLabel('Reason (required)').fill('Synthetic reason');
  }
  await confirm.click();
  await expect(page.getByText('Nothing is waiting for review.')).toBeVisible();
  expect(sent).toEqual({version:2,action,...(action==='approve'?{}:{reason:'Synthetic reason'})});
 });
}
test('queue failure exposes a sanitized support reference',async({page})=>{
 await page.route('**/api/v1/**',route=>new URL(route.request().url()).pathname==='/api/v1/me'
  ?route.fulfill({json:{id:'staff',accountType:'staff',partyId:null,permissions:['application.review'],canReopenRegistrations:false}})
  :route.fulfill({status:403,json:{code:'forbidden',requestId:'synthetic-request'}}));
 await page.goto('/approvals');
 await page.getByLabel('Bearer token').fill('synthetic-token');
 await page.getByRole('button',{name:'Use token'}).click();
 await expect(page.getByRole('alert')).toContainText('Reference: synthetic-request');
 await page.getByRole('button',{name:'Show support reference'}).click();
 await expect(page.getByLabel('Copy this reference when contacting support')).toHaveValue('SHEHNAT Admin — HTTP 403; request ID: synthetic-request');
});
