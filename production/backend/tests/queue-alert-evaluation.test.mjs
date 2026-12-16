import {test} from 'node:test';import assert from 'node:assert/strict';import {evaluateQueueAlerts,readDisposableQueueAlertPolicy,createDisposableQueueAlertMonitor} from '../dist/queue-alert-evaluation.js';
const sampledAt='2026-12-12T00:00:00Z',now=Date.parse(sampledAt);
const sample=()=>({sampledAt,families:['registration','local','financial','domain','unhandled'].map(family=>({family,backlog:'0',ready:'0',delayed:'0',leased:'0',exhausted:'0',dead:'0',oldestBacklogAgeMs:null}))});
const policy={maxBacklog:'9007199254740992',maxAgeMs:'60000',maxDead:'0',maxSampleAgeMs:30000};
test('queue alerts use explicit policy, exact counters and fixed labels',()=>{
 const v=sample();Object.assign(v.families[0],{backlog:'9007199254740993',ready:'9007199254740992',exhausted:'1',oldestBacklogAgeMs:'60001',dead:'1',payload:'secret'});
 Object.assign(v.families[4],{backlog:'1',ready:'1',oldestBacklogAgeMs:'0'});
 assert.deepEqual(evaluateQueueAlerts(v,policy,now),{sampleState:'current',alerts:[{family:'registration',code:'backlog'},{family:'registration',code:'age'},{family:'registration',code:'dead'},{family:'registration',code:'exhausted'},{family:'unhandled',code:'unhandled'}]});
 assert.deepEqual(evaluateQueueAlerts(v,policy,now+30001),{sampleState:'stale_or_future',alerts:[]});
 assert.deepEqual(evaluateQueueAlerts(v,policy,now-1),{sampleState:'stale_or_future',alerts:[]});
 assert.throws(()=>evaluateQueueAlerts(v,{...policy,maxAgeMs:'-1'},now),/invalid/);
});

test('disposable alert settings are opt-in and complete, with no inferred defaults',()=>{
 assert.equal(readDisposableQueueAlertPolicy({}),undefined);
 assert.throws(()=>readDisposableQueueAlertPolicy({SHEHNAT_QUEUE_MAX_DEAD:'0'}),/invalid/);
 assert.deepEqual(readDisposableQueueAlertPolicy({SHEHNAT_QUEUE_MAX_BACKLOG:'10',SHEHNAT_QUEUE_MAX_AGE_MS:'60000',SHEHNAT_QUEUE_MAX_DEAD:'0',SHEHNAT_QUEUE_MAX_SAMPLE_AGE_MS:'30000'}),{maxBacklog:'10',maxAgeMs:'60000',maxDead:'0',maxSampleAgeMs:30000});
});
test('local monitor emits transitions only and never clears alarms from stale samples',()=>{
 const monitor=createDisposableQueueAlertMonitor(policy),v=sample();
 v.families[0].dead='1';
 assert.deepEqual(monitor(v,now),{sampleState:'current',stateChanged:true,raised:['registration:dead'],cleared:[]});
 assert.deepEqual(monitor(v,now).raised,[]);
 assert.deepEqual(monitor(sample(),now+30001),{sampleState:'stale_or_future',stateChanged:true,raised:[],cleared:[]});
 assert.deepEqual(monitor(sample(),now),{sampleState:'current',stateChanged:true,raised:[],cleared:['registration:dead']});
});
