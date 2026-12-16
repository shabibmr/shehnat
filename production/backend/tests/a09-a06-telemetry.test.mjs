import {test} from 'node:test';
import assert from 'node:assert/strict';
import {generateKeyPairSync,createHash} from 'node:crypto';
import {createA06TelemetryConsumer} from '../scripts/a09-a06-telemetry.mjs';
import {authenticateRecord} from '../scripts/a09-authenticated-evidence.mjs';
const families=['registration','local','financial','domain','queue'];
function fixture(){
 const {privateKey,publicKey}=generateKeyPairSync('ed25519'),fingerprint=createHash('sha256').update(publicKey.export({type:'spki',format:'der'})).digest('hex');
 let now=1000,elapsed=0,state='active';
 const config={collectorId:'a'.repeat(32),workerInstanceId:'b'.repeat(32),signerId:'collector',privateKey,expectedKeyFingerprint:fingerprint,staleAfterMs:100,maxCollectionMs:20,clock:()=>now,monotonic:()=>elapsed,telemetry:{localServiceHealth:()=>({state,processLocal:true,families:Object.fromEntries(families.map(f=>[f,state]))})}};
 const consumer=createA06TelemetryConsumer(config);
 const queue={sampledAt:new Date(now).toISOString(),families:['registration','local','financial','domain','unhandled'].map(family=>({family,backlog:'0',ready:'0',delayed:'0',leased:'0',exhausted:'0',dead:'0',oldestBacklogAgeMs:null}))};
 const anchor={signerId:'collector',spkiSha256:fingerprint,publicKeyPem:publicKey.export({type:'spki',format:'pem'})};
 return {consumer,queue,anchor,config,time:n=>now=n,state:s=>state=s,elapsed:n=>elapsed=n};
}
test('a09 A06 telemetry signs exact queue timestamp and fixed identity',()=>{
 const f=fixture();f.consumer.observeQueue(f.queue);const r=f.consumer.readObservation();
 assert.equal(r.record.queue.sampledAt,f.queue.sampledAt);assert.equal(r.record.sequence,1);
 assert.equal(authenticateRecord({kind:'monitoring-observation',record:r.record,envelope:r.envelope,anchor:f.anchor}).signerId,'collector');
 assert.equal(r.restrictedRuntimeVerified,false);assert.equal(r.productionReady,false);
 assert.throws(()=>authenticateRecord({kind:'monitoring-observation',record:{...r.record,workerInstanceId:'c'.repeat(32)},envelope:r.envelope,anchor:f.anchor}),/SIGNED_BINDING/);
});
test('a09 A06 telemetry retains original queue timestamp and refuses stale queue',()=>{
 const f=fixture();f.consumer.observeQueue(f.queue);f.consumer.readObservation();f.time(1050);
 const r=f.consumer.readObservation();assert.equal(r.record.sequence,2);assert.equal(r.record.queue.sampledAt,f.queue.sampledAt);
 f.time(1101);assert.equal(f.consumer.readObservation().record.queue,null);
});
test('a09 A06 telemetry rejects repeated queue and worker timestamps',()=>{
 const f=fixture();f.consumer.observeQueue(f.queue);f.consumer.readObservation();
 assert.throws(()=>f.consumer.observeQueue(f.queue),/A06_QUEUE_INVALID/);
 assert.throws(()=>f.consumer.readObservation(),/A06_WORKER_REPLAY/);
 f.time(1001);assert.equal(f.consumer.readObservation().record.queue,null);
});
test('a09 A06 telemetry preserves degraded worker transition without readiness claims',()=>{
 const f=fixture();f.consumer.readObservation();f.time(1001);f.state('degraded');
 const r=f.consumer.readObservation();assert.equal(r.record.worker.state,'degraded');assert.equal(r.productionReady,false);
 f.time(1002);f.state('active');assert.equal(f.consumer.readObservation().record.worker.state,'active');
});
test('a09 A06 telemetry rejects wrong key and invalid worker states',()=>{
 const f=fixture();assert.throws(()=>createA06TelemetryConsumer({...f.config,expectedKeyFingerprint:'0'.repeat(64)}),/A06_KEY/);
 f.state('private-error');assert.throws(()=>f.consumer.readObservation(),/A06_WORKER_INVALID/);
});
test('a09 A06 telemetry bounds collection and rejects cancellation and close',()=>{
 const f=fixture();const slow=createA06TelemetryConsumer({...f.config,telemetry:{localServiceHealth(){f.elapsed(21);return f.config.telemetry.localServiceHealth()}}});
 assert.throws(()=>slow.readObservation(),/A06_COLLECTION_LIMIT/);
 const abort=new AbortController();abort.abort();assert.throws(()=>f.consumer.readObservation({signal:abort.signal}),/A06_UNAVAILABLE/);
 f.consumer.close();assert.throws(()=>f.consumer.readObservation(),/A06_UNAVAILABLE/);
});
