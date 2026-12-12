import {test} from 'node:test';import assert from 'node:assert/strict';
import {validateQueueHealth,readOutboxQueueHealth,renderQueueMetrics} from '../dist/outbox-queue-health.js';
const sample=()=>({sampledAt:'2026-12-12T00:00:00Z',families:['registration','local','financial','domain','unhandled'].map(family=>({family,backlog:'0',ready:'0',delayed:'0',leased:'0',exhausted:'0',dead:'0',oldestBacklogAgeMs:null}))});
test('queue health keeps fixed labels, exact decimal counters and no arbitrary fields',async()=>{
 const v=sample();Object.assign(v.families[0],{backlog:'9007199254740993',ready:'9007199254740993',oldestBacklogAgeMs:'123',payload:'secret'});v.secret='secret';
 const result=await readOutboxQueueHealth({async query(sql){assert.match(sql,/outbox_queue_health/);return {rows:[{result:v}]}}});
 assert.equal(result.families[0].backlog,'9007199254740993');assert.ok(!JSON.stringify(result).includes('secret'));
});
test('queue health denies inconsistent, malformed or duplicate observations',()=>{
 for(const mutate of [v=>v.families.pop(),v=>v.families[1].family='registration',v=>v.families[0].ready='1',v=>v.families[0].dead='01',v=>v.families[0].oldestBacklogAgeMs='0',v=>v.families[0].backlog=0,v=>v.sampledAt='invalid']){
  const v=sample();mutate(v);assert.throws(()=>validateQueueHealth(v),/invalid queue health/);
 }
});

test('metrics preserve exact counters and fixed labels; no arbitrary timestamp or payload leaks',()=>{
 const v=sample();Object.assign(v.families[0],{backlog:'9007199254740993',ready:'9007199254740993',oldestBacklogAgeMs:'123',payload:'secret'});
 const text=renderQueueMetrics(v);assert.match(text,/shehnat_outbox_backlog\{family="registration"\} 9007199254740993/);
 assert.match(text,/shehnat_outbox_oldest_backlog_age_milliseconds\{family="registration"\} 123/);
 assert.ok(!text.includes('secret'));assert.ok(!text.includes('oldest_backlog_age_milliseconds{family="local"}'));
 v.sampledAt='January 1 2026 secret';assert.throws(()=>renderQueueMetrics(v),/invalid queue health/);
});
