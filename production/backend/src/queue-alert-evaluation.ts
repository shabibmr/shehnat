import {validateQueueHealth} from './outbox-queue-health.js';
type Policy={maxBacklog:string;maxAgeMs:string;maxDead:string;maxSampleAgeMs:number};
const decimal=(s:unknown):s is string=>typeof s==='string'&&/^(0|[1-9][0-9]{0,18})$/.test(s);
/** Pure evaluation; no default business thresholds, transport or deployment. */
export function evaluateQueueAlerts(raw:unknown,policy:Policy,nowMs:number){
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
