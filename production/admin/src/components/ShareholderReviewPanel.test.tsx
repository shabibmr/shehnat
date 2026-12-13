import {describe,it,expect,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {QueryClient,QueryClientProvider} from '@tanstack/react-query';
import type {ShareholderReview} from '../api/endpoints';
import {ShareholderReviewPanel} from './ShareholderReviewPanel';
vi.mock('../api/endpoints',()=>({api:{shareholderReview:vi.fn(),saveShareholderReview:vi.fn()}}));
const base:ShareholderReview={buyerPartyId:'buyer',buyerName:'Synthetic buyer',buyerEligible:true,waiverRequested:true,version:2,canSelectBuyer:true,canAuthorizeWaiver:true,candidates:[],hasMore:false,financialExecutionEnabled:false,financialRulesReady:true,standInCents:'20000',standInBps:2000,shareholderListing:true,managerShareholder:true,independentApprover:false};
function render(data:ShareholderReview,version=2,disabled=false){
 const client=new QueryClient({defaultOptions:{queries:{retry:false,staleTime:Infinity}}});
 client.setQueryData(['shareholder-review','review'],data);
 return renderToStaticMarkup(<QueryClientProvider client={client}><ShareholderReviewPanel id="review" reviewVersion={version} disabled={disabled} runCommand={async command=>command()}/></QueryClientProvider>);
}
describe('ShareholderReviewPanel',()=>{
 it('distinguishes authorization from actual funding and displays the closed gate',()=>{
 const html=render(base);expect(html).toContain('Authorization recorded (not funded)');expect(html).toContain('Financial execution disabled');expect(html).toContain('USD 200.00');expect(html).toContain('Deal Broker: Shareholder');
 });
 it('reports enabled gates without claiming approval or funding occurred',()=>{
 const html=render({...base,financialExecutionEnabled:true});expect(html).toContain('Release gates enabled');expect(html).toContain('Authorization recorded (not funded)');expect(html).toContain('different authorized staff member');
 });
 it('does not permit a read-only reviewer to edit',()=>{
 expect(render({...base,canSelectBuyer:false,canAuthorizeWaiver:false})).not.toContain('Edit shareholder review');
 });
 it('warns about revoked buyer and disables editing stale versions',()=>{
 const html=render({...base,buyerEligible:false},3);expect(html).toContain('no longer eligible');expect(html).toMatch(/<button[^>]*disabled=""[^>]*>Edit shareholder review/);
 });
 it('disables changes while another review command is pending',()=>{
  expect(render(base,2,true)).toMatch(/<button[^>]*disabled=""[^>]*>Edit shareholder review/);
 });
 it('does not fabricate a stand-in amount when approved parameters are missing',()=>{
 expect(render({...base,standInCents:null,financialRulesReady:false})).toContain('Unavailable');
 });
});
