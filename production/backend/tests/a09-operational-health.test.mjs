import {test} from 'node:test';
import assert from 'node:assert/strict';
import {createOperationalHealthEvaluator} from '../dist/a09-operational-health.js';
const now=Date.parse('2026-12-15T00:00:00.000Z');
const families=['registration','local','financial','domain','unhandled'];
const required=['registration','local','financial','domain','queue'];
const policy=()=>({maxSampleAgeMs:1000,families:Object.fromEntries(families.map(f=>[f,{backlog:'9007199254740992',oldestBacklogAgeMs:'1000',exhausted:'0',dead:'0'}]))});
const queue=()=>({sampledAt:new Date(now).toISOString(),families:families.map(family=>({family,backlog:'0',ready:'0',delayed:'0',leased:'0',exhausted:'0',dead:'0',oldestBacklogAgeMs:null}))});
const worker=()=>({state:'active',families:Object.fromEntries(required.map(f=>[f,'active'])),processLocal:true});
const input=()=>({queue:queue(),worker:worker(),workerObservedAtMs:now,nowMs:now});
test('a09 operational healthy sample does not claim readiness or delivery',()=>{
 const e=createOperationalHealthEvaluator(policy());const r=e.evaluate(input());
 assert.equal(r.state,'healthy');assert.equal(r.transition,'initial');assert.deepEqual(r.findings,[]);
 assert.equal(r.productionReady,false);assert.equal(r.deliveryVerified,false);
 assert.equal(e.evaluate(input()).transition,'unchanged');
});
test('a09 operational explicit limits copied and bigint boundary exact',()=>{
 const p=policy(),e=createOperationalHealthEvaluator(p);p.families.local.backlog='9999999999999999999';
 const i=input(),row=i.queue.families[1];
 Object.assign(row,{backlog:'9007199254740992',ready:'9007199254740992',oldestBacklogAgeMs:'1000'});
 assert.equal(e.evaluate(i).state,'healthy');
 row.backlog=row.ready='9007199254740993';
 const r=e.evaluate(i);assert.equal(r.state,'degraded');assert.deepEqual(r.findings,[{family:'local',reason:'backlog'}]);
});
test('a09 operational independent age exhausted and dead limits',()=>{
 const e=createOperationalHealthEvaluator(policy()),i=input();
 Object.assign(i.queue.families[2],{backlog:'1',exhausted:'1',dead:'2',oldestBacklogAgeMs:'1001'});
 assert.deepEqual(e.evaluate(i).findings,[{family:'financial',reason:'oldestBacklogAgeMs'},{family:'financial',reason:'exhausted'},{family:'financial',reason:'dead'}]);
});
test('a09 operational missing malformed and stale queue never healthy',()=>{
 const e=createOperationalHealthEvaluator(policy());
 for(const [q,reason] of [[null,'queue_missing'],[{},'queue_invalid'],[{...queue(),sampledAt:new Date(now-1001).toISOString()},'queue_stale'],[{...queue(),sampledAt:new Date(now+1).toISOString()},'queue_future']]){
  const r=e.evaluate({...input(),queue:q});assert.equal(r.state,'unknown');assert.deepEqual(r.findings,[{family:'queue',reason}]);
 }
});
test('a09 operational worker family degradation cannot be masked',()=>{
 const e=createOperationalHealthEvaluator(policy()),i=input();
 i.worker.families.financial='degraded';
 assert.equal(e.evaluate(i).state,'degraded');
 i.worker.families.financial='stale';assert.equal(e.evaluate(i).state,'degraded');
 i.worker.families.financial='unobserved';assert.equal(e.evaluate(i).state,'unknown');
 i.worker.families.financial='active';assert.equal(e.evaluate(i).transition,'recovered');
});
test('a09 operational missing invalid or old worker observation unknown',()=>{
 const e=createOperationalHealthEvaluator(policy());
 for(const changes of [{worker:null},{worker:{}},{workerObservedAtMs:now-1001},{workerObservedAtMs:now+1},{workerObservedAtMs:null}])assert.equal(e.evaluate({...input(),...changes}).state,'unknown');
});
test('a09 operational degradation dominates unknown and recovery explicit',()=>{
 const e=createOperationalHealthEvaluator(policy()),i=input();
 i.worker=null;i.queue.families[0].dead='1';
 assert.equal(e.evaluate(i).state,'degraded');
 assert.equal(e.evaluate({...input(),queue:null}).transition,'unknown');
 assert.equal(e.evaluate(input()).transition,'recovered');
 assert.throws(()=>e.evaluate({...input(),nowMs:now-1}),/invalid evaluation clock/);
});
test('a09 operational thresholds reject missing extra unsafe and noncanonical values',()=>{
 for(const x of [null,{}, {...policy(),maxSampleAgeMs:0},{...policy(),maxSampleAgeMs:86400001}])assert.throws(()=>createOperationalHealthEvaluator(x),/invalid operational thresholds/);
 for(const n of ['01','-1','10000000000000000000',1]){
  const p=policy();p.families.local.dead=n;assert.throws(()=>createOperationalHealthEvaluator(p),/invalid operational thresholds/);
 }
 const p=policy();p.families.extra=p.families.local;assert.throws(()=>createOperationalHealthEvaluator(p),/invalid operational thresholds/);
});
test('a09 operational evidence excludes raw producer content',()=>{
 const e=createOperationalHealthEvaluator(policy()),i=input();
 i.queue.families[0].payload='PRIVATE-PAYLOAD';i.worker.error='PRIVATE-ERROR';i.worker.families.registration='PRIVATE-LABEL';
 const r=e.evaluate(i);assert.equal(r.state,'unknown');assert.doesNotMatch(JSON.stringify(r),/PRIVATE/);
});
