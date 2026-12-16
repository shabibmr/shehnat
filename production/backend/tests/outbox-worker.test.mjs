import {test} from 'node:test';
import assert from 'node:assert/strict';
import {processOutboxBatch} from '../dist/outbox-worker.js';
function fake(events,ack=true){const calls=[];return {calls,pool:{async query(sql,args){calls.push({sql,args});return {rows:sql.includes('outbox_claim')?events.splice(0,1):[{ok:ack}]}}}}}
const event={id:'id',event_type:'known',aggregate_type:'listing',aggregate_id:'listing',dedupe_key:'stable',payload:{},attempt_count:1,lease_token:'token'};
test('uses durable key, lease token and acknowledges only after handler',async()=>{const {pool,calls}=fake([event]);const result=await processOutboxBatch(pool,new Map([['known',async e=>{assert.equal(e.dedupe_key,'stable');assert.equal(calls.length,1)}]]),new AbortController().signal);assert.deepEqual(result,{published:1,failed:0,lost:0});assert.deepEqual(calls[1].args,['id','token',true,null])});
test('unknown event fails without dispatch; stale lease does not count as delivered',async()=>{const a=fake([event],false);assert.deepEqual(await processOutboxBatch(a.pool,new Map(),new AbortController().signal),{published:0,failed:0,lost:1});assert.deepEqual(a.calls[1].args,['id','token',false,'unsupported_event'])});

test('shutdown during claim does not start a handler and releases the claimed lease',async()=>{
 const controller=new AbortController(),calls=[];
 const pool={async query(sql,args){calls.push(args);if(sql.includes('outbox_claim')){controller.abort();return {rows:[event]}}return {rows:[{ok:true}]}}};
 assert.deepEqual(await processOutboxBatch(pool,new Map([['known',async()=>assert.fail('handler started after shutdown')]]),controller.signal),{published:0,failed:1,lost:0});
 assert.deepEqual(calls[1],['id','token',false,'timeout']);
});
test('malformed multi-row claim is not dispatched',async()=>{
 const pool={async query(){return {rows:[event,event]}}};
 await assert.rejects(processOutboxBatch(pool,new Map([['known',async()=>assert.fail('invalid claim dispatched')]]),new AbortController().signal),/invalid outbox claim count/);
});

test('incomplete durable identity or attempt budget never reaches a handler or finish',async()=>{for(const invalid of [{...event,dedupe_key:''},{...event,lease_token:null},{...event,attempt_count:9},{...event,aggregate_id:''}]){const {pool,calls}=fake([invalid]);await assert.rejects(processOutboxBatch(pool,new Map([['known',async()=>assert.fail('invalid claim dispatched')]]),new AbortController().signal),/invalid outbox claim identity/);assert.equal(calls.length,1)}});
test('ambiguous finish stops further claiming without speculative completion',async()=>{for(const rows of [[],[{ok:'true'}],[{ok:true},{ok:true}]]){const calls=[];let handled=0;const pool={async query(sql,args){calls.push(args);return {rows:sql.includes('outbox_claim')?[event]:rows}}};await assert.rejects(processOutboxBatch(pool,new Map([['known',async()=>{handled++}]]),new AbortController().signal),/invalid outbox finish outcome/);assert.equal(handled,1);assert.equal(calls.length,2)}});
