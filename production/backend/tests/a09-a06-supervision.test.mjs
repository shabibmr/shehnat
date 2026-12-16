import {test} from 'node:test';
import assert from 'node:assert/strict';
import {generateKeyPairSync,createHash} from 'node:crypto';
import {createA06AuthenticatedSupervision} from '../scripts/a09-a06-supervision.mjs';
const families=['registration','local','financial','domain','queue'];
const queueFamilies=['registration','local','financial','domain','unhandled'];
function fixture(){
 const {privateKey,publicKey}=generateKeyPairSync('ed25519');
 const fingerprint=createHash('sha256').update(publicKey.export({type:'spki',format:'der'})).digest('hex');
 let now=1000,state='active',elapsed=0;
 const collectorId='a'.repeat(32),workerInstanceId='b'.repeat(32);
 const limits={backlog:'0',oldestBacklogAgeMs:'0',exhausted:'0',dead:'0'};
 const config={clock:()=>now,monotonic:()=>elapsed,timeoutMs:100,
 consumerConfig:{collectorId,workerInstanceId,signerId:'collector',privateKey,expectedKeyFingerprint:fingerprint,staleAfterMs:100,maxCollectionMs:20,telemetry:{localServiceHealth:()=>({state,processLocal:true,families:Object.fromEntries(families.map(f=>[f,state]))})}},
 supervisorConfig:{anchor:{signerId:'collector',spkiSha256:fingerprint,publicKeyPem:publicKey.export({type:'spki',format:'pem'})},startedAtMs:1000,maxSilenceMs:100,collectorConfig:{collectorId,workerInstanceId,maxCollectionMs:20,maxObservationAgeMs:100,thresholds:{maxSampleAgeMs:100,families:Object.fromEntries(queueFamilies.map(f=>[f,limits]))}}}};
 const makeQueue=()=>({sampledAt:new Date(now).toISOString(),families:queueFamilies.map(family=>({family,backlog:'0',ready:'0',delayed:'0',leased:'0',exhausted:'0',dead:'0',oldestBacklogAgeMs:null}))});
 return {config,makeQueue,time:n=>now=n,state:s=>state=s};
}
const tick=()=>new Promise(resolve=>setImmediate(resolve));
test('a09 A06 supervision authenticates actual consumer output and preserves failure recovery',async()=>{
 const f=fixture(),s=createA06AuthenticatedSupervision(f.config);
 s.observeQueue(f.makeQueue());const first=await s.sample();assert.equal(first.outcome,'observed');assert.equal(first.evidence.state,'healthy');assert.equal(first.evidence.authenticatedCollectorVerified,true);assert.equal(first.actualWorkerSupervisionVerified,false);
 await tick();f.time(1001);f.state('degraded');s.observeQueue(f.makeQueue());const degraded=await s.sample();assert.equal(degraded.evidence.state,'degraded');
 await tick();f.time(1002);f.state('active');s.observeQueue(f.makeQueue());const recovered=await s.sample();assert.equal(recovered.evidence.state,'healthy');assert.equal(recovered.evidence.transition,'recovered');assert.equal(recovered.productionReady,false);s.close();
});
test('a09 A06 supervision does not renew cached queue freshness',async()=>{
 const f=fixture(),s=createA06AuthenticatedSupervision(f.config);s.observeQueue(f.makeQueue());await s.sample();await tick();f.time(1001);
 const result=await s.sample();assert.equal(result.outcome,'observed');assert.equal(result.evidence.state,'unknown');s.close();
});
test('a09 A06 supervision rejects mismatched identity and budgets',()=>{
 const f=fixture();assert.throws(()=>createA06AuthenticatedSupervision({...f.config,consumerConfig:{...f.config.consumerConfig,workerInstanceId:'c'.repeat(32)}}),/A06_SUPERVISION_IDENTITY/);
 assert.throws(()=>createA06AuthenticatedSupervision({...f.config,timeoutMs:10}),/A06_SUPERVISION_BUDGET/);
});
test('a09 A06 supervision rejects wrong configured verification identity',async()=>{
 const f=fixture(),s=createA06AuthenticatedSupervision({...f.config,supervisorConfig:{...f.config.supervisorConfig,anchor:{...f.config.supervisorConfig.anchor,signerId:'other'}}});
 s.observeQueue(f.makeQueue());const r=await s.sample();assert.equal(r.outcome,'invalid_observation');assert.equal(r.evidence.state,'unknown');s.close();
});
test('a09 A06 supervision closes both observation paths',async()=>{
 const f=fixture(),s=createA06AuthenticatedSupervision(f.config);s.observeQueue(f.makeQueue());const p=s.sample();s.close();assert.equal((await p).outcome,'stopped');assert.throws(()=>s.sample(),/A06_SUPERVISION_CLOSED/);assert.throws(()=>s.observeQueue(f.makeQueue()),/A06_SUPERVISION_CLOSED/);
});
