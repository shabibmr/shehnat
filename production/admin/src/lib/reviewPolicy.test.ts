import {describe,it,expect} from 'vitest';
import {exposureDecision,decisionNeedsReason,validReviewerSelection,shareholderApprovalError} from './reviewPolicy';

describe('review exposure policy',()=>{
 it('uses the configured default for a verified reviewer',()=>{
  expect(exposureDecision('25000000',false,false,'',true,'')).toEqual({exposureLimitCents:'25000000'});
 });
 it('denies unauthorized overrides',()=>{
  expect(exposureDecision('25000000',false,true,'100',true,'reason')).toHaveProperty('error');
 });
 it('requires verified evidence and configured default',()=>{
  expect(exposureDecision('25000000',false,false,'',false,'')).toHaveProperty('error');
  expect(exposureDecision(null,false,false,'',true,'')).toHaveProperty('error');
 });
 it('requires a valid positive override and nonblank reason',()=>{
  for(const input of ['0','-1','1.234','10000000000000000'])expect(exposureDecision('25000000',true,true,input,true,'reason')).toHaveProperty('error');
  expect(exposureDecision('25000000',true,true,'100',true,'   ')).toHaveProperty('error');
  expect(exposureDecision('25000000',true,true,'100',true,'x'.repeat(1001))).toHaveProperty('error');
  expect(exposureDecision('25000000',true,true,'123.45',true,'verified exception')).toEqual({exposureLimitCents:'12345'});
 });
 it('requires reasons for rejection, return and override',()=>{
  expect(decisionNeedsReason('approve')).toBe(false);
  expect(decisionNeedsReason('approve',true)).toBe(true);
  expect(decisionNeedsReason('return')).toBe(true);
  expect(decisionNeedsReason('reject')).toBe(true);
 });
});
describe('eligible reviewer selection',()=>{
 it('rejects empty, unknown and current assignees',()=>{
  const items=[{id:'a'},{id:'b'}];
  expect(validReviewerSelection(items,'','a')).toBe(false);
  expect(validReviewerSelection(items,'c','a')).toBe(false);
  expect(validReviewerSelection(items,'a','a')).toBe(false);
  expect(validReviewerSelection(items,'b','a')).toBe(true);
 });
});

describe('Shareholder final approval policy',()=>{
 const valid={buyerPartyId:'buyer',buyerName:'Synthetic buyer',buyerEligible:true,waiverRequested:true,version:2,canSelectBuyer:true,canAuthorizeWaiver:true,candidates:[],hasMore:false,financialExecutionEnabled:true,financialRulesReady:true,standInCents:'20000',standInBps:2000,shareholderListing:true,managerShareholder:true,independentApprover:true};
 it('requires a current, explicit server classification',()=>{
  for(const review of [undefined,{...valid,shareholderListing:undefined},{...valid,version:1}])expect(shareholderApprovalError(review,2,false)).toMatch(/Reload/);
  expect(shareholderApprovalError(valid,2,true)).toMatch(/Reload/);
 });
 it('rejects missing or closed rules and ineligible or self-authorizing parties',()=>{
  expect(shareholderApprovalError({...valid,financialExecutionEnabled:false},2,false)).toMatch(/release gates/);
  expect(shareholderApprovalError({...valid,financialRulesReady:undefined},2,false)).toMatch(/release gates/);
  expect(shareholderApprovalError({...valid,buyerEligible:false},2,false)).toMatch(/no longer eligible/);
  for(const independentApprover of [false,undefined])expect(shareholderApprovalError({...valid,independentApprover},2,false)).toMatch(/authorizer/);
 });
 it('refuses incomplete waiver terms and permits a complete independent approval',()=>{
  for(const standInCents of [undefined,null,'0','1.25','-20000'])expect(shareholderApprovalError({...valid,standInCents},2,false)).toMatch(/exact-cent/);
  expect(shareholderApprovalError({...valid,buyerPartyId:null},2,false)).toMatch(/exact-cent/);
  expect(shareholderApprovalError(valid,2,false)).toBeUndefined();
 });
 it('does not require shareholder gates for ordinary listings, but does for manager-only classification',()=>{
  const ordinary={...valid,shareholderListing:false,managerShareholder:false,buyerPartyId:null,waiverRequested:false,financialExecutionEnabled:false,financialRulesReady:false};
  expect(shareholderApprovalError(ordinary,2,false)).toBeUndefined();
  expect(shareholderApprovalError({...ordinary,shareholderListing:true,managerShareholder:true},2,false)).toMatch(/release gates/);
 });
});
