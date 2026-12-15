import test from 'node:test';import assert from 'node:assert/strict';
import {validateStaffCommentPage,validateStaffCommentReceipt} from '../dist/staff-application-comments.js';
const id='00000000-0000-7000-8000-000000000002',older='00000000-0000-7000-8000-000000000001';
const item={id,body:'Synthetic internal note',visibility:'internal',authoredByMe:true,createdAt:'2026-12-12T00:00:00Z'};
test('staff comment projection is bounded and strips unintended fields',()=>{
 const r=validateStaffCommentPage({items:[{...item,authorId:older,secret:'private metadata'}],nextBefore:id},1);
 assert.deepEqual(r,{items:[item],nextBefore:id});
 for(const page of [{items:[{...item,visibility:'other'}],nextBefore:null},{items:[item,item],nextBefore:null},{items:[{...item,createdAt:'January 2026'}],nextBefore:null},{items:[item],nextBefore:older}]){
  assert.throws(()=>validateStaffCommentPage(page,2),/comment_history_unavailable/);
 }
 assert.throws(()=>validateStaffCommentPage({items:[item],nextBefore:null},1,id),/comment_history_unavailable/);
});

test('staff history accepts canonical participant timestamps and rejects unreadable bodies',()=>{
 const valid={...item,visibility:'participant',createdAt:'2026-12-14T05:00:00.123456+00:00'};
 assert.deepEqual(validateStaffCommentPage({items:[valid],nextBefore:null},2),{items:[valid],nextBefore:null});
 for(const patch of [{body:'\t\n'},{body:'😀'.repeat(4001)},{createdAt:'2026-12-14'},{authoredByMe:'true'}])assert.throws(()=>validateStaffCommentPage({items:[{...item,...patch}],nextBefore:null},2),/comment_history_unavailable/);
});

test('staff receipt validation rejects misbound authoritative application identity and strips private fields',()=>{
 const receipt={id,applicationId:older,visibility:'participant',createdAt:item.createdAt};
 assert.deepEqual(validateStaffCommentReceipt({...receipt,privateField:'omit'},'participant',older),receipt);
 assert.deepEqual(validateStaffCommentReceipt(receipt,'participant'),receipt);
 for(const bad of [null,[],{...receipt,id:'bad'},{...receipt,applicationId:'bad'},{...receipt,applicationId:id},{...receipt,visibility:'internal'},{...receipt,createdAt:'bad'}])assert.throws(()=>validateStaffCommentReceipt(bad,'participant',older),/comment_unavailable/);
 assert.throws(()=>validateStaffCommentReceipt(receipt,'participant','bad'),/comment_unavailable/);
});
