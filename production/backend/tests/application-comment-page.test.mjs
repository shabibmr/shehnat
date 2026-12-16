import {test} from 'node:test';import assert from 'node:assert/strict';import {validateApplicationCommentPage,validateApplicationCommentReceipt} from '../dist/application-comments.js';
const id=n=>'00000000-0000-7000-8000-'+String(n).padStart(12,'0'),row=n=>({id:id(n),body:'participant message',visibility:'participant',authoredByMe:true,createdAt:'2026-01-01T00:00:00Z'});
test('whitelist participant projection and strip extraneous author fields',()=>{const p=validateApplicationCommentPage({items:[{...row(3),authorId:id(2),internalNote:'secret'},row(2)],nextBefore:id(2)},2,id(4));assert.deepEqual(p,{items:[row(3),row(2)],nextBefore:id(2)});assert.equal(p.items[0].authorId,undefined)});
test('fail closed for internal visibility, duplicate or nonadvancing cursors, and malformed metadata',()=>{for(const items of [[{...row(3),visibility:'internal'}],[row(3),row(3)],[row(4)],[{...row(3),authoredByMe:null}]])assert.throws(()=>validateApplicationCommentPage({items,nextBefore:null},2,id(4)),/comment_history_unavailable/);assert.throws(()=>validateApplicationCommentPage({items:[row(3)],nextBefore:id(3)},2),/comment_history_unavailable/);assert.deepEqual(validateApplicationCommentPage({items:[],nextBefore:null},2),{items:[],nextBefore:null})});

test('customer comment receipt binds application identity and rejects private or malformed results',()=>{
 const receipt={id:id(3),applicationId:id(2),visibility:'participant',createdAt:'2026-12-14T05:00:00.123456+00:00'};
 assert.deepEqual(validateApplicationCommentReceipt({...receipt,authorId:id(1),body:'omit'},id(2)),receipt);
 for(const bad of [null,{...receipt,id:'bad'},{...receipt,id:'00000000-0000-7000-8000-00000000000A'},{...receipt,applicationId:id(1)},{...receipt,visibility:'internal'},{...receipt,createdAt:'2026-12-14'},{...receipt,createdAt:'December 2026'}])assert.throws(()=>validateApplicationCommentReceipt(bad,id(2)),/comment_unavailable/);
});
test('customer history rejects whitespace, oversized content and non-database timestamp forms',()=>{
 for(const patch of [{body:' \t\n'},{body:'😀'.repeat(4001)},{createdAt:'2026-12-14'},{createdAt:'December 2026'}])assert.throws(()=>validateApplicationCommentPage({items:[{...row(3),...patch}],nextBefore:null},2),/comment_history_unavailable/);
 const valid={...row(3),createdAt:'2026-12-14T05:00:00.123456+00:00'};
 assert.deepEqual(validateApplicationCommentPage({items:[valid],nextBefore:null},2),{items:[valid],nextBefore:null});
});
