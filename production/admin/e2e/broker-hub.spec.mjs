import {test,expect} from '@playwright/test';
const staff='00000000-0000-4000-8000-000000000002';
const me={id:staff,accountType:'staff',partyId:null,permissions:['application.review','listing.review'],canReopenRegistrations:true};
const identity={id:staff,email:'owner@example.invalid',username:null,displayName:'Synthetic owner',roles:['owner'],roleNames:['owner']};
const overview={asOf:'2027-01-02T10:00:00+00:00',brokers:{active:7,suspended:2,revoked:0},pendingRegistrations:3,pendingListingReviews:4,
 listingsByStatus:{in_review:4,live:5,completed:11},activeDeals:{count:6,targetCents:'125000000',fundedCents:'98000000'},
 exposure:{limitCents:'900000000',usedCents:'310000000'},brokerContributionsCents:null,lateShipments:2};

test('Broker Hub numbers open the matching lists',async({page})=>{
 const asked=[];
 await page.route('**/api/v1/**',async route=>{
  const url=new URL(route.request().url()),p=url.pathname;
  const fulfill=(json,status=200)=>route.fulfill({json,status});
  if(p==='/api/v1/me')return fulfill(me);
  if(p==='/api/v1/staff/identity')return fulfill(identity);
  if(p==='/api/v1/staff/notifications')return fulfill({items:[],nextCursor:null,unreadCount:'0'});
  if(p==='/api/v1/staff/overrun/capabilities')return fulfill({operations:true,finance:true});
  if(p.startsWith('/api/v1/meta/'))return fulfill({items:[]});
  if(p==='/api/v1/staff/deal-brokers/overview')return fulfill(overview);
  if(p==='/api/v1/staff/shipments'||p==='/api/v1/staff/opportunities'){asked.push(url);return fulfill({items:[],hasMore:false,nextCursor:null});}
  return fulfill({code:'not_found',requestId:'test-unexpected'},404);
 });

 await page.goto('/brokers');
 await page.getByLabel('Bearer token').fill('synthetic-token');
 await page.getByRole('button',{name:'Use token'}).click();
 const main=page.getByRole('main');
 const row=label=>main.locator('.details-row').filter({has:page.getByRole('link',{name:label,exact:true})});
 await expect(row('Broker registrations')).toContainText('3');
 await expect(row('Funded')).toContainText('USD 980,000.00');
 await expect(row('Broker contributions on live deals')).toContainText('Unavailable');
 await expect(row('Returned')).toContainText('0');
 await expect(main.getByRole('link',{name:'Deal Brokers',exact:true})).toBeVisible();
 await page.screenshot({path:test.info().outputPath('broker-hub.png'),fullPage:true});

 await main.getByRole('link',{name:'Late shipments'}).click();
 await expect(page).toHaveURL(/\/shipments\?lateOnly=true$/);
 await expect.poll(()=>asked.at(-1)?.searchParams.get('lateOnly')).toBe('true');
 await page.goBack();
 await main.getByRole('link',{name:'Completed',exact:true}).click();
 await expect.poll(()=>asked.at(-1)?.searchParams.get('status')).toBe('completed');
});
