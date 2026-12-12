import {validateQueueHealth} from './outbox-queue-health.js';
export type QueueAlertPolicy={maxBacklog:string;maxAgeMs:string;maxDead:string;maxSampleAgeMs:number};
const decimal=(s:unknown):s is string=>typeof s==='string'&&/^(0|[1-9][0-9]{0,18})$/.test(s);
/** Pure evaluation; no default business thresholds, transport or deployment. */
export function evaluateQueueAlerts(raw:unknown,policy:QueueAlertPolicy,nowMs:number){
 if(!policy||!decimal(policy.maxBacklog)||!decimal(policy.maxAgeMs)||!decimal(policy.maxDead)||!Number.isSafeInteger(policy.maxSampleAgeMs)||policy.maxSampleAgeMs<1||!Number.isSafeInteger(nowMs)||nowMs<0)throw Error('invalid queue alert policy');
 const sample=validateQueueHealth(raw),sampleAge=nowMs-Date.parse(sample.sampledAt);
 if(sampleAge<0||sampleAge>policy.maxSampleAgeMs)return {sampleState:'stale_or_future' as const,alerts:[]};
 const alerts:{family:string;code:'backlog'|'age'|'dead'|'exhausted'|'unhandled'}[]=[];
 for(const row of sample.families){
  if(BigInt(row.backlog)>BigInt(policy.maxBacklog))alerts.push({family:row.family,code:'backlog'});
  if(row.oldestBacklogAgeMs!==null&&BigInt(row.oldestBacklogAgeMs)>BigInt(policy.maxAgeMs))alerts.push({family:row.family,code:'age'});
  if(BigInt(row.dead)>BigInt(policy.maxDead))alerts.push({family:row.family,code:'dead'});
  if(BigInt(row.exhausted)>0n)alerts.push({family:row.family,code:'exhausted'});
  if(row.family==='unhandled'&&BigInt(row.backlog)>0n)alerts.push({family:row.family,code:'unhandled'});
 }
 return {sampleState:'current' as const,alerts};
}

/** All four settings are explicit. No inferred or production default thresholds. */
export function readDisposableQueueAlertPolicy(env:NodeJS.ProcessEnv):QueueAlertPolicy|undefined{
 const names=['SHEHNAT_QUEUE_MAX_BACKLOG','SHEHNAT_QUEUE_MAX_AGE_MS','SHEHNAT_QUEUE_MAX_DEAD','SHEHNAT_QUEUE_MAX_SAMPLE_AGE_MS'] as const;
 const values=names.map(key=>env[key]);
 if(values.every(v=>v===undefined))return undefined;
 if(values.some(v=>!decimal(v)))throw Error('invalid queue alert policy');
 const [maxBacklog,maxAgeMs,maxDead,sampleAge]=values as string[];
 const maxSampleAgeMs=Number(sampleAge);
 if(!Number.isSafeInteger(maxSampleAgeMs)||maxSampleAgeMs<1)throw Error('invalid queue alert policy');
 return {maxBacklog,maxAgeMs,maxDead,maxSampleAgeMs};
}
/** Process-local transition observations only. Stale samples never clear existing alerts. */
export function createDisposableQueueAlertMonitor(policy:QueueAlertPolicy){
 let active=new Set<string>(),previousState:'current'|'stale_or_future'|undefined;
 return (raw:unknown,nowMs:number)=>{
  const evaluated=evaluateQueueAlerts(raw,policy,nowMs);
  const stateChanged=previousState!==evaluated.sampleState;
  previousState=evaluated.sampleState;
  if(evaluated.sampleState!=='current')return {sampleState:evaluated.sampleState,stateChanged,raised:[],cleared:[]};
  const next=new Set(evaluated.alerts.map(x=>x.family+':'+x.code));
  const raised=[...next].filter(key=>!active.has(key)),cleared=[...active].filter(key=>!next.has(key));
  active=next;
  return {sampleState:evaluated.sampleState,stateChanged,raised,cleared};
 };
}
