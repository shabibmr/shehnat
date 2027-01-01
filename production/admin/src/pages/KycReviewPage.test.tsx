import {describe,expect,it,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {MemoryRouter,Route,Routes} from 'react-router';
import {QueryClient,QueryClientProvider} from '@tanstack/react-query';
import {KycReviewPage} from './KycReviewPage';
import type {KycReview} from '../api/endpoints';
import {DraftOwnerContext} from '../lib/draft';

vi.stubGlobal('sessionStorage',{getItem:()=>null,setItem:()=>{},removeItem:()=>{},key:()=>null,length:0});

const review:KycReview={applicationId:'application',applicationType:'kyc_renewal',previousExpiryDate:'2026-12-31',revision:1,version:1,displayName:'Synthetic person',
 submission:{idExpiryDate:'2031-01-01'},documents:[],checks:[]};
function render(value:KycReview){
 const client=new QueryClient({defaultOptions:{queries:{retry:false,staleTime:Infinity}}});
 client.setQueryData(['kyc','request'],value);
 return renderToStaticMarkup(<DraftOwnerContext.Provider value="staff"><QueryClientProvider client={client}><MemoryRouter initialEntries={['/kyc-renewals/request']}><Routes>
  <Route path="kyc-renewals/:id" element={<KycReviewPage/>}/>
 </Routes></MemoryRouter></QueryClientProvider></DraftOwnerContext.Provider>);
}
describe('identity review',()=>{
 it('shows a renewal with the old and new expiry dates',()=>{
  const html=render(review);
  for(const text of ['Identity renewal: Synthetic person','ID valid until','2031-01-01','Current approved ID valid until','2026-12-31','leaves the current approval as it is'])expect(html).toContain(text);
 });
 it('says when the earlier approval recorded no expiry',()=>expect(render({...review,previousExpiryDate:null})).toContain('Not recorded'));
 it('keeps a first identity check as before',()=>{
  const html=render({...review,applicationType:'identity_kyc',previousExpiryDate:null});
  expect(html).toContain('Identity review: Synthetic person');expect(html).not.toContain('Current approved ID');
 });
});
