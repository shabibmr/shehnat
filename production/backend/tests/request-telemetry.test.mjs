import {test} from 'node:test';import assert from 'node:assert/strict';import Fastify from 'fastify';import {createRequestTelemetry,registerRequestTelemetry} from '../dist/request-telemetry.js';
test('only registered templates; bounded unmatched cardinality; 5xx count',()=>{const m=createRequestTelemetry();m.register('GET','/api/v1/items/:id');m.record('GET','/api/v1/items/:id',200,20);for(let i=0;i<1000;i++)m.record('GET','/secret-'+i,503,100);const s=m.snapshot();assert.equal(s.series.length,2);assert.equal(s.series.find(x=>x.route==='GET unmatched').errors,1000);assert.equal(JSON.stringify(s).includes('/secret-'),false)});
test('Fastify response hook records route template not path, query or body',async()=>{const app=Fastify({logger:false});const metrics=registerRequestTelemetry(app);app.get('/items/:id',async()=>({ok:true}));try{const r=await app.inject('/items/private-id?token=private-token');assert.equal(r.statusCode,200);await app.inject('/unknown/private-id');const json=JSON.stringify(metrics.snapshot());assert.match(json,/items\/:id/);assert.doesNotMatch(json,/private-id|private-token/);assert.match(json,/unmatched/)}finally{await app.close()}});

test('counts client and server errors separately and returns isolated latency snapshots',()=>{const m=createRequestTelemetry();m.register('POST','/payments');m.record('POST','/payments',400,5);m.record('POST','/payments',403,250);m.record('POST','/payments',503,1000);m.record('POST','/payments',200,20);const first=m.snapshot().series[0];assert.equal(first.count,4);assert.equal(first.clientErrors,2);assert.equal(first.errors,1);assert.equal(first.totalMs,1275);assert.equal(first.maxMs,1000);assert.equal(first.buckets.reduce((a,b)=>a+b,0),4);first.buckets[0]=999;assert.equal(m.snapshot().series[0].buckets[0],1)});

test('fractional latency above every threshold belongs to the next bucket',()=>{
 const limits=[10,50,100,250,500,1000,5000,15000];
 for(let i=0;i<limits.length;i++){
  const m=createRequestTelemetry();m.register('GET','/health');
  const limit=limits[i];
  assert.equal(m.record('GET','/health',200,limit-0.1).latencyMs,limit);
  assert.equal(m.record('GET','/health',200,limit).latencyMs,limit);
  assert.equal(m.record('GET','/health',200,limit+0.1).latencyMs,limit+1);
  const series=m.snapshot().series[0];
  assert.equal(series.buckets[i],2);
  assert.equal(series.buckets[i+1],1);
  assert.equal(series.buckets.reduce((a,b)=>a+b,0),3);
  assert.equal(series.maxMs,limit+1);
  assert.equal(series.totalMs,3*limit+1);
 }
});
test('invalid durations stay finite and huge durations retain the existing cap',()=>{
 const m=createRequestTelemetry();m.register('GET','/health');
 for(const duration of [NaN,Infinity,-Infinity,-1,0]){
  assert.equal(m.record('GET','/health',200,duration).latencyMs,0);
 }
 assert.equal(m.record('GET','/health',200,Number.MAX_VALUE).latencyMs,2147483647);
 const series=m.snapshot().series[0];
 assert.equal(series.buckets[0],5);
 assert.equal(series.buckets.at(-1),1);
 assert.equal(series.totalMs,2147483647);
});
