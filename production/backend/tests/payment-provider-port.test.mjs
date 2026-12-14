import {test} from 'node:test';import assert from 'node:assert/strict';import {createHash} from 'node:crypto';import {verifyPaymentEvidence,classifyPaymentEvidence} from '../dist/payment-provider-port.js';
const raw=Buffer.from('{"synthetic":true}'),signal=new AbortController().signal;
const event={providerCode:'synthetic',eventId:'evt_1',transactionRef:'txn_1',merchantReference:'order_1',currency:'USD',amountCents:'9007199254740993',feeCents:'0',outcome:'confirmed'};
const provider={providerCode:'synthetic',async verify(bytes){assert.deepEqual(bytes,raw);return {...event,secret:'never_return'}}},providers=new Map([['synthetic',provider]]);
test('only configured verifier can normalize exact raw bytes',async()=>{await assert.rejects(verifyPaymentEvidence('synthetic',raw,{},new Map(),signal),/not configured/);const evidence=await verifyPaymentEvidence('synthetic',raw,{},providers,signal);assert.equal(evidence.payloadHash,createHash('sha256').update(raw).digest('hex'));assert.equal(evidence.secret,undefined);assert.equal(evidence.executionEnabled,false)});
test('replay, conflict, amounts and nonfinal results never authorize credit',async()=>{const e=await verifyPaymentEvidence('synthetic',raw,{},providers,signal);const request={...event,status:'pending'};assert.equal(classifyPaymentEvidence(e,request,null).disposition,'confirmed_evidence_only');assert.equal(classifyPaymentEvidence(e,request,e).disposition,'replay');assert.equal(classifyPaymentEvidence(e,request,{...e,payloadHash:'a'.repeat(64)}).disposition,'conflict');assert.equal(classifyPaymentEvidence(e,{...request,amountCents:'1'},null).disposition,'review');assert.equal(classifyPaymentEvidence({...e,feeCents:'1'},request,null).creditEnabled,false)});

test('same raw hash with different normalized metadata is not a replay',async()=>{const e=await verifyPaymentEvidence('synthetic',raw,{},providers,signal);for(const change of [{transactionRef:'other'},{amountCents:'1'},{feeCents:null},{outcome:'failed'}])assert.equal(classifyPaymentEvidence(e,null,{...e,...change}).disposition,'conflict')});

import {comparePaymentLookup} from '../dist/payment-provider-port.js';
test('lookup identity and exact amounts must agree, no finality inferred',async()=>{const e=await verifyPaymentEvidence('synthetic',raw,{},providers,signal);let result={status:'found',event:{...event}};const provider={providerCode:'synthetic',async lookup(identity){assert.deepEqual(identity,{providerCode:'synthetic',transactionRef:'txn_1',merchantReference:'order_1'});return result}};const map=new Map([['synthetic',provider]]);let r=await comparePaymentLookup(e,map,signal);assert.equal(r.disposition,'matched_evidence_only');assert.equal(r.externalFinalityVerified,false);assert.equal(r.creditEnabled,false);result.event.amountCents='9007199254740992';r=await comparePaymentLookup(e,map,signal);assert.deepEqual(r.reasons,['provider_amount_mismatch']);result={status:'not_found'};assert.equal((await comparePaymentLookup(e,map,signal)).disposition,'unresolved');assert.equal((await comparePaymentLookup(e,new Map(),signal)).disposition,'unavailable')});

test('reject duplicate case-insensitive headers, unsafe lines and oversized header envelopes before verifier',async()=>{let calls=0;const map=new Map([['synthetic',{providerCode:'synthetic',async verify(){calls++;return event}}]]);for(const headers of [{'X-Signature':'a','x-signature':'b'},{'x-signature':'a\r\nb'},{'x-signature':'a'.repeat(8193)},Object.fromEntries(Array.from({length:65},(_,i)=>['x-'+i,'a']))])await assert.rejects(verifyPaymentEvidence('synthetic',raw,headers,map,signal),/invalid payment headers/);assert.equal(calls,0)});

test('an aborted verification does not wait for a non-cooperative verifier',async()=>{const controller=new AbortController();let started;const entered=new Promise(r=>{started=r});const map=new Map([['synthetic',{providerCode:'synthetic',async verify(){started();return new Promise(()=>{})}}]]);const work=verifyPaymentEvidence('synthetic',raw,{},map,controller.signal);await entered;controller.abort();await assert.rejects(work,/payment verification failed/)});
test('an interrupted lookup remains unavailable and never authorizes a retry or credit',async()=>{const e=await verifyPaymentEvidence('synthetic',raw,{},providers,signal);const controller=new AbortController();let started;const entered=new Promise(r=>{started=r});const map=new Map([['synthetic',{providerCode:'synthetic',async lookup(){started();return new Promise(()=>{})}}]]);const work=comparePaymentLookup(e,map,controller.signal);await entered;controller.abort();const r=await work;assert.equal(r.disposition,'unavailable');assert.equal(r.creditEnabled,false);assert.equal(r.payoutEnabled,false);assert.equal(r.externalFinalityVerified,false)});


test('lookup compares against the original verified evidence even if caller changes it in flight',async()=>{
 const evidence=await verifyPaymentEvidence('synthetic',raw,{},providers,signal);
 const map=new Map([['synthetic',{providerCode:'synthetic',async lookup(identity){
  assert.equal(identity.transactionRef,'txn_1');
  // Simulate mutable caller state changing while an external lookup is in flight.
  await Promise.resolve();
  evidence.amountCents='1';evidence.transactionRef='txn_other';evidence.feeCents='2';
  return {status:'found',event:{...event,amountCents:'1',transactionRef:'txn_other',feeCents:'2'}};
 }}]]);
 const result=await comparePaymentLookup(evidence,map,signal);
 assert.equal(result.disposition,'review');
 assert.deepEqual(result.reasons,['provider_identity_mismatch','provider_amount_mismatch','provider_fee_mismatch']);
 assert.equal(result.creditEnabled,false);assert.equal(result.payoutEnabled,false);assert.equal(result.externalFinalityVerified,false);
});
