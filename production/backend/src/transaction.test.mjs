import test from 'node:test';
import assert from 'node:assert/strict';
import {transaction,submitListing} from './transaction.mjs';
import {transferLines} from './ledger-contract.mjs';
function fixture(fail=false){const calls=[];return {calls,pool:{connect:async()=>({query:async(s,args)=>{calls.push([s,args]);if(fail&&s.startsWith('SELECT'))throw Error('test failure');return {rows:[{version:2}]}},release:()=>calls.push(['release'])})}}}
test('submission uses parameterized transaction',async()=>{const {pool,calls}=fixture();assert.deepEqual(await submitListing(pool,{userId:'actor'},'listing',1),{version:2});assert.equal(calls[0][0],'BEGIN ISOLATION LEVEL READ COMMITTED');assert.deepEqual(calls[1][1],['listing','actor',1]);assert.equal(calls[2][0],'COMMIT');assert.equal(calls[3][0],'release')});
test('rollback and release',async()=>{const {pool,calls}=fixture(true);await assert.rejects(()=>submitListing(pool,{userId:'actor'},'listing',1));assert.equal(calls[2][0],'ROLLBACK');assert.equal(calls[3][0],'release')});
test('balanced transfer shape',()=>{assert.deepEqual(transferLines('a','b','100'),[{account_id:'a',amount_cents:'-100'},{account_id:'b',amount_cents:'100'}]);assert.throws(()=>transferLines('a','a','1'))});
