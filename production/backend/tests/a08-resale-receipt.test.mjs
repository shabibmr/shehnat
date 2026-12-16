import test from 'node:test';
import assert from 'node:assert/strict';
import {validateResalePreflightReceipt} from '../dist/amendments.js';
const id='12345678-abcd-4321-8765-123456789abc';
const valid={incidentId:id,version:1,amountCents:'12345',countryScreenPassed:true,saleEvidenceChecked:true,knownShareholderBuyer:false,ownerReviewRequired:false,marketPriceReviewRequired:false,buyerIdentityVerificationRequired:true,financialExecutionAuthorized:false};
test('A08 resale receipt boundary accepts exact nonposting producer result',()=>{
 assert.deepEqual(validateResalePreflightReceipt(valid,id.toUpperCase(),1,'12345'),valid);
 const related={...valid,knownShareholderBuyer:true,ownerReviewRequired:true,marketPriceReviewRequired:true};
 assert.deepEqual(validateResalePreflightReceipt(related,id,1,'12345'),related);
});
test('A08 resale receipt boundary rejects inconsistent or authorization-bearing results',()=>{
 const invalid=[null,[],{},...Object.entries({incidentId:'other',version:2,amountCents:'12346',countryScreenPassed:false,saleEvidenceChecked:false,knownShareholderBuyer:'false',ownerReviewRequired:true,marketPriceReviewRequired:true,buyerIdentityVerificationRequired:false,financialExecutionAuthorized:true}).map(([key,value])=>({...valid,[key]:value})),...Object.keys(valid).map(key=>{const copy={...valid};delete copy[key];return copy;})];
 for(const value of invalid)assert.throws(()=>validateResalePreflightReceipt(value,id,1,'12345'),{statusCode:500,code:'internal_error'});
});
