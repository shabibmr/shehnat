/** A09 read-only adapter for A06 process-local telemetry and queue callbacks.
 * No worker launch, database connection, restart, or production readiness claim.
 */
import {createHash,createPublicKey,sign} from 'node:crypto';
import {performance} from 'node:perf_hooks';
import {validateQueueHealth} from '../dist/outbox-queue-health.js';
const check=(v,c)=>{if(!v)throw Error(c)};
const ms=v=>Number.isSafeInteger(v)&&v>=0;
const id=v=>typeof v==='string'&&/^[a-f0-9]{32}$/.test(v);
const families=['registration','local','financial','domain','queue'];
const states=['unobserved','active','stale','degraded'];
const canonical=v=>Array.isArray(v)?v.map(canonical):v&&typeof v==='object'?Object.fromEntries(Object.keys(v).sort().map(k=>[k,canonical(v[k])])):v;
const freeze=v=>{if(v&&typeof v==='object'){for(const x of Object.values(v))freeze(x);Object.freeze(v)}return v};
export function createA06TelemetryConsumer({telemetry,collectorId,workerInstanceId,signerId,privateKey,expectedKeyFingerprint,staleAfterMs,maxCollectionMs,clock=Date.now,monotonic=()=>performance.now()}){
 check(typeof telemetry?.localServiceHealth==='function'&&id(collectorId)&&id(workerInstanceId)&&typeof signerId==='string'&&/^[A-Za-z0-9_-]{1,80}$/.test(signerId),'A06_CONTRACT');
 check(ms(staleAfterMs)&&staleAfterMs>0&&staleAfterMs<=86400000&&ms(maxCollectionMs)&&maxCollectionMs>0&&maxCollectionMs<=60000,'A06_POLICY');
 check(privateKey?.type==='private'&&privateKey.asymmetricKeyType==='ed25519','A06_KEY');
 const keyFingerprint=createHash('sha256').update(createPublicKey(privateKey).export({type:'spki',format:'der'})).digest('hex');
 check(keyFingerprint===expectedKeyFingerprint,'A06_KEY');
 let queue=null,lastQueue=-1,lastClock=-1,lastWorker=-1,sequence=0,closed=false,busy=false;
 function time(){const n=clock();check(ms(n)&&n>=lastClock,'A06_CLOCK');lastClock=n;return n}
 function observeQueue(value){
  check(!closed,'A06_CLOSED');
  try{
   const snapshot=validateQueueHealth(value),at=Date.parse(snapshot.sampledAt),now=time();
   check(at<=now&&at>lastQueue&&now-at<=staleAfterMs,'A06_QUEUE_FRESHNESS');
   queue=freeze(snapshot);lastQueue=at;
  }catch(e){queue=null;throw Error('A06_QUEUE_INVALID')}
 }
 function readObservation({signal}={}){
  check(!closed&&!busy&&!signal?.aborted,'A06_UNAVAILABLE');busy=true;
  try{
   const startedAtMs=time(),start=monotonic();
   check(Number.isFinite(start),'A06_CLOCK');
   const raw=telemetry.localServiceHealth(staleAfterMs);
   const observed=time();
   check(observed>lastWorker,'A06_WORKER_REPLAY');
   check(raw?.processLocal===true&&['starting','active','stale','degraded'].includes(raw.state)&&raw.families&&Object.keys(raw.families).length===families.length&&families.every(k=>Object.hasOwn(raw.families,k)&&states.includes(raw.families[k])),'A06_WORKER_INVALID');
   const worker={state:raw.state,processLocal:true,families:Object.fromEntries(families.map(k=>[k,raw.families[k]]))};
   const finishedAtMs=time();
   check(sequence<Number.MAX_SAFE_INTEGER,'A06_SEQUENCE');
   const record=freeze({collectorId,workerInstanceId,sequence:sequence+1,startedAtMs,finishedAtMs,workerObservedAtMs:observed,worker,queue:queue&&finishedAtMs-lastQueue<=staleAfterMs?queue:null});
   const bytes=Buffer.from(JSON.stringify(canonical({format:'shehnat-a09-signed-evidence-v1',kind:'monitoring-observation',signerId,record})));
   check(bytes.length<=16384,'A06_OUTPUT_LIMIT');
   const envelope=freeze({payload:bytes.toString('base64url'),signature:sign(null,bytes,privateKey).toString('base64url')});
   const elapsed=monotonic()-start;
   check(Number.isFinite(elapsed)&&elapsed>=0&&elapsed<=maxCollectionMs&&finishedAtMs-startedAtMs<=maxCollectionMs&&!signal?.aborted,'A06_COLLECTION_LIMIT');
   sequence++;lastWorker=observed;
   return freeze({record,envelope,keyFingerprint,actualWorkerSupervisionVerified:false,restrictedRuntimeVerified:false,productionReady:false});
  }finally{busy=false}
 }
 return {observeQueue,readObservation,close(){closed=true;queue=null}};
}
