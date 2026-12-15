import {test} from 'node:test';
import assert from 'node:assert/strict';
import {createMonitoringEvidenceCollector} from '../scripts/a09-monitoring-evidence.mjs';
const families=['registration','local','financial','domain','unhandled'],required=['registration','local','financial','domain','queue'];
const now=Date.parse('2026-12-15T00:00:00.000Z');
const config=()=>({collectorId:'a'.repeat(32),workerInstanceId:'b'.repeat(32),maxCollectionMs:100,maxObservationAgeMs:1000,thresholds:{maxSampleAgeMs:1000,families:Object.fromEntries(families.map(f=>[f,{backlog:'10',oldestBacklogAgeMs:'1000',exhausted:'0',dead:'0'}]))}});
function sample(sequence=1,at=now){
 return {collectorId:'a'.repeat(32),workerInstanceId:'b'.repeat(32),sequence,startedAtMs:at-10,finishedAtMs:at,workerObservedAtMs:at,queue:{sampledAt:new Date(at).toISOString(),families:families.map(family=>({family,backlog:'0',ready:'0',delayed:'0',leased:'0',exhausted:'0',dead:'0',oldestBacklogAgeMs:null}))},worker:{state:'active',families:Object.fromEntries(required.map(f=>[f,'active'])),processLocal:true}};
}
test('a09 monitoring fresh observations yield sanitized local evidence only',()=>{
 const c=createMonitoringEvidenceCollector(config()),s=sample();s.worker.error='private-token';s.queue.payload='private-data';
 const r=c.collect(s,now);assert.equal(r.state,'healthy');assert.equal(r.supervisionVerified,false);assert.equal(r.authenticatedCollectorVerified,false);assert.equal(r.alertDeliveryVerified,false);assert.doesNotMatch(JSON.stringify(r),/private|aaaaaaaa|bbbbbbbb/);
});
test('a09 monitoring rejects wrong collector or worker identity and sequence replay',()=>{
 const c=createMonitoringEvidenceCollector(config());for(const k of ['collectorId','workerInstanceId'])assert.throws(()=>c.collect({...sample(),[k]:'c'.repeat(32)},now),/OBSERVATION_IDENTITY/);
 c.collect(sample(),now);assert.throws(()=>c.collect(sample(),now),/OBSERVATION_SEQUENCE/);
});
test('a09 monitoring rejects stale future or overlong collection windows',()=>{
 const c=createMonitoringEvidenceCollector(config());
 for(const changes of [{startedAtMs:now-101},{finishedAtMs:now+1},{startedAtMs:now+1}])assert.throws(()=>c.collect({...sample(),...changes},now),/OBSERVATION_WINDOW/);
 assert.throws(()=>c.collect(sample(),now+1001),/OBSERVATION_WINDOW/);
});
test('a09 monitoring repeated source timestamps cannot masquerade as new healthy samples',()=>{
 const c=createMonitoringEvidenceCollector(config());c.collect(sample(),now);
 const r=c.collect(sample(2),now);assert.equal(r.state,'unknown');assert.equal(r.queueObservationFresh,false);assert.equal(r.workerObservationFresh,false);
 assert.equal(c.collect(sample(3,now+1),now+1).transition,'recovered');
});
test('a09 monitoring fresh worker degradation and threshold recovery remain explicit',()=>{
 const c=createMonitoringEvidenceCollector(config()),s=sample();s.worker.families.financial='degraded';
 assert.equal(c.collect(s,now).state,'degraded');const next=sample(2,now+1);next.queue.families[0].dead='1';
 assert.equal(c.collect(next,now+1).state,'degraded');assert.equal(c.collect(sample(3,now+2),now+2).transition,'recovered');
});
test('a09 monitoring missing fresh worker cannot be masked by fresh queue',()=>{
 const c=createMonitoringEvidenceCollector(config()),s=sample();s.workerObservedAtMs=now-11;
 const r=c.collect(s,now);assert.equal(r.queueObservationFresh,true);assert.equal(r.workerObservationFresh,false);assert.equal(r.state,'unknown');
});
