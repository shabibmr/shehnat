/** Offline operational health evaluation. No exporter, listener or alert delivery. */
import {validateQueueHealth} from './outbox-queue-health.js';
const families=['registration','local','financial','domain','unhandled'] as const;
const required=['registration','local','financial','domain','queue'] as const;
const limits=['backlog','oldestBacklogAgeMs','exhausted','dead'] as const;
type Family=typeof families[number];
type Limit=typeof limits[number];
type State='healthy'|'degraded'|'unknown';
type Reason='queue_missing'|'queue_invalid'|'queue_stale'|'queue_future'|'worker_missing'|'worker_invalid'|'worker_starting'|'worker_stale'|'worker_degraded'|'backlog'|'oldestBacklogAgeMs'|'exhausted'|'dead';
type Finding={family:Family|'queue'|'worker';reason:Reason};
type Thresholds={maxSampleAgeMs:number;families:Record<Family,Record<Limit,string>>};
const record=(v:unknown):v is Record<string,unknown>=>v!==null&&typeof v==='object'&&!Array.isArray(v);
const count=(v:unknown):v is string=>typeof v==='string'&&/^(0|[1-9][0-9]{0,18})$/.test(v);
function exactKeys(v:Record<string,unknown>,keys:readonly string[]){return Object.keys(v).length===keys.length&&keys.every(k=>Object.hasOwn(v,k))}
function validateThresholds(v:unknown):Thresholds{
 if(!record(v)||!exactKeys(v,['maxSampleAgeMs','families'])||typeof v.maxSampleAgeMs!=='number'||!Number.isSafeInteger(v.maxSampleAgeMs)||v.maxSampleAgeMs<1||v.maxSampleAgeMs>86400000||!record(v.families)||!exactKeys(v.families,families))throw Error('invalid operational thresholds');
 const result={} as Thresholds['families'];
 for(const f of families){
  const row=v.families[f];
  if(!record(row)||!exactKeys(row,limits)||!limits.every(k=>count(row[k])))throw Error('invalid operational thresholds');
  result[f]=Object.fromEntries(limits.map(k=>[k,row[k]])) as Record<Limit,string>;
 }
 return {maxSampleAgeMs:v.maxSampleAgeMs,families:result};
}
/** A06 localServiceHealth is process-local and has no observation timestamp.
 * A collector must wrap it with a UTC epoch millisecond observation time.
 * No raw identifiers or producer error messages are returned.
 */
export function createOperationalHealthEvaluator(thresholds:unknown){
 const policy=validateThresholds(thresholds);
 let previous:State|null=null;
 let lastEvaluation:number|null=null;
 function evaluate(input:{queue:unknown;worker:unknown;workerObservedAtMs:unknown;nowMs:number}){
  const now=input.nowMs;
  if(!Number.isSafeInteger(now)||now<0||(lastEvaluation!==null&&now<lastEvaluation))throw Error('invalid evaluation clock');
  const findings:Finding[]=[];
  let unknown=false,degraded=false;
  const add=(family:Finding['family'],reason:Reason,bad:boolean)=>{
   findings.push({family,reason});if(bad)degraded=true;else unknown=true;
  };
  if(input.queue===null||input.queue===undefined)add('queue','queue_missing',false);
  else{
   let sample:ReturnType<typeof validateQueueHealth>|undefined;
   try{sample=validateQueueHealth(input.queue)}catch{add('queue','queue_invalid',false)}
   if(sample){
    const sampled=Date.parse(sample.sampledAt);
    if(sampled>now)add('queue','queue_future',false);
    else if(now-sampled>policy.maxSampleAgeMs)add('queue','queue_stale',false);
    else for(const row of sample.families){
     const f=row.family as Family;
     for(const key of limits){
      const value=row[key];
      if(value!==null&&BigInt(value)>BigInt(policy.families[f][key]))add(f,key,true);
     }
    }
   }
  }
  const w=input.worker,observed=input.workerObservedAtMs;
  if(w===null||w===undefined)add('worker','worker_missing',false);
  else if(!record(w)||w.processLocal!==true||!record(w.families)||!exactKeys(w.families,required)||!['starting','active','stale','degraded'].includes(String(w.state))||!required.every(k=>['unobserved','active','stale','degraded'].includes(String((w.families as Record<string,unknown>)[k])))||typeof observed!=='number'||!Number.isSafeInteger(observed)||observed<0||observed>now)add('worker','worker_invalid',false);
  else if(now-observed>policy.maxSampleAgeMs)add('worker','worker_stale',false);
  else{
   const states=required.map(k=>(w.families as Record<string,unknown>)[k]);
   if(w.state==='degraded'||states.includes('degraded'))add('worker','worker_degraded',true);
   else if(w.state==='stale'||states.includes('stale'))add('worker','worker_stale',true);
   else if(w.state!=='active'||states.includes('unobserved'))add('worker','worker_starting',false);
  }
  const state:State=degraded?'degraded':unknown?'unknown':'healthy';
  const transition=previous===null?'initial':previous===state?'unchanged':state==='healthy'?'recovered':state==='degraded'?'degraded':'unknown';
  const result={state,previousState:previous,transition,findings,observedAtMs:now,processLocal:true as const,deliveryVerified:false as const,productionReady:false as const};
  previous=state;lastEvaluation=now;
  return result;
 }
 return {evaluate};
}
