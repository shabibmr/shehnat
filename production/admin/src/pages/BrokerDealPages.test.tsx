import {describe,expect,it,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {MemoryRouter} from 'react-router';
import {QueryClient,QueryClientProvider} from '@tanstack/react-query';
import type {ReactNode} from 'react';
import {ActiveDealsPage,CurrentShipmentsPage,DealList,OpportunityList,PostedOpportunitiesPage,ShipmentList,pendingActions,textFilter} from './BrokerDealPages';
import {decodeActiveDeals,decodeOpportunities,decodeShipments,type ActiveDeal,type CurrentShipment,type Opportunity} from '../api/brokerDeals';

const me={id:'staff',canReopenRegistrations:true};
vi.mock('../auth/auth',()=>({useMe:()=>me}));
const id=(n:number)=>`01900000-0000-7000-8000-00000000000${n}`;
const opportunity:Opportunity={id:id(1),listingNumber:'L-1',name:'Synthetic rice',brokerId:id(2),brokerName:'Synthetic trading',categoryId:id(3),originCountryId:id(4),destinationCountryId:id(5),
 status:'in_review',fundingTargetCents:'10000000',expectedSaleCents:'15000000',cycleDays:45,submittedAt:'2026-12-05T10:00:00+00:00',canOpen:true};
const deal:ActiveDeal={id:id(1),listingNumber:'L-1',name:'Synthetic rice',brokerId:id(2),brokerName:'Synthetic trading',status:'approved',targetCents:'100000',fundedCents:'45000',remainingCents:'55000',
 fundedPercent:45,brokerCents:'20000',investorCents:'25000',treasuryCents:'0',liveAt:null,canOpen:false};
const shipment:CurrentShipment={id:id(6),shipmentNumber:1,shipmentName:'Container',listingId:id(1),listingNumber:'L-1',listingName:'Synthetic rice',brokerId:id(2),brokerName:'Synthetic trading',
 originCountryId:id(4),destinationCountryId:id(5),stageNo:1,stageName:'Goods purchased',currentStep:'Loading',plannedAt:'2026-12-20T00:00:00+00:00',late:true,awaitingVerification:1,expensesAwaiting:2,changesAwaiting:0,canOpen:true};

function render(element:ReactNode,seed:(client:QueryClient)=>void=()=>{},path='/',owner=true){
 me.canReopenRegistrations=owner;
 const client=new QueryClient({defaultOptions:{queries:{retry:false,staleTime:Infinity}}});
 seed(client);
 return renderToStaticMarkup(<QueryClientProvider client={client}><MemoryRouter initialEntries={[path]}>{element}</MemoryRouter></QueryClientProvider>);
}
const seeded=(name:string,filters:object,items:unknown[])=>(client:QueryClient)=>{client.setQueryData([name,'staff',JSON.stringify(filters),null],{items,hasMore:false,nextCursor:null});};
const ofBroker={brokerId:id(2)};

describe('cross-broker lists',()=>{
 it('shows opportunities with exact amounts and links only what this person can open',()=>{
  const open=render(<OpportunityList {...ofBroker}/>,seeded('broker-opportunities',ofBroker,[opportunity]));
  for(const text of [`href="/listings/${id(1)}"`,'Synthetic rice','USD 100,000.00','USD 150,000.00','In review','>45<'])expect(open).toContain(text);
  expect(open).not.toContain('Deal Broker</th>');
  const closed=render(<OpportunityList {...ofBroker}/>,seeded('broker-opportunities',ofBroker,[{...opportunity,canOpen:false}]));
  expect(closed).toContain('Reviewer only');
  expect(closed).not.toContain('href="/listings/');
 });
 it('shows how a deal is funded and by whom',()=>{
  const html=render(<DealList/>,seeded('broker-active-deals',{},[deal]));
  for(const text of [`href="/deal-brokers/${id(2)}"`,'USD 1,000.00','USD 450.00','USD 550.00','45%','USD 200.00','USD 250.00','USD 0.00','Approved'])expect(html).toContain(text);
 });
 it('names a late shipment and what is waiting on it',()=>{
  const html=render(<ShipmentList {...ofBroker}/>,seeded('broker-shipments',ofBroker,[shipment]));
  for(const text of ['Goods purchased','Loading','Late','1 step to verify, 2 expenses to decide'])expect(html).toContain(text);
  const waiting={...shipment,late:false,plannedAt:null,currentStep:null,awaitingVerification:0,expensesAwaiting:0};
  const idle=render(<ShipmentList {...ofBroker}/>,seeded('broker-shipments',ofBroker,[waiting]));
  for(const text of ['No step left','>None<','>—<'])expect(idle).toContain(text);
  expect(pendingActions({awaitingVerification:2,expensesAwaiting:1,changesAwaiting:1})).toEqual(['2 steps to verify','1 expense to decide','1 plan change open']);
 });
 it('says when a list is empty',()=>{
  expect(render(<OpportunityList {...ofBroker}/>,seeded('broker-opportunities',ofBroker,[]))).toContain('This Deal Broker has not submitted a listing.');
  expect(render(<ShipmentList/>,seeded('broker-shipments',{},[]))).toContain('No shipments are in progress.');
 });
 it('gives the pages to the owner only',()=>{
  for(const page of [<PostedOpportunitiesPage/>,<ActiveDealsPage/>,<CurrentShipmentsPage/>]){
   expect(render(page,undefined,'/',false)).toContain('Owner access required.');
   expect(render(page)).toContain('Deal Broker name or party number');
  }
 });
 it('sends only usable text and rejects malformed answers',()=>{
  expect([textFilter(' a '),textFilter(' ab ')]).toEqual(['','ab']);
  const answer=(item:unknown)=>({items:[item],hasMore:false,nextCursor:null});
  for(const [decode,item] of [[decodeOpportunities,opportunity],[decodeActiveDeals,deal],[decodeShipments,shipment]] as const){
   expect(decode(answer(item)).items).toHaveLength(1);
   expect(()=>decode(answer({...item,brokerId:'x'}))).toThrow();
  }
  expect(()=>decodeActiveDeals(answer({...deal,fundedCents:450}))).toThrow();
 });
});
