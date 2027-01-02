import {test,expect} from '@playwright/test';
const id=n=>`01900000-0000-7000-8000-00000000000${n}`;
const at='2026-12-05T10:00:00.000Z',hash='a'.repeat(64);
const me={id:id(9),accountType:'staff',partyId:null,permissions:['treasury.manage'],canReopenRegistrations:false};
const broker={listingNumber:'L-000001',brokerId:id(2),brokerName:'Synthetic Trading'};
const shipment={...broker,id:id(6),shipmentNumber:1,shipmentName:'Reefer 40ft',listingId:id(1),listingName:'Synthetic rice',status:'live',originCountryId:id(4),destinationCountryId:id(5),stageNo:5,stageName:'Goods sold',
 currentStep:null,plannedAt:null,late:false,opened:true,awaitingVerification:0,expensesAwaiting:0,changesAwaiting:0};
const deal={...broker,id:id(1),name:'Synthetic rice',status:'live',originCountryId:id(4),destinationCountryId:id(5),liveAt:at,targetCents:'100001',fundedCents:'100001',remainingCents:'0',brokerCents:'20001',investorCents:'80000',
 treasuryCents:'0',brokerDueCents:'20001',decisionReason:null,shipments:[{id:id(6),name:'Reefer 40ft',opened:true,openedAt:at,stageNo:5,stageName:'Goods sold'}],escrow:{code:'escrow:1',openedAt:at,balanceCents:'230001',inCents:'230001',outCents:'0'}};
const page_=items=>({items,hasMore:false,nextCursor:null});

test('shipments list → one shipment → escrow → a second person approves, and a failed payment stays visible',async({page})=>{
 const sent=[],searches=[];let state='proposed',payFails=true;
 await page.route('**/api/v1/**',async route=>{
  const request=route.request(),url=new URL(request.url()),p=url.pathname,reply=(json,status=200)=>route.fulfill({json,status});
  if(p==='/api/v1/me')return reply(me);
  if(p==='/api/v1/staff/identity')return reply({id:id(9),email:'finance@example.invalid',username:null,displayName:'Synthetic finance',roles:['finance'],roleNames:['finance']});
  if(p==='/api/v1/staff/notifications')return reply({items:[],nextCursor:null,unreadCount:'0'});
  if(p==='/api/v1/staff/overrun/capabilities')return reply({operations:false,finance:true});
  if(p==='/api/v1/meta/countries')return reply({items:[{id:id(4),iso2:'IN',name:'India'},{id:id(5),iso2:'AE',name:'United Arab Emirates'}]});
  if(p.startsWith('/api/v1/meta/'))return reply({items:[]});
  if(p==='/api/v1/staff/shipments'){searches.push(url.searchParams);return reply(page_(url.searchParams.get('broker')==='zzz'?[]:[shipment]));}
  const root='/api/v1/staff/deals/'+id(1);
  if(p===root)return reply(deal);
  if(p===root+'/escrow')return reply(page_([{id:id(7),journalId:id(8),kind:'listing_manager_funding',postedAt:at,amountCents:'20001',balanceCents:'20001',otherSide:'Synthetic Trading',otherSides:1}]));
  if(p===root+'/payout/decision'){sent.push(['decision',request.postDataJSON()]);state='approved';return reply({id:id(3),state});}
  if(p===root+'/payout/payment'){
   sent.push(['payment',request.postDataJSON()]);
   if(payFails){payFails=false;return reply({code:'payout_changed',requestId:'synthetic'},409);}
   state='paid';return reply({id:id(3),state,journalId:id(8),paidAt:at});
  }
  if(p===root+'/payout')return reply({listingId:id(1),listingStatus:state==='paid'?'completed':'live',revision:1,blockers:[],
   calculation:{capitalCents:'100001',salesReceivedCents:'130000',expensesPaidCents:'0',grossCents:'130000',feeCents:'1300',netCents:'128700',brokerShareCents:'51480',investorPoolCents:'77220',payoutCents:'230001'},
   proposal:{id:id(3),revision:1,candidateHash:hash,state,proposedAt:at,proposedByYou:false,proposedByName:'Synthetic ops',decidedAt:null,decidedByName:null,decisionReason:null,paidAt:null,paidByName:null,journalId:null,
    payees:[{kind:'manager_share',partyId:id(2),name:'Synthetic Trading',capitalCents:null,resultCents:null,amountCents:'51480'}]},
   approvalEnabled:true,paymentEnabled:true,canPropose:false,canDecide:state==='proposed',canPay:state==='approved'});
  return reply({code:'not_found',requestId:'test-unexpected'},404);
 });
 await page.goto('/shipments-payouts');
 await page.getByLabel('Bearer token').fill('synthetic-token');
 await page.getByRole('button',{name:'Use token'}).click();
 const main=page.getByRole('main');
 await main.getByRole('link',{name:'Shipments',exact:true}).click();
 await expect(main.getByRole('cell',{name:'India → United Arab Emirates'})).toBeVisible();
 await main.getByLabel('Deal Broker name or party number').fill('zzz');
 await expect(main.getByText('No fully funded opportunity matches here.')).toBeVisible();
 await expect(page).not.toHaveURL(/zzz/);
 await main.getByRole('button',{name:'Clear filters'}).click();
 await main.getByLabel('Status').selectOption('live');
 await expect.poll(()=>searches.at(-1).get('status')).toBe('live');
 await main.getByRole('link',{name:'L-000001'}).click();
 await expect(page).toHaveURL('/shipments/'+id(1));
 await main.getByRole('link',{name:'Escrow'}).click();
 await expect(main.getByRole('cell',{name:'Broker contribution'})).toBeVisible();
 await main.getByRole('link',{name:'Payout'}).click();
 const approve=main.getByRole('button',{name:'Approve and pay'});
 await expect(approve).toBeDisabled();
 await main.getByLabel('Reason (required)').fill('Synthetic check');
 await approve.click();
 await expect(main.getByText('Approved, not paid.')).toBeVisible();
 await expect(main.getByRole('alert')).toContainText('The deal changed.');
 await main.getByRole('button',{name:'Pay everyone'}).click();
 await expect(main.getByText('Paid',{exact:true})).toBeVisible();
 await expect(main.getByRole('button',{name:'Pay everyone'})).toHaveCount(0);
 expect(sent).toEqual([['decision',{proposalId:id(3),candidateHash:hash,action:'approve',reason:'Synthetic check'}],['payment',{proposalId:id(3)}],['payment',{proposalId:id(3)}]]);
});
