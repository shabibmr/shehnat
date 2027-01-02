import {test,expect} from '@playwright/test';
const staff='00000000-0000-4000-8000-000000000002';
const broker='01900000-0000-7000-8000-000000000001';
const me={id:staff,accountType:'staff',partyId:null,permissions:[],canReopenRegistrations:true};
const identity={id:staff,email:'owner@example.invalid',username:null,displayName:'Synthetic owner',roles:['owner'],roleNames:['owner']};
const row={party_id:broker,trading_name:'Synthetic Trading',exposure_limit_cents:'150000000',profile_version:1,role_version:1,role_status:'active',
 party_number:'P-000123',display_name:'Synthetic Person',email:'broker@example.invalid',registration_country_id:null,kyc_status:'approved',exposure_used_cents:'42000000',live_listing_count:2,approved_at:'2026-12-02T00:00:00Z'};
const profile={partyId:broker,profileVersion:1,roleVersion:1,roleStatus:'active',kycStatus:'approved',
 party:{partyNumber:'P-000123',displayName:'Synthetic Person',email:'broker@example.invalid',userStatus:'active',nationalityId:null,residenceCountryId:null,kycVerifiedAt:'2026-12-01T00:00:00Z',createdAt:'2026-11-01T00:00:00Z',idExpiryDate:null,idExpired:false,idBlocksListings:false},
 trading:{name:'Synthetic Trading',registrationCountryId:null,registrationNumber:null,activities:'Rice export',yearsOfExperience:6,previousShipmentCount:14,approvedAt:'2026-12-02T00:00:00Z'},
 exposure:{limitCents:'150000000',usedCents:'42000000',availableCents:'108000000'},listingCounts:{live:2,completed:5},restrictions:[],
 actions:{canSuspend:true,suspendBlockers:[],canReactivate:false,reactivateBlockers:[]}};
const none={items:[],hasMore:false,nextCursor:null};

async function signIn(page,path){
 await page.goto(path);
 await page.getByLabel('Bearer token').fill('synthetic-token');
 await page.getByRole('button',{name:'Use token'}).click();
}

test('broker list → profile → tabs → suspend, with a stale version first',async({page})=>{
 const searches=[],commands=[];let views=0,current=structuredClone(profile);
 await page.route('**/api/v1/**',async route=>{
  const url=new URL(route.request().url()),p=url.pathname,method=route.request().method();
  const fulfill=(json,status=200)=>route.fulfill({json,status});
  if(p==='/api/v1/me')return fulfill(me);
  if(p==='/api/v1/staff/identity')return fulfill(identity);
  if(p==='/api/v1/staff/notifications')return fulfill({items:[],nextCursor:null,unreadCount:'0'});
  if(p==='/api/v1/staff/overrun/capabilities')return fulfill({code:'forbidden',requestId:'synthetic'},403);
  if(p.startsWith('/api/v1/meta/'))return fulfill({items:[]});
  if(p==='/api/v1/staff/deal-brokers'){searches.push(url.searchParams.toString());return fulfill({...none,items:url.searchParams.get('q')==='zzz'?[]:[row]});}
  if(p===`/api/v1/staff/deal-brokers/${broker}`){views++;return fulfill(current);}
  if(p.endsWith('/status')&&method==='PATCH'){
   commands.push(route.request().postDataJSON());
   if(commands.length===1){current={...current,roleVersion:2};return fulfill({code:'stale_version',requestId:'synthetic-stale'},409);}
   current={...current,roleStatus:'suspended',roleVersion:3,actions:{canSuspend:false,suspendBlockers:[],canReactivate:true,reactivateBlockers:[]}};
   return fulfill({partyId:broker,status:'suspended',profileVersion:1,roleVersion:3});
  }
  if(/\/(documents|bank-accounts|applications|exposure-history|status-history)$/.test(p))return fulfill(none);
  return fulfill({code:'not_found',requestId:'test-unexpected'},404);
 });

 await signIn(page,'/brokers');
 await page.getByRole('main').getByRole('link',{name:'Deal Brokers'}).click();
 await expect(page).toHaveURL(/\/deal-brokers$/);
 await expect(page.getByRole('cell',{name:'USD 420,000.00'})).toBeVisible();
 await page.getByRole('searchbox').fill('zzz');
 await expect(page.getByText('No Deal Brokers match these filters.')).toBeVisible();
 await expect(page).not.toHaveURL(/zzz/);
 expect(searches.some(s=>s.includes('q=zzz'))).toBe(true);
 expect(searches.some(s=>/q=z(&|$)/.test(s))).toBe(false);
 await page.getByRole('button',{name:'Clear filters'}).click();
 await page.getByLabel('Role status').selectOption('active');
 await expect(page).toHaveURL(/status=active/);
 await page.screenshot({path:'test-results/brokers-list.png',fullPage:true});

 await page.getByRole('link',{name:'Synthetic Trading'}).click();
 await expect(page).toHaveURL(new RegExp(`/deal-brokers/${broker}/overview$`));
 await expect(page.getByText('Rice export')).toBeVisible();
 await page.screenshot({path:'test-results/brokers-profile.png',fullPage:true});
 for(const [tab,empty] of [['Documents','No application documents.'],['Bank accounts','No bank accounts.'],['History','No status changes recorded.'],['Overview','Rice export']]){
  await page.getByRole('navigation',{name:'Deal Broker sections'}).getByRole('link',{name:tab}).click();
  await expect(page.getByText(empty)).toBeVisible();
 }
 expect(views).toBe(1);

 await page.getByRole('button',{name:'Suspend',exact:true}).click();
 await page.getByLabel('Audit reason (required)').fill('Synthetic reason');
 await page.getByRole('button',{name:'Confirm change'}).click();
 await expect(page.getByText('Someone else changed this record.')).toBeVisible();
 await expect(page.getByRole('button',{name:'Confirm change'})).toBeDisabled();
 await page.getByRole('button',{name:'Use latest record'}).click();
 await page.getByLabel('Audit reason (required)').fill('Synthetic reason');
 await page.getByRole('button',{name:'Confirm change'}).click();
 await expect(page.getByRole('button',{name:'Reactivate'})).toBeEnabled();
 expect(commands.map(c=>[c.roleVersion,c.status])).toEqual([[1,'suspended'],[2,'suspended']]);
});
