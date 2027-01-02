import {test} from 'node:test';import assert from 'node:assert/strict';import {dispatchLocalEvent,runLocalWorker,createMonitoredLocalWorker,bindMonitoredLocalWorker} from '../dist/local-worker-service.js';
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

const monitoredChecks=()=>Object.fromEntries(['direct','worker','safe_roles','not_database_owner','no_privileged_commands','no_raw_access','commands'].map(k=>[k,true]));
const monitoredQueue=()=>({sampledAt:new Date(1000).toISOString(),families:['registration','local','financial','domain','unhandled'].map(family=>({family,backlog:'0',ready:'0',delayed:'0',leased:'0',exhausted:'0',dead:'0',oldestBacklogAgeMs:null}))});
test('monitored worker observes actual restricted polling across all five families',async()=>{
 const abort=new AbortController(),releases=[],observations=[];let n=0,now=0,worker;
 const client={async query(sql){n++;if(n===1)return {rows:[monitoredChecks()]};if(n===2)return {rows:[{safe:true}]};if(sql.includes('outbox_queue_health() result'))return {rows:[{result:monitoredQueue()}]};if(sql.includes('deliver_registration_in_app'))return {rows:[{count:0}]};if(sql.includes('kyc_send_renewal_reminders'))return {rows:[{}]};if(sql.includes('outbox_claim_domain_notice')){setImmediate(()=>{observations.push(worker.telemetry.localServiceHealth(100));abort.abort()});return {rows:[]}};if(sql.includes('outbox_claim_'))return {rows:[]};assert.fail('unexpected query')},release(discard){releases.push(discard)}};
 const queues=[];worker=createMonitoredLocalWorker({async connect(){return client}},{maxFailedCycles:2,observeQueue:s=>queues.push(s),now:()=>now});
 assert.equal(worker.telemetry.localServiceHealth(100).state,'starting');
 await worker.run(abort.signal);
 assert.equal(queues.length,1);assert.equal(queues[0].sampledAt,monitoredQueue().sampledAt);
 assert.deepEqual(observations,[{state:'active',families:{registration:'active',local:'active',financial:'active',domain:'active',queue:'active'},processLocal:true}]);
 assert.equal(worker.telemetry.localServiceHealth(100).state,'degraded');assert.deepEqual(releases,[false]);
 await assert.rejects(worker.run(abort.signal),/already started/);
});
test('monitored worker fails closed on runtime denial and never samples or claims',async()=>{
 let n=0;const releases=[];const worker=createMonitoredLocalWorker({async connect(){return {async query(){n++;return {rows:[{direct:false}]}},release(discard){releases.push(discard)}}}},{maxFailedCycles:1,observeQueue:()=>assert.fail()});
 await assert.rejects(worker.run(new AbortController().signal),/unsafe worker identity/);
 assert.equal(n,1);assert.deepEqual(releases,[true]);assert.equal(worker.telemetry.localServiceHealth(100).state,'degraded');
});
test('monitored worker exposes sanitized queue failure and bounded shutdown',async()=>{
 let n=0;const worker=createMonitoredLocalWorker({async connect(){return {async query(){n++;if(n===1)return {rows:[monitoredChecks()]};if(n===2)return {rows:[{safe:true}]};throw Error('private database details')},release(){}}}},{maxFailedCycles:1});
 await assert.rejects(worker.run(new AbortController().signal),/worker supervision budget exhausted/);
 const snapshot=worker.telemetry.snapshot();assert.equal(snapshot.local.queue_failed,1);assert.equal(snapshot.local.worker_error,1);assert.equal(worker.telemetry.localServiceHealth(100).families.queue,'degraded');assert.ok(!JSON.stringify(snapshot).includes('private database details'));
});

test('bound monitored worker forwards authoritative queue sample and closes consumer on shutdown',async()=>{
 const abort=new AbortController(),samples=[],observations=[];let n=0,closed=0,bound;
 const client={async query(sql){n++;if(n===1)return {rows:[monitoredChecks()]};if(n===2)return {rows:[{safe:true}]};if(sql.includes('outbox_queue_health() result'))return {rows:[{result:monitoredQueue()}]};if(sql.includes('deliver_registration_in_app'))return {rows:[{count:0}]};if(sql.includes('kyc_send_renewal_reminders'))return {rows:[{}]};if(sql.includes('outbox_claim_domain_notice')){setImmediate(()=>{observations.push(bound.readObservation());abort.abort()});return {rows:[]}};if(sql.includes('outbox_claim_'))return {rows:[]};assert.fail('unexpected query')},release(){}};
 bound=bindMonitoredLocalWorker({async connect(){return client}},{maxFailedCycles:1,now:()=>0,createConsumer:telemetry=>({observeQueue:s=>samples.push(s),readObservation:()=>telemetry.localServiceHealth(100),close:()=>closed++})});
 assert.equal(bound.readObservation().state,'starting');
 await bound.run(abort.signal);
 assert.equal(samples[0].sampledAt,monitoredQueue().sampledAt);assert.equal(observations[0].state,'active');assert.equal(closed,1);
 assert.throws(()=>bound.readObservation(),/closed/);await assert.rejects(bound.run(abort.signal),/already started/);
});
test('bound worker closes consumer even when restricted runtime rejects startup',async()=>{
 let closed=0;const worker=bindMonitoredLocalWorker({async connect(){return {async query(){return {rows:[{direct:false}]}},release(){}}}},{maxFailedCycles:1,createConsumer:()=>({observeQueue:()=>assert.fail(),readObservation:()=>assert.fail(),close:()=>closed++})});
 await assert.rejects(worker.run(new AbortController().signal),/unsafe worker identity/);assert.equal(closed,1);assert.throws(()=>worker.readObservation(),/closed/);
});
