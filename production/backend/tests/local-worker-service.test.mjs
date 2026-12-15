import {test} from 'node:test';import assert from 'node:assert/strict';import {dispatchLocalEvent,runLocalWorker} from '../dist/local-worker-service.js';
test('successful local dispatch acknowledges within the database command',async()=>{let calls=[];const pool={async query(sql,args){calls.push([sql,args]);return {rows:calls.length===1?[{id:'a',lease_token:'t'}]:[{ok:true}]}}};assert.equal(await dispatchLocalEvent(pool),'published');assert.equal(calls.length,2);assert.deepEqual(calls[1][1],['a','t'])});
test('failed dispatch is never reported published',async()=>{let n=0;const pool={async query(){n++;return {rows:n===1?[{id:'a',lease_token:'t'}]:[{ok:false}]}}};assert.equal(await dispatchLocalEvent(pool),'lease_lost');assert.equal(n,3)});
test('abort before startup makes no database calls',async()=>{const c=new AbortController();c.abort();await runLocalWorker({query(){assert.fail()}},c.signal,()=>assert.fail())});

test('worker privilege checks and polling share a single leased session',async()=>{
 const abort=new AbortController(),calls=[],releases=[];let acquired=0;
 const client={async query(sql){calls.push(sql);if(calls.length===1)return {rows:[Object.fromEntries(['direct','worker','safe_roles','not_database_owner','no_privileged_commands','no_raw_access','commands'].map(k=>[k,true]))]};if(calls.length===2)return {rows:[{safe:true}]};return {rows:[{count:0}]}},release(discard){releases.push(discard)}};
 await runLocalWorker({async connect(){acquired++;return client},query(){assert.fail('unleased query')}},abort.signal,status=>{assert.equal(status,'registration_idle');abort.abort()});
 assert.equal(acquired,1);assert.equal(calls.length,3);assert.deepEqual(releases,[false]);
});
test('unsafe worker session cannot claim an event and is discarded',async()=>{
 let calls=0;const releases=[];
 const client={async query(){calls++;return {rows:[{direct:false}]}},release(discard){releases.push(discard)}};
 await assert.rejects(runLocalWorker({async connect(){return client}},new AbortController().signal,()=>assert.fail()),/unsafe worker identity/);
 assert.equal(calls,1);assert.deepEqual(releases,[true]);
});
test('failed dispatch reports its family, discards the connection and permits shutdown',async()=>{
 let calls=0;const releases=[],reports=[],abort=new AbortController();
 const client={async query(){calls++;if(calls===1)return {rows:[Object.fromEntries(['direct','worker','safe_roles','not_database_owner','no_privileged_commands','no_raw_access','commands'].map(k=>[k,true]))]};if(calls===2)return {rows:[{safe:true}]};throw Error('synthetic query failure')},release(discard){releases.push(discard)}};
 await runLocalWorker({async connect(){return client}},abort.signal,status=>{reports.push(status);if(status==='worker_error')abort.abort()});
 assert.deepEqual(reports,['registration_failed','worker_error']);assert.deepEqual(releases,[true]);
});

test('bounded disposable supervision releases failed lease before stopping and never logs error details',async()=>{
 const reports=[],releases=[];let calls=0,connects=0;
 const client={async query(){calls++;if(calls===1)return {rows:[Object.fromEntries(['direct','worker','safe_roles','not_database_owner','no_privileged_commands','no_raw_access','commands'].map(k=>[k,true]))]};if(calls===2)return {rows:[{safe:true}]};throw Error('private database detail')},release(discard){releases.push(discard)}};
 await assert.rejects(runLocalWorker({async connect(){connects++;return client}},new AbortController().signal,s=>reports.push(s),undefined,1),/worker supervision budget exhausted/);
 assert.equal(connects,1);assert.deepEqual(releases,[true]);assert.deepEqual(reports,['registration_failed','worker_error']);
 await assert.rejects(runLocalWorker({async connect(){assert.fail()}},new AbortController().signal,()=>assert.fail(),undefined,0),/invalid worker supervision budget/);
});

test('local dispatch refuses malformed finish outcome',async()=>{let n=0;const pool={async query(){return {rows:++n===1?[{id:'a',lease_token:'t'}]:n===2?[{ok:false}]:[]}}};await assert.rejects(dispatchLocalEvent(pool),/invalid notice finish outcome/);assert.equal(n,3)});

test('connection acquisition failures consume bounded supervision budget without leaking details',async()=>{
 let attempts=0;const reports=[];
 await assert.rejects(runLocalWorker({async connect(){attempts++;throw Error('private connection details')}},new AbortController().signal,s=>reports.push(s),undefined,1),/worker supervision budget exhausted/);
 assert.equal(attempts,1);assert.deepEqual(reports,['worker_error']);
});
test('connection retry is cancelled during backoff without another acquisition',async()=>{
 let attempts=0;const reports=[],abort=new AbortController();
 await runLocalWorker({async connect(){attempts++;throw Error('private connection details')}},abort.signal,s=>{reports.push(s);queueMicrotask(()=>abort.abort())},undefined,3);
 assert.equal(attempts,1);assert.deepEqual(reports,['worker_error']);
});
test('worker recovers acquisition failure and uses a fresh restricted session',async()=>{
 let attempts=0,calls=0;const reports=[],releases=[],abort=new AbortController();
 const client={async query(){calls++;if(calls===1)return {rows:[Object.fromEntries(['direct','worker','safe_roles','not_database_owner','no_privileged_commands','no_raw_access','commands'].map(k=>[k,true]))]};if(calls===2)return {rows:[{safe:true}]};return {rows:[{count:0}]}},release(discard){releases.push(discard)}};
 await runLocalWorker({async connect(){if(++attempts===1)throw Error('transient private failure');return client}},abort.signal,s=>{reports.push(s);if(s==='registration_idle')abort.abort()},undefined,2);
 assert.equal(attempts,2);assert.equal(calls,3);assert.deepEqual(reports,['worker_error','registration_idle']);assert.deepEqual(releases,[false]);
});

test('failed queue sample remains due on the next supervised cycle',async()=>{
 const abort=new AbortController(),reports=[],releases=[];let samples=0;
 const client={async query(sql){if(sql.includes('outbox_queue_health() result')){samples++;throw Error('private sample failure')}if(sql.includes(' AS safe'))return {rows:[{safe:true}]};return {rows:[Object.fromEntries(['direct','worker','safe_roles','not_database_owner','no_privileged_commands','no_raw_access','commands'].map(k=>[k,true]))]}},release(discard){releases.push(discard)}};
 await runLocalWorker({async connect(){return client}},abort.signal,s=>{reports.push(s);if(s==='worker_error'&&samples===2)abort.abort();if(s==='registration_idle')abort.abort()},()=>assert.fail('failed sample observed'),3);
 assert.equal(samples,2);assert.deepEqual(reports,['queue_failed','worker_error','queue_failed','worker_error']);assert.deepEqual(releases,[true,true]);
});
