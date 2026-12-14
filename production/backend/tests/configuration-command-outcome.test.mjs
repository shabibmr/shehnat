import test from 'node:test';
import assert from 'node:assert/strict';
import {decodeCommandOutcome as decode} from '../dist/configuration-command-outcome.js';
const receipt={id:'recorded',revision:2,executionAuthority:false};
const bind=v=>{assert.deepEqual(v,receipt);return v;};
const absent={state:'not_observed',receipt:null,publicationAuthority:false};
const present={state:'recorded',receipt,publicationAuthority:false};
test('not observed never invokes the receipt binder',()=>assert.deepEqual(decode(absent,()=>{throw Error('unexpected binder');}),{state:'not_observed',receipt:null}));
test('recorded outcome binds exact receipt',()=>assert.deepEqual(decode(present,bind),{state:'recorded',receipt}));
test('receipt binding failure propagates',()=>assert.throws(()=>decode({...present,receipt:{...receipt,revision:3}},bind)));
test('reject unsupported terminal failure and retry authority',()=>{for(const state of ['failed','rejected','not_found','safe_to_replace'])assert.throws(()=>decode({...absent,state},bind));assert.throws(()=>decode({...absent,retryAuthority:true},bind));});
test('reject publication claims and missing authority',()=>{assert.throws(()=>decode({...present,publicationAuthority:true},bind));const {publicationAuthority,...rest}=present;assert.throws(()=>decode(rest,bind));});
test('reject missing or inconsistent receipt',()=>{for(const v of [{...present,receipt:null},{...present,receipt:undefined},{...absent,receipt}, {state:'recorded',publicationAuthority:false}])assert.throws(()=>decode(v,bind));});
test('reject unexpected shapes and inherited properties',()=>{for(const v of [null,[],false,{},Object.create(present),{...present,extra:1}])assert.throws(()=>decode(v,bind));});
test('reject inherited publication authority even with three own keys',()=>{
 const prior=Object.getOwnPropertyDescriptor(Object.prototype,'publicationAuthority');
 Object.defineProperty(Object.prototype,'publicationAuthority',{value:false,configurable:true});
 try {assert.throws(()=>decode({state:'not_observed',receipt:null,unexpected:true},bind));}
 finally {if(prior)Object.defineProperty(Object.prototype,'publicationAuthority',prior);else delete Object.prototype.publicationAuthority;}
});
