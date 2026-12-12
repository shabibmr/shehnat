import {test} from 'node:test';import assert from 'node:assert/strict';import {evaluateQueueAlerts} from '../dist/queue-alert-evaluation.js';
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
