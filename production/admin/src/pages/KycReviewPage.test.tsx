import {describe,expect,it,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {MemoryRouter,Route,Routes} from 'react-router';
import {QueryClient,QueryClientProvider} from '@tanstack/react-query';
import {KycReviewPage} from './KycReviewPage';
import {reviewPath,type KycReview} from '../api/endpoints';
import {DraftOwnerContext} from '../lib/draft';

vi.stubGlobal('sessionStorage',{getItem:()=>null,setItem:()=>{},removeItem:()=>{},key:()=>null,length:0});

const review:KycReview={applicationId:'application',revision:1,version:1,displayName:'Synthetic person',
 submission:{applicationType:'kyc_renewal',idExpiryDate:'2031-01-01'},documents:[],checks:[]};
function render(value:KycReview){
 const client=new QueryClient({defaultOptions:{queries:{retry:false,staleTime:Infinity}}});
 client.setQueryData(['kyc','request'],value);
 return renderToStaticMarkup(<DraftOwnerContext.Provider value="staff"><QueryClientProvider client={client}><MemoryRouter initialEntries={['/kyc/request']}><Routes>
  <Route path="kyc/:id" element={<KycReviewPage/>}/>
 </Routes></MemoryRouter></QueryClientProvider></DraftOwnerContext.Provider>);
}
describe('identity review',()=>{
 it('says a refused renewal leaves the approval in place',()=>{
  const html=render(review);
  for(const text of ['KYC renewal: Synthetic person','2031-01-01','keeps the current approval','the applicant can submit again'])expect(html).toContain(text);
  expect(reviewPath({id:'request',subject_type:'kyc_renewal'})).toBe('/kyc/request');
 });
 it('keeps a first identity check as before',()=>{
  const html=render({...review,submission:{}});
  expect(html).toContain('Identity review: Synthetic person');expect(html).not.toContain('keeps the current approval');
 });
});
