import {describe,expect,it,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {MemoryRouter,Route,Routes} from 'react-router';
import {QueryClient,QueryClientProvider} from '@tanstack/react-query';
import {BrokersPage,filtersFromUrl,searchTerm} from './BrokersPage';
import {BrokerProfilePage} from './BrokerProfilePage';
import type {Broker,BrokerProfile} from '../api/dealBrokers';

const me={id:'staff',canReopenRegistrations:true};
vi.mock('../auth/auth',()=>({useMe:()=>me}));
const id='01900000-0000-7000-8000-000000000001';

const row:Broker={id,name:null,limit:'100000000',profileVersion:1,roleVersion:1,status:'suspended',partyNumber:'P-1',displayName:'Synthetic person',email:'broker@example.invalid',countryId:null,kycStatus:'expired',used:'4200',liveListings:3,approvedAt:null};
const profile:BrokerProfile={partyId:id,profileVersion:1,roleVersion:1,roleStatus:'active',kycStatus:'approved',
 party:{partyNumber:'P-1',displayName:'Synthetic person',email:'broker@example.invalid',userStatus:'active',nationalityId:null,residenceCountryId:null,kycVerifiedAt:null,createdAt:'2026-12-01T00:00:00Z',idExpiryDate:null,idExpired:false,idBlocksListings:false},
 trading:{name:'Synthetic trading',registrationCountryId:null,registrationNumber:null,activities:'Rice export',yearsOfExperience:6,previousShipmentCount:14,approvedAt:'2026-12-02T00:00:00Z'},
 exposure:{limitCents:'150000000',usedCents:'42000000',availableCents:'108000000'},listingCounts:{live:2},
 restrictions:[{type:'listing_block',reason:'Synthetic reason',effectiveFrom:'2026-12-03T00:00:00Z',effectiveTo:null}],
 actions:{canSuspend:false,suspendBlockers:['open_listings','active_shareholder'],canReactivate:false,reactivateBlockers:[]}};

function render(path:string,seed:(client:QueryClient)=>void=()=>{},owner=true){
 me.canReopenRegistrations=owner;
 const client=new QueryClient({defaultOptions:{queries:{retry:false,staleTime:Infinity}}});
 seed(client);
 return renderToStaticMarkup(<QueryClientProvider client={client}><MemoryRouter initialEntries={[path]}><Routes>
  <Route path="deal-brokers" element={<BrokersPage/>}/><Route path="deal-brokers/:partyId/:tab?" element={<BrokerProfilePage/>}/>
 </Routes></MemoryRouter></QueryClientProvider>);
}
const directory=(items:Broker[],status='')=>(client:QueryClient)=>{client.setQueryData(['deal-brokers','staff',JSON.stringify({q:'',status,kycStatus:'',countryId:''}),null],{items,hasMore:false,nextCursor:null});};
const opened=(value:BrokerProfile)=>(client:QueryClient)=>{client.setQueryData(['broker-profile','staff',id],value);};

describe('Deal Broker list',()=>{
 it('links each row to its profile and shows exact amounts, falling back to the person name',()=>{
  const html=render('/deal-brokers',directory([row]));
  for(const text of [`href="/deal-brokers/${id}"`,'Synthetic person','P-1','broker@example.invalid','USD 1,000,000.00','USD 42.00','Suspended','Expired','>3<'])expect(html).toContain(text);
  expect(html).not.toContain('Amend exposure');
 });
 it('tells an empty directory apart from filters that match nothing',()=>{
  expect(render('/deal-brokers',directory([]))).toContain('No Deal Brokers yet.');
  expect(render('/deal-brokers?status=active',directory([],'active'))).toContain('No Deal Brokers match these filters.');
 });
 it('is for the owner only',()=>expect(render('/deal-brokers',directory([row]),false)).toContain('Owner access required.'));
 it('accepts only known filter values and never a one-character search',()=>{
  expect(filtersFromUrl(new URLSearchParams({status:'pending',kycStatus:'approved',countryId:'QM',q:'private'}))).toEqual({status:'',kycStatus:'approved',countryId:''});
  expect([searchTerm(' a '),searchTerm(' ab ')]).toEqual(['','ab']);
 });
});

describe('Deal Broker profile',()=>{
 it('shows the header, tabs and overview',()=>{
  const html=render(`/deal-brokers/${id}/overview`,opened(profile));
  for(const text of ['Synthetic trading','P-1','Synthetic reason','Rice export','None (individual trader)','USD 420,000.00','USD 1,080,000.00',`href="/deal-brokers/${id}/documents"`,`href="/deal-brokers/${id}/bank"`,`href="/deal-brokers/${id}/history"`])expect(html).toContain(text);
 });
 it('warns that an expired ID blocks new listings',()=>{
  expect(render(`/deal-brokers/${id}/overview`,opened(profile))).not.toContain('New listings are blocked');
  const html=render(`/deal-brokers/${id}/overview`,opened({...profile,party:{...profile.party,idExpiryDate:'2026-12-31',idExpired:true,idBlocksListings:true}}));
  expect(html).toContain('The approved ID expired on 2026-12-31. New listings are blocked until a renewal is approved.');
 });
 it('disables Suspend and lists why',()=>{
  const html=render(`/deal-brokers/${id}/overview`,opened(profile));
  expect(html).toMatch(/<button[^>]*disabled=""[^>]*>Suspend<\/button>/);
  expect(html).toContain('Has listings in review, awaiting terms, approved or live.');
  expect(html).toContain('Is an active shareholder.');
 });
 it('offers Reactivate to a suspended broker the server says is eligible',()=>{
  const html=render(`/deal-brokers/${id}/overview`,opened({...profile,roleStatus:'suspended',actions:{...profile.actions,canReactivate:true}}));
  expect(html).toMatch(/<button(?:(?!disabled)[^>])*>Reactivate<\/button>/);
  expect(html).not.toContain('is unavailable');
 });
 it('offers no command for a revoked broker',()=>{
  const html=render(`/deal-brokers/${id}/overview`,opened({...profile,roleStatus:'revoked'}));
  expect(html).not.toContain('Amend exposure');
  expect(html).toContain('No actions are available while the role is revoked.');
 });
 it('reports a malformed identifier as not found and reads nothing for non-owners',()=>{
  expect(render('/deal-brokers/hub/overview')).toContain('Deal Broker not found');
  expect(render(`/deal-brokers/${id}/overview`,opened(profile),false)).not.toContain('Synthetic trading');
 });
});
