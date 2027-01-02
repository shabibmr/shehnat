import {describe,expect,it,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {MemoryRouter} from 'react-router';
import {QueryClient,QueryClientProvider} from '@tanstack/react-query';
import type {ReactNode} from 'react';
import type {Deal,DealShipment,EscrowEntry,Payout} from '../api/deals';
import {EscrowCard,FundingCard} from '../components/DealEscrow';
import {PayoutView} from '../components/PayoutPanel';
import {ActiveDealsPage,OpportunitiesPage,ShipmentsPage,pendingActions,textFilter} from './DealListPages';

vi.mock('../auth/auth',()=>({useMe:()=>({id:'staff',permissions:[]})}));
const id=(n:number)=>`01900000-0000-7000-8000-00000000000${n}`;
const at='2026-12-05T10:00:00+00:00';
function render(element:ReactNode,seed:(client:QueryClient)=>void=()=>{},path='/'){
 const client=new QueryClient({defaultOptions:{queries:{retry:false,staleTime:Infinity}}});
 seed(client);
 return renderToStaticMarkup(<QueryClientProvider client={client}><MemoryRouter initialEntries={[path]}>{element}</MemoryRouter></QueryClientProvider>);
}
const seeded=(name:string,filters:object,items:unknown[])=>(client:QueryClient)=>{client.setQueryData([name,'staff',JSON.stringify(filters),null],{items,hasMore:false,nextCursor:null});};
const listing={listingNumber:'L-1',brokerId:id(2),brokerName:'Synthetic trading'};
const deal:Deal={id:id(1),...listing,name:'Synthetic rice',status:'live',originCountryId:id(4),destinationCountryId:id(5),liveAt:at,targetCents:'100001',fundedCents:'100001',remainingCents:'0',
 brokerCents:'20001',investorCents:'80000',treasuryCents:'0',brokerDueCents:'20001',decisionReason:null,shipments:[{id:id(6),name:'Container',opened:true,openedAt:at,stageNo:0,stageName:'Funding open'}],
 escrow:{code:'escrow:1',openedAt:at,balanceCents:'100001',inCents:'100001',outCents:'0'}};

describe('deal lists',()=>{
 it('links every opportunity to its page with exact amounts',()=>{
  const html=render(<OpportunitiesPage/>,seeded('staff-opportunities',{broker:'',q:'',status:'returned',categoryId:'',originCountryId:'',destinationCountryId:''},[{...listing,id:id(1),name:'Synthetic rice',categoryId:id(3),
   originCountryId:id(4),destinationCountryId:id(5),status:'returned',fundingTargetCents:'10000000',expectedSaleCents:'15000000',cycleDays:45,submittedAt:at}]),'/?status=returned&categoryId=bad');
  for(const text of [`href="/listings/${id(1)}"`,'USD 100,000.00','USD 150,000.00','Returned','45 days'])expect(html).toContain(text);
 });
 it('shows who funded a deal',()=>{
  const html=render(<ActiveDealsPage/>,seeded('staff-active-deals',{broker:'',funding:''},[{...listing,id:id(1),name:'Synthetic rice',status:'live',targetCents:'100000',fundedCents:'45000',remainingCents:'55000',fundedPercent:45,
   brokerCents:'20000',investorCents:'25000',treasuryCents:'0',liveAt:at}]));
  for(const text of ['45%','USD 1,000.00','USD 450.00','USD 550.00','USD 200.00','USD 250.00'])expect(html).toContain(text);
 });
 it('opens a shipment by its listing and says what is waiting',()=>{
  const row:DealShipment={...listing,id:id(6),shipmentNumber:1,shipmentName:'Container',listingId:id(1),listingName:'Synthetic rice',status:'live',originCountryId:id(4),destinationCountryId:id(5),
   stageNo:1,stageName:'Goods purchased',currentStep:'Loading',plannedAt:at,late:true,opened:true,awaitingVerification:1,expensesAwaiting:2,changesAwaiting:0};
  const filters={broker:'',status:'',stage:'',lateOnly:''};
  const html=render(<ShipmentsPage/>,seeded('staff-shipments',filters,[row]));
  for(const text of [`href="/shipments/${id(1)}"`,'Goods purchased','Loading','Late','1 step to verify, 2 expenses to decide'])expect(html).toContain(text);
  expect(render(<ShipmentsPage/>,seeded('staff-shipments',filters,[{...row,opened:false}]))).toContain('Not opened');
  expect(pendingActions({awaitingVerification:0,expensesAwaiting:0,changesAwaiting:0})).toBe('None');
  expect([textFilter(' a '),textFilter(' ab ')]).toEqual(['','ab']);
 });
});

describe('escrow',()=>{
 it('shows the balance, each movement and the shipment it became',()=>{
  const entry:EscrowEntry={id:id(7),journalId:id(8),kind:'listing_manager_funding',postedAt:at,amountCents:'20001',balanceCents:'20001',otherSide:'Al-Noor trading',otherSides:1};
  const html=render(<><FundingCard deal={deal}/><EscrowCard deal={deal}/></>,seeded('deal-escrow',{id:id(1)},[entry,{...entry,id:id(9),kind:'settlement_v11_distribution',amountCents:'-130000',otherSide:null,otherSides:4}]));
  for(const text of ['Broker contribution','Al-Noor trading','USD 200.01','USD 1,000.01','Payout','4 accounts','-USD 1,300.00',`href="/shipments/${id(1)}"`])expect(html).toContain(text);
 });
 it('has no account before approval',()=>{
  expect(render(<EscrowCard deal={{...deal,status:'in_review',escrow:null}}/>)).toContain('opens when the opportunity is approved');
  expect(render(<FundingCard deal={{...deal,shipments:[]}}/>)).toContain('becomes a shipment when it is fully funded');
 });
});

describe('payout',()=>{
 const proposal:NonNullable<Payout['proposal']>={id:id(1),revision:1,candidateHash:'a'.repeat(64),state:'proposed',proposedAt:at,proposedByYou:false,proposedByName:'Synthetic ops',decidedAt:null,decidedByName:null,decisionReason:null,
  paidAt:null,paidByName:null,journalId:null,payees:[{kind:'service_fee',partyId:null,name:null,capitalCents:null,resultCents:null,amountCents:'1300'}]};
 const data:Payout={listingId:id(1),listingStatus:'live',revision:1,blockers:[],calculation:null,proposal,approvalEnabled:true,paymentEnabled:true,canPropose:false,canDecide:true,canPay:false};
 const view=(over:Partial<Payout>)=>render(<PayoutView data={{...data,...over}} busy={false} onPropose={()=>{}} onDecide={()=>{}} onPay={()=>{}}/>);
 it('explains what stands in the way',()=>{
  const html=view({proposal:null,canDecide:false,blockers:['shipment_resolution_incomplete','new_code']});
  for(const text of ['every step must be done','New code','No payout has been proposed'])expect(html).toContain(text);
  expect(html).not.toContain('<button');
 });
 it('lets a second person approve and pay, never the one who proposed',()=>{
  expect(view({})).toContain('Approve and pay');
  const own=view({canDecide:false,proposal:{...proposal,proposedByYou:true}});
  expect(own).toContain('A different person in finance must approve it.');
  expect(own).not.toContain('<button');
 });
 it('says plainly when a switch is off or money has not moved',()=>{
  expect(view({approvalEnabled:false})).toContain('You can only return this proposal');
  const noPay=view({paymentEnabled:false});
  expect(noPay).toContain('Approving will not pay anyone yet');
  expect(noPay).not.toContain('Approve and pay');
  const approved=view({canDecide:false,canPay:true,proposal:{...proposal,state:'approved'}});
  for(const text of ['Approved, not paid.','Pay everyone'])expect(approved).toContain(text);
 });
});
