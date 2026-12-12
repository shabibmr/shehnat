import type {Pool} from 'pg';
import {setTimeout as sleep} from 'node:timers/promises';
import {runRestrictedExportBatch} from './restricted-export-runtime.js';
type Options={intervalMs:number;maxJobs:number;maxBatches:number};
type Sample={state:'processed'|'idle';ready:number;failed:number};
/** Bounded, single-flight disposable scheduling; no recurring business report or retention policy. */
export async function runDisposableExportSchedule(pool:Pick<Pool,'connect'>,signal:AbortSignal,options:Options,report:(sample:Sample)=>void){
 const {intervalMs,maxJobs,maxBatches}=options;
 if(!Number.isInteger(intervalMs)||intervalMs<1000||intervalMs>60000||!Number.isInteger(maxJobs)||maxJobs<1||maxJobs>20||!Number.isInteger(maxBatches)||maxBatches<1||maxBatches>120)throw Error('invalid disposable export schedule');
 let completed=0;
 for(;completed<maxBatches&&!signal.aborted;){
  const result=await runRestrictedExportBatch(pool,signal,maxJobs);
  if(result.aborted&&result.processed.length===0)break;
  completed++;
  report({state:result.processed.length?'processed':'idle',ready:result.processed.filter(x=>x.state==='ready').length,failed:result.processed.filter(x=>x.state==='failed').length});
  if(signal.aborted||completed===maxBatches)break;
  try{await sleep(intervalMs,undefined,{signal})}catch(e){if(!signal.aborted)throw e}
 }
 return {completed,aborted:signal.aborted};
}
