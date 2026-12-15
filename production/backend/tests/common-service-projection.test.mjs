import {test} from 'node:test';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {validDatabaseText,validDatabaseTimestamp} from '../dist/common-service-projection.js';
import {validateEffectiveLegalDocument,validateEffectiveConsent,validateConsentHistory,validateConsentReceipt} from '../dist/legal-consent.js';
import {validateApplicationCommentPage,validateApplicationCommentReceipt} from '../dist/application-comments.js';
import {validateStaffCommentPage} from '../dist/staff-application-comments.js';
const id='00000000-0000-7000-8000-00000000000a';
const stamp='2024-02-29T23:59:59.123456+05:30';
const malformedTimes=['2026-02-29T00:00:00Z','2026-02-30T12:00:00Z','2026-04-31T00:00:00Z','2026-12-14T24:00:00Z','0000-01-01T00:00:00Z','2026-01-01T00:00:60Z'];
const malformedText=['prefix\u0000suffix','prefix\ud800suffix','prefix\udc00suffix'];
const digest=body=>createHash('sha256').update(body,'utf8').digest('hex');
const doc={id,code:'synthetic',locale:'en',revision:1,title:'Synthetic 😀',body:'UTF-8 café العربية 😀',effectiveFrom:stamp};
const identity={code:doc.code,locale:doc.locale,revision:1,contentHash:digest(doc.body)};
const receipt={id,legalDocumentId:id,contentHash:identity.contentHash,acceptedAt:stamp};
const status={legalDocumentId:id,...identity,accepted:true,acceptedAt:stamp};
const comment={id,body:'Synthetic 😀',visibility:'participant',authoredByMe:true,createdAt:stamp};
test('A02 database projection rejects normalized invalid calendar dates across every legal and comment result',()=>{
 for(const value of [stamp,'2000-02-29T00:00:00Z','2026-12-14T00:00:00.1-04:00'])assert.equal(validDatabaseTimestamp(value),true);
 for(const time of malformedTimes){
  assert.equal(validDatabaseTimestamp(time),false);
  assert.throws(()=>validateEffectiveLegalDocument({...doc,...identity,effectiveFrom:time},doc.code,doc.locale),/legal_content_unavailable/);
  assert.throws(()=>validateEffectiveConsent({...status,acceptedAt:time},doc.code,doc.locale),/legal_content_unavailable/);
  assert.throws(()=>validateConsentHistory({items:[{id,legalDocumentId:id,...identity,acceptedAt:time}],nextBefore:null},1),/legal_content_unavailable/);
  assert.throws(()=>validateConsentReceipt({...receipt,acceptedAt:time},id,identity.contentHash),/legal_content_unavailable/);
  for(const validate of [validateApplicationCommentPage,validateStaffCommentPage])assert.throws(()=>validate({items:[{...comment,createdAt:time}],nextBefore:null},1),/comment_history_unavailable/);
  assert.throws(()=>validateApplicationCommentReceipt({id,applicationId:id,visibility:'participant',createdAt:time},id),/comment_unavailable/);
 }
 assert.deepEqual(validateEffectiveLegalDocument({...doc,...identity},doc.code,doc.locale),{...doc,...identity});
});
test('A02 text rejects values PostgreSQL cannot represent without altering valid Unicode',()=>{
 for(const text of ['','café العربية 😀','\ufffd','\t\n'])assert.equal(validDatabaseText(text),true);
 for(const text of malformedText){
  assert.equal(validDatabaseText(text),false);
  assert.throws(()=>validateEffectiveLegalDocument({...doc,...identity,title:text},doc.code,doc.locale),/legal_content_unavailable/);
  assert.throws(()=>validateEffectiveLegalDocument({...doc,...identity,body:text,contentHash:digest(text)},doc.code,doc.locale),/legal_content_unavailable/);
  for(const validate of [validateApplicationCommentPage,validateStaffCommentPage])assert.throws(()=>validate({items:[{...comment,body:text}],nextBefore:null},1),/comment_history_unavailable/);
 }
 for(const validate of [validateApplicationCommentPage,validateStaffCommentPage])assert.deepEqual(validate({items:[comment],nextBefore:null},1),{items:[comment],nextBefore:null});
});
