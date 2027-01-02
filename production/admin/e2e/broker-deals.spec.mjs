import {test,expect} from '@playwright/test';
const staff='00000000-0000-4000-8000-000000000002';
const id=n=>`01900000-0000-7000-8000-00000000000${n}`;
const me={id:staff,accountType:'staff',partyId:null,permissions:['listing.review'],canReopenRegistrations:true};
const identity={id:staff,email:'owner@example.invalid',username:null,displayName:'Synthetic owner',roles:['owner']};
const shared={listingNumber:'L-000001',brokerId:id(2),brokerName:'Synthetic Trading'};
const opportunity={...shared,id:id(1),name:'Synthetic basmati rice',categoryId:id(3),originCountryId:id(4),destinationCountryId:id(5),status:'live',fundingTargetCents:'10000000',expectedSaleCents:'15000000',cycleDays:45,submittedAt:'2026-12-05T10:00:00+00:00',canOpen:true};
const deal={...shared,id:id(1),name:'Synthetic basmati rice',status:'live',targetCents:'10000000',fundedCents:'10000000',remainingCents:'0',fundedPercent:100,brokerCents:'2000000',investorCents:'7000000',treasuryCents:'1000000',liveAt:'2026-12-10T09:00:00+00:00',canOpen:false};
const shipment={...shared,id:id(6),shipmentNumber:1,shipmentName:'Reefer 40ft',listingId:id(1),listingName:'Synthetic basmati rice',originCountryId:id(4),destinationCountryId:id(5),stageNo:2,stageName:'Loaded at port',currentStep:'Sea freight',plannedAt:'2026-12-20T00:00:00+00:00',late:true,awaitingVerification:1,expensesAwaiting:0,changesAwaiting:0,canOpen:true};
const profile={partyId:id(2),profileVersion:1,roleVersion:1,roleStatus:'active',kycStatus:'approved',
 party:{partyNumber:'P-000123',displayName:'Synthetic Person',email:'broker@example.invalid',userStatus:'active',nationalityId:null,residenceCountryId:null,kycVerifiedAt:null,createdAt:'2026-12-01T00:00:00Z',idExpiryDate:null,idExpired:false},
 trading:{name:'Synthetic Trading',registrationCountryId:null,registrationNumber:null,activities:null,yearsOfExperience:null,previousShipmentCount:null,approvedAt:'2026-12-02T00:00:00Z'},
 exposure:{limitCents:'150000000',usedCents:'42000000',availableCents:'108000000'},listingCounts:{live:1},restrictions:[],
 actions:{canSuspend:false,suspendBlockers:['open_listings'],canReactivate:false,reactivateBlockers:[]}};
const countries=[{id:id(4),iso2:'IN',name:'India'},{id:id(5),iso2:'AE',name:'United Arab Emirates'}];
const page_=items=>({items,hasMore:false,nextCursor:null});

test('posted opportunities, active deals, current shipments and the broker tabs',async({page})=>{
 const queries={opportunities:[], 'active-deals':[], shipments:[]};
 await page.route('**/api/v1/**',async route=>{
  const url=new URL(route.request().url()),p=url.pathname;
  const fulfill=(json,status=200)=>route.fulfill({json,status});
  if(p==='/api/v1/me')return fulfill(me);
  if(p==='/api/v1/staff/identity')return fulfill(identity);
  if(p==='/api/v1/staff/notifications')return fulfill({items:[],nextCursor:null,unreadCount:'0'});
  if(p==='/api/v1/staff/overrun/capabilities')return fulfill({code:'forbidden',requestId:'synthetic'},403);
  if(p==='/api/v1/meta/countries')return fulfill({items:countries});
  if(p.startsWith('/api/v1/meta/'))return fulfill({items:[]});
  const list={opportunities:[opportunity],'active-deals':[deal],shipments:[shipment]}[p.replace('/api/v1/staff/','')];
  if(list){const name=p.split('/').at(-1);queries[name].push(url.searchParams);return fulfill(page_(url.searchParams.get('broker')==='zzz'?[]:list));}
  if(p===`/api/v1/staff/deal-brokers/${id(2)}`)return fulfill(profile);
  return fulfill({code:'not_found',requestId:'test-unexpected'},404);
 });

 await page.goto('/opportunities');
 await page.getByLabel('Bearer token').fill('synthetic-token');
 await page.getByRole('button',{name:'Use token'}).click();
 const main=page.getByRole('main');
 await main.getByRole('link',{name:'Posted Opportunities'}).click();
 await expect(page).toHaveURL(/\/posted-opportunities$/);
 await expect(main.getByRole('cell',{name:'India to United Arab Emirates'})).toBeVisible();
 await main.getByLabel('Status').selectOption('live');
 await expect(page).toHaveURL(/status=live/);
 await main.getByLabel('Deal Broker name or party number').fill('zzz');
 await expect(main.getByText('No listings match these filters.')).toBeVisible();
 await expect(page).not.toHaveURL(/zzz/);
 expect(queries.opportunities.at(-1).get('status')).toBe('live');

 await page.goto('/active-deals');
 await expect(main.getByRole('cell',{name:'100%'})).toBeVisible();
 await expect(main.getByText('Reviewer only')).toBeVisible();
 await main.getByLabel('Funding').selectOption('full');
 await expect.poll(()=>queries['active-deals'].at(-1).get('funding')).toBe('full');
 await page.screenshot({path:test.info().outputPath('active-deals.png'),fullPage:true});

 await page.goto('/shipments');
 await expect(main.getByRole('cell',{name:'1 step to verify'})).toBeVisible();
 await main.getByLabel('Late only').click();
 await expect(main.getByLabel('Late only')).toBeChecked();
 await expect.poll(()=>queries.shipments.at(-1).get('lateOnly')).toBe('true');
 await page.screenshot({path:test.info().outputPath('shipments.png'),fullPage:true});

 await main.getByRole('link',{name:'Synthetic Trading'}).click();
 await expect(page).toHaveURL(new RegExp(`/deal-brokers/${id(2)}/overview`));
 await main.getByRole('link',{name:'Listings',exact:true}).click();
 await expect(main.getByRole('cell',{name:'Synthetic basmati rice'})).toBeVisible();
 expect(queries.opportunities.at(-1).get('brokerId')).toBe(id(2));
 await main.getByRole('link',{name:'Shipments',exact:true}).click();
 await expect(main.getByRole('cell',{name:'Sea freight'})).toBeVisible();
 expect(queries.shipments.at(-1).get('brokerId')).toBe(id(2));
});
