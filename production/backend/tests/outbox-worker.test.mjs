import {test} from 'node:test';
import assert from 'node:assert/strict';
import {processOutboxBatch} from '../dist/outbox-worker.js';
function fake(events,ack=true){const calls=[];return {calls,pool:{async query(sql,args){calls.push({sql,args});return {rows:sql.includes('outbox_claim')?events.splice(0,1):[{ok:ack}]}}}}}
const event={id:'id',event_type:'known',aggregate_type:'listing',aggregate_id:'listing',dedupe_key:'stable',payload:{},attempt_count:1,lease_token:'token'};
test('uses durable key, lease token and acknowledges only after handler',async()=>{const {pool,calls}=fake([event]);const result=await processOutboxBatch(pool,new Map([['known',async e=>{assert.equal(e.dedupe_key,'stable');assert.equal(calls.length,1)}]]),new AbortController().signal);assert.deepEqual(result,{published:1,failed:0,lost:0});assert.deepEqual(calls[1].args,['id','token',true,null])});
test('unknown event fails without dispatch; stale lease does not count as delivered',async()=>{const a=fake([event],false);assert.deepEqual(await processOutboxBatch(a.pool,new Map(),new AbortController().signal),{published:0,failed:0,lost:1});assert.deepEqual(a.calls[1].args,['id','token',false,'unsupported_event'])});
