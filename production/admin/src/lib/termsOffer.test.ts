import {afterEach,describe,it,expect,vi} from 'vitest';
import {invalidateApiSession,setTokenProvider} from '../api/client';
import {termsOfferBody,confirmTermsOffer,matchesTermsOfferConfirmation,submitConfirmedTermsOffer,decodeTermsOfferReceipt,TermsOfferReceiptError} from './termsOffer';
describe('revised terms',()=>{
 it('keeps exact cents and review version',()=>expect(termsOfferBody(3,'20','95','0.01',' reason ')).toEqual({version:3,managerCapitalPct:20,investorProfitPct:95,minimumInvestmentCents:'1',reason:'reason'}));
 it('rejects values outside the existing contract',()=>{for(const input of ['0','1,2','1.234','100000000','-1'])expect(termsOfferBody(3,'20','95',input,'reason')).toBeNull();expect(termsOfferBody(3,'19','95','1','reason')).toBeNull();expect(termsOfferBody(3,'20','96','1','reason')).toBeNull();expect(termsOfferBody(0,'20','95','1','reason')).toBeNull();expect(termsOfferBody(3,'20','95','1',' ')).toBeNull();});
});

const reviewId='01900000-0000-7000-8000-000000000001',other='01900000-0000-7000-8000-000000000002';
const body=termsOfferBody(2,'20','95','0.01',' reason ')!;
const receipt={id:other,approval_request_id:reviewId,listing_version_id:other,proposed_by:other,manager_capital_pct:20,investor_profit_pct:95,minimum_investment_cents:'1',reason:'reason',created_at:'2026-12-11T12:00:00Z',expires_at:'2026-12-25T12:00:00Z'};
afterEach(()=>{vi.unstubAllGlobals();setTokenProvider(async()=>null);invalidateApiSession();});
describe('revised terms command confirmation and receipt',()=>{
 it('rejects an unrepresentable database version',()=>expect(termsOfferBody(2147483648,'20','95','1','reason')).toBeNull());
 it('matches only the exact reviewed request and normalized terms',()=>{
  const confirmed=confirmTermsOffer(reviewId,body);
  expect(matchesTermsOfferConfirmation(confirmed,reviewId,{...body})).toBe(true);
  expect(matchesTermsOfferConfirmation(confirmed,other,body)).toBe(false);
  for(const diff of [{version:3},{managerCapitalPct:21},{investorProfitPct:94},{minimumInvestmentCents:'2'},{reason:'changed'}])
   expect(matchesTermsOfferConfirmation(confirmed,reviewId,{...body,...diff})).toBe(false);
  expect(matchesTermsOfferConfirmation(confirmed,reviewId,null)).toBe(false);
 });
 it('accepts only the canonical receipt and strips unexpected fields',()=>{
  expect(decodeTermsOfferReceipt({...receipt,private_payload:'not projected'},reviewId,body)).toEqual(receipt);
  for(const bad of [null,{}, {...receipt,id:'invalid'}, {...receipt,approval_request_id:other}, {...receipt,listing_version_id:''},
   {...receipt,proposed_by:null}, {...receipt,manager_capital_pct:21}, {...receipt,investor_profit_pct:94},
   {...receipt,minimum_investment_cents:1}, {...receipt,minimum_investment_cents:'2'}, {...receipt,reason:'changed'},
   {...receipt,created_at:'not a date'}, {...receipt,expires_at:receipt.created_at}])
   expect(()=>decodeTermsOfferReceipt(bad,reviewId,body)).toThrow(TermsOfferReceiptError);
 });
 it('does not POST after missing or changed confirmation, or a different session',async()=>{
  const fetchMock=vi.fn(async()=>Response.json(receipt));vi.stubGlobal('fetch',fetchMock);
  const confirmed=confirmTermsOffer(reviewId,body);
  await expect(submitConfirmedTermsOffer(reviewId,body,null)).rejects.toMatchObject({code:'stale_version'});
  await expect(submitConfirmedTermsOffer(reviewId,{...body,version:3},confirmed)).rejects.toMatchObject({code:'stale_version'});
  invalidateApiSession();
  await expect(submitConfirmedTermsOffer(reviewId,body,confirmed)).rejects.toMatchObject({code:'session_changed'});
  expect(fetchMock).not.toHaveBeenCalled();
 });
 it('uses the existing versioned command and exact receipt, with no retry for a mismatched response',async()=>{
  setTokenProvider(async()=> 'synthetic-staff');
  const fetchMock=vi.fn().mockResolvedValueOnce(Response.json(receipt)).mockResolvedValueOnce(Response.json({...receipt,approval_request_id:other}));vi.stubGlobal('fetch',fetchMock);
  const confirmed=confirmTermsOffer(reviewId,body);
  await expect(submitConfirmedTermsOffer(reviewId,body,confirmed)).resolves.toEqual(receipt);
  expect(fetchMock).toHaveBeenCalledWith('/api/v1/staff/listing-reviews/'+reviewId+'/terms-offer',expect.objectContaining({method:'POST',cache:'no-store',body:JSON.stringify(body),headers:expect.objectContaining({Authorization:'Bearer synthetic-staff'})}));
  await expect(submitConfirmedTermsOffer(reviewId,body,confirmed)).rejects.toThrow(TermsOfferReceiptError);
  expect(fetchMock).toHaveBeenCalledTimes(2);
 });
 it('rejects a response body completing after session change',async()=>{
  let started!:()=>void,finish!:(value:unknown)=>void;
  const reading=new Promise<void>(r=>{started=r;});const data=new Promise<unknown>(r=>{finish=r;});
  const response=new Response(null,{status:200});vi.spyOn(response,'json').mockImplementation(()=>{started();return data;});
  const fetchMock=vi.fn(async()=>response);vi.stubGlobal('fetch',fetchMock);
  const pending=submitConfirmedTermsOffer(reviewId,body,confirmTermsOffer(reviewId,body));
  await reading;invalidateApiSession();finish(receipt);
  await expect(pending).rejects.toMatchObject({code:'session_changed'});expect(fetchMock).toHaveBeenCalledTimes(1);
 });
});
