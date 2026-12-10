import {describe,it,expect} from 'vitest';
import {exposureDecision,decisionNeedsReason,validReviewerSelection} from './reviewPolicy';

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
