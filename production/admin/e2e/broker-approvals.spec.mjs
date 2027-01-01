import {test,expect} from '@playwright/test';
const staff='00000000-0000-4000-8000-000000000002';
const broker='01900000-0000-7000-8000-000000000001';
const renewal='01900000-0000-7000-8000-00000000000a';
const registration='01900000-0000-7000-8000-00000000000b';
const me={id:staff,accountType:'staff',partyId:null,permissions:['application.review','application.approve'],canReopenRegistrations:true};
const identity={id:staff,email:'owner@example.invalid',displayName:'Synthetic owner',roles:['owner']};
const queued=(id,subject_type)=>({id,subject_type,status:'pending',current_step_id:'01900000-0000-7000-8000-0000000000ff',assigned_to:staff,version:1,requested_at:'2026-12-11T00:00:00Z',step_name:'Reviewer decision',applicant_name:'Synthetic Person'});

async function signIn(page,path){
 await page.goto(path);
 await page.getByLabel('Bearer token').fill('synthetic-token');
 await page.getByRole('button',{name:'Use token'}).click();
}

test('broker queue → renewal approval, and registration approval → broker profile',async({page})=>{
 const queries=[],decisions=[];
 await page.route('**/api/v1/**',async route=>{
  const url=new URL(route.request().url()),p=url.pathname,method=route.request().method();
  const fulfill=(json,status=200)=>route.fulfill({json,status});
  if(p==='/api/v1/me')return fulfill(me);
  if(p==='/api/v1/staff/identity')return fulfill(identity);
  if(p==='/api/v1/staff/notifications')return fulfill({items:[],nextCursor:null,unreadCount:'0'});
  if(p==='/api/v1/staff/overrun/capabilities')return fulfill({code:'forbidden',requestId:'synthetic'},403);
  if(p.startsWith('/api/v1/meta/'))return fulfill({items:[]});
  if(p==='/api/v1/staff/approval-queue'){queries.push(url.searchParams.get('scope'));return fulfill({items:[queued(renewal,'kyc_renewal'),queued(registration,'manager_registration')],hasMore:false,nextCursor:null});}
  if(p.endsWith('/history'))return fulfill({items:[],hasMore:false,nextCursor:null,status:'pending',version:1});
  if(p.endsWith('/decision')&&method==='POST'){
   decisions.push([p,route.request().postDataJSON().action]);
   return fulfill(p.includes('/kyc/')?{status:'approved',version:2,investorActivated:false}:{status:'approved',version:2,managerActivated:true,exposureLimitCents:'50000000',partyId:broker});
  }
  if(p===`/api/v1/staff/kyc/${renewal}`)return fulfill({applicationId:broker,applicationType:'kyc_renewal',previousExpiryDate:'2026-12-31',revision:1,version:1,displayName:'Synthetic Person',submission:{idExpiryDate:'2031-01-01'},documents:[],checks:[]});
  if(p===`/api/v1/staff/manager-applications/${registration}`)return fulfill({applicationId:broker,version:1,profile:{tradingName:'Synthetic Trading'},documents:[],defaultExposureLimitCents:'50000000',exposureSettingVersion:1,canOverrideExposureLimit:true});
  return fulfill({code:'not_found',requestId:'test-unexpected'},404);
 });

 await signIn(page,'/brokers');
 await page.getByRole('main').getByRole('link',{name:'Pending approvals'}).click();
 await expect(page).toHaveURL(/\/brokers\/approvals$/);
 await expect(page.getByRole('heading',{name:'Pending broker approvals'})).toBeVisible();
 await page.screenshot({path:'test-results/broker-approvals.png',fullPage:true});
 expect(queries).toContain('broker');

 await page.getByRole('link',{name:`Open review: KYC renewal ${renewal}`}).click();
 await expect(page).toHaveURL(new RegExp(`/kyc-renewals/${renewal}$`));
 await expect(page.getByRole('heading',{name:'Identity renewal: Synthetic Person'})).toBeVisible();
 await expect(page.getByText('2026-12-31')).toBeVisible();
 await page.screenshot({path:'test-results/broker-renewal.png',fullPage:true});
 const approve=async()=>{await page.getByRole('radio',{name:'Approve'}).check();await page.getByRole('button',{name:'Confirm: approve'}).click();};
 await approve();
 await expect(page).toHaveURL(/\/approvals$/);

 await page.getByRole('link',{name:new RegExp(`Open review:.*${registration}`)}).click();
 await page.getByLabel('Trading evidence verified').check();
 await approve();
 await expect(page.getByRole('heading',{name:'Deal Broker approved'})).toBeVisible();
 await expect(page.getByRole('link',{name:'Open broker profile'})).toHaveAttribute('href',`/deal-brokers/${broker}/overview`);
 expect(decisions.map(d=>d[1])).toEqual(['approve','approve']);
});
