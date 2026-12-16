import test from 'node:test';
import assert from 'node:assert/strict';
import {calculate,allocate} from './calculator.mjs';
const base={receiptsCents:'2400000',paidCostCents:'1800000',poolPctMillionths:'600000',contributions:[{id:'a',source:'investor',capitalCents:'1600000'},{id:'b',source:'manager',capitalCents:'400000'}]};
test('repository worked example',()=>{const r=calculate(base);assert.equal(r.fee,'24000');assert.equal(r.manager,'230400');assert.equal(r.pool,'345600');assert.equal(r.escrow,'2600000');assert.equal(r.allocations[0].result,'276480')});
test('loss and zero',()=>{const r=calculate({...base,receiptsCents:'1200000'});assert.equal(r.fee,'0');assert.equal(r.manager,'0');assert.equal(r.allocations[0].payout,'1120000');assert.equal(calculate({...base,receiptsCents:'1800000'}).pool,'0')});
test('signed deterministic rounding',()=>{const r=allocate(-2n,[{id:'b',capital:1n},{id:'c',capital:1n},{id:'a',capital:1n}]);assert.deepEqual(r.map(x=>x.result),[-1n,-1n,0n])});
test('fee capped and policy gate',()=>{assert.equal(calculate({...base,receiptsCents:'1800001'}).fee,'1');assert.throws(()=>calculate({...base,shareholderListing:true}));assert.throws(()=>calculate({...base,paidCostCents:'99999999'}))});

import './settlement-preview.test.mjs';

import './settlement-candidate.test.mjs';

import './reference-draft-artifact.test.mjs';

import './calculator-v1.1.test.mjs';
