import {test} from 'node:test';
import assert from 'node:assert/strict';
import {createAsyncMonitoringSampler} from '../scripts/a09-async-monitoring.mjs';
const tick=()=>new Promise(resolve=>setImmediate(resolve));
function fixture(readObservation,opts={}){
 let observations=0,polls=0;
 const sampler=createAsyncMonitoringSampler({readObservation,timeoutMs:100,clock:()=>1000,supervisor:{observe(){observations++;return {state:'healthy',authenticatedCollectorVerified:true}},poll(){polls++;return {state:'healthy'}}},...opts});
 return {sampler,counts:()=>({observations,polls})};
}
test('a09 async monitoring joins callers and observes exactly once',async()=>{
 let resolve;const f=fixture(()=>new Promise(r=>{resolve=r}));
 const first=f.sampler.sample(),second=f.sampler.sample();assert.equal(first,second);await tick();resolve({record:{},envelope:{}});
 assert.equal((await first).outcome,'observed');assert.equal((await second).evidence.state,'healthy');await tick();assert.deepEqual(f.counts(),{observations:1,polls:0});assert.equal(f.sampler.isBusy(),false);
});
test('a09 async monitoring timeout aborts and blocks overlap until late producer finishes',async()=>{
 let resolve,signal;const f=fixture(({signal:s})=>{signal=s;return new Promise(r=>{resolve=r})},{timeoutMs:10});
 const first=f.sampler.sample();assert.equal((await first).outcome,'timeout');assert.equal(signal.aborted,true);assert.equal(f.sampler.isBusy(),true);assert.equal(f.sampler.sample(),first);
 resolve({record:{},envelope:{}});await tick();assert.equal(f.sampler.isBusy(),false);assert.equal(f.counts().observations,0);
});
test('a09 async monitoring rejects late completion even before timer callback',async()=>{
 let elapsed=0;const f=fixture(()=>{elapsed=100;return {record:{},envelope:{}}},{monotonic:()=>elapsed});
 const r=await f.sampler.sample();assert.equal(r.outcome,'timeout');assert.equal(r.evidence.state,'unknown');assert.equal(f.counts().observations,0);
});
test('a09 async monitoring producer failure never leaks raw errors or prior healthy state',async()=>{
 const f=fixture(()=>{throw Error('private-token')});
 const r=await f.sampler.sample();assert.equal(r.outcome,'producer_failed');assert.equal(r.evidence.state,'unknown');assert.doesNotMatch(JSON.stringify(r),/private/);
});
test('a09 async monitoring close aborts active work and rejects new work',async()=>{
 let resolve,signal;const f=fixture(({signal:s})=>{signal=s;return new Promise(r=>{resolve=r})});
 const first=f.sampler.sample();await tick();f.sampler.close();assert.equal((await first).outcome,'stopped');assert.equal(signal.aborted,true);assert.throws(()=>f.sampler.sample(),/SAMPLER_CLOSED/);
 resolve({});await tick();assert.equal(f.counts().observations,0);
});
test('a09 async monitoring invalid signed observation fails closed',async()=>{
 const f=fixture(()=>({record:{},envelope:{}}),{supervisor:{observe(){throw Error('private-signature')},poll(){}}});
 const r=await f.sampler.sample();assert.equal(r.outcome,'invalid_observation');assert.equal(r.evidence.state,'unknown');assert.doesNotMatch(JSON.stringify(r),/private/);
});

test('a09 async monitoring forwards configured lifecycle key fingerprint',async()=>{
 const fingerprint='a'.repeat(64),record={},envelope={};
 const f=fixture(()=>({record,envelope,keyFingerprint:fingerprint}),{supervisor:{observe(r,e,now,key){assert.equal(r,record);assert.equal(e,envelope);assert.equal(now,1000);assert.equal(key,fingerprint);return {state:'healthy',configuredKeyLifecycleVerified:true}},poll(){}}});
 const result=await f.sampler.sample();assert.equal(result.outcome,'observed');assert.equal(result.evidence.configuredKeyLifecycleVerified,true);
});
test('a09 async monitoring invalid clock settles without accepting observation',async()=>{
 const f=fixture(()=>({record:{},envelope:{}}),{clock:()=>{throw Error('private-clock')}});
 const r=await f.sampler.sample();assert.equal(r.outcome,'invalid_observation');assert.equal(r.evidence.state,'unknown');assert.equal(f.counts().observations,0);assert.doesNotMatch(JSON.stringify(r),/private/);
});
test('a09 async monitoring regressing monotonic clock rejects observation',async()=>{
 let now=100;const f=fixture(()=>{now=99;return {record:{},envelope:{}}},{monotonic:()=>now});
 const r=await f.sampler.sample();assert.equal(r.outcome,'invalid_observation');assert.equal(f.counts().observations,0);
});
