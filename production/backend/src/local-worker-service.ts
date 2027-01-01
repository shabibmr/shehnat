import {readOutboxQueueHealth,type QueueHealth} from './outbox-queue-health.js';
import {dispatchDomainNotice,dispatchClaimedNotice} from './domain-notice-worker.js';
import {dispatchFinancialNotice} from './financial-notice-worker.js';
import {setTimeout as sleep} from 'node:timers/promises';
import type {Pool,PoolClient} from 'pg';
import {assertWorkerRuntime,deliverRegistrationInApp} from './worker-runtime.js';
import {reconcileRegistrationEvent} from './outbox-loop.js';
import {createWorkerTelemetry} from './worker-telemetry.js';
type WorkStatus='idle'|'published'|'failed'|'lease_lost';
export function dispatchLocalEvent(pool:Pick<Pool,'query'>,signal?:AbortSignal):Promise<WorkStatus>{return dispatchClaimedNotice(pool,'local',signal)}
/** Explicit service entry function; caller provisions an isolated restricted pool. No automatic launch. */
export async function runLocalWorker(pool:Pick<Pool,'connect'>,signal:AbortSignal,report:(status:string)=>void,observeQueue?:(sample:QueueHealth)=>void,maxFailedCycles?:number){
 if(maxFailedCycles!==undefined&&(!Number.isInteger(maxFailedCycles)||maxFailedCycles<1||maxFailedCycles>100))throw Error('invalid worker supervision budget');
 let nextQueueSample=0,nextReminders=0,failedCycles=0;
 while(!signal.aborted){
  let delay=0,discard=false,failed=false;
  let client:PoolClient;
  try{client=await pool.connect()}catch{
   if(signal.aborted)break;
   failedCycles++;
   report('worker_error');
   if(signal.aborted)break;
   if(maxFailedCycles===undefined||failedCycles>=maxFailedCycles)throw Error('worker supervision budget exhausted');
   try{await sleep(2000,undefined,{signal})}catch(e){if(!signal.aborted)throw e}
   continue;
  }
  try{
   if(signal.aborted)break;
   await assertWorkerRuntime(client);
 const {rows:grantRows}=await client.query(`SELECT has_function_privilege(current_user,'public.outbox_claim_local_dispatch(integer)','EXECUTE') AND has_function_privilege(current_user,'public.outbox_dispatch_local(uuid,uuid)','EXECUTE') AND has_function_privilege(current_user,'public.outbox_claim_financial_notice(integer)','EXECUTE') AND has_function_privilege(current_user,'public.outbox_dispatch_financial_notice(uuid,uuid)','EXECUTE') AND has_function_privilege(current_user,'public.outbox_claim_domain_notice(integer)','EXECUTE') AND has_function_privilege(current_user,'public.outbox_dispatch_domain_notice(uuid,uuid)','EXECUTE') AND NOT has_function_privilege(current_user,'public.outbox_claim(integer,integer)','EXECUTE') AND (NOT $1::boolean OR has_function_privilege(current_user,'public.outbox_queue_health()','EXECUTE')) AS safe`,[Boolean(observeQueue)]);
 if(grantRows.length!==1||grantRows[0]?.safe!==true)throw Error('unsafe local dispatch grants');

   if(signal.aborted)break;
   let stage='registration';
   try{
    if(observeQueue&&performance.now()>=nextQueueSample){
     stage='queue';observeQueue(await readOutboxQueueHealth(client));report('queue_sampled');nextQueueSample=performance.now()+30000;stage='registration';
    }
    if(signal.aborted)break;
    const delivered=await deliverRegistrationInApp(client);report(delivered?'registration_delivered':'registration_idle');
    if(signal.aborted)break;
    const registration=await reconcileRegistrationEvent(client,signal);report('registration_'+registration);
    if(signal.aborted)break;
    stage='local';const local=await dispatchLocalEvent(client,signal);report('local_'+local);
    if(signal.aborted)break;
    stage='financial';const financial=await dispatchFinancialNotice(client,signal);report('financial_'+financial);
    if(signal.aborted)break;
    stage='domain';const domain=await dispatchDomainNotice(client,signal);report('domain_'+domain);
    if(signal.aborted)break;
    // Hourly is enough: each reminder is sent once per ID date.
    if(performance.now()>=nextReminders){await client.query('SELECT public.kyc_send_renewal_reminders()');nextReminders=performance.now()+3600000}
    failed=[registration,local,financial,domain].some(s=>s==='failed'||s==='lease_lost');
    if(failed)delay=2000;
    else if(!delivered&&registration==='idle'&&local==='idle'&&financial==='idle'&&domain==='idle')delay=1000;
   }catch{discard=true;failed=true;report(stage+'_failed');report('worker_error');delay=2000}
  }catch(error){discard=true;throw error}
  finally{client.release(discard)}
  failedCycles=failed?failedCycles+1:0;
  if(!signal.aborted&&maxFailedCycles!==undefined&&failedCycles>=maxFailedCycles)throw Error('worker supervision budget exhausted');
  if(delay&&!signal.aborted){try{await sleep(delay,undefined,{signal})}catch(e){if(!signal.aborted)throw e}}
 }
}

/** Bind the actual restricted worker loop to its process-local telemetry and an optional
 * A09 queue observer. No exporter, provider activation or production readiness claim.
 * Each instance is single-use: restarting requires a new worker instance and collector identity.
 */
export function createMonitoredLocalWorker(pool:Pick<Pool,'connect'>,options:{observeQueue?:(sample:QueueHealth)=>void;maxFailedCycles:number;now?:()=>number}){
 const telemetry=createWorkerTelemetry(options.now);
 const observeQueue=options.observeQueue;
 const maxFailedCycles=options.maxFailedCycles;
 if(!Number.isInteger(maxFailedCycles)||maxFailedCycles<1||maxFailedCycles>100)throw Error('invalid worker supervision budget');
 let started=false,stopped=false;
 return {
  telemetry:{...telemetry,localServiceHealth(staleAfterMs:number){
   const snapshot=telemetry.localServiceHealth(staleAfterMs);
   return stopped?{...snapshot,state:'degraded' as const}:snapshot;
  }},
  async run(signal:AbortSignal){
   if(started)throw Error('monitored worker already started');
   started=true;
   try{await runLocalWorker(pool,signal,telemetry.reportLocal,sample=>{observeQueue?.(sample)},maxFailedCycles)}
   finally{stopped=true}
  }
 };
}

/** The caller supplies A09 createA06TelemetryConsumer bound to its approved signing
 * configuration. A06 owns the worker lifecycle, not key storage or evidence transport. */
export function bindMonitoredLocalWorker<T>(pool:Pick<Pool,'connect'>,options:{
 maxFailedCycles:number;now?:()=>number;
 createConsumer:(telemetry:Pick<ReturnType<typeof createWorkerTelemetry>,'localServiceHealth'>)=>{
  observeQueue:(sample:QueueHealth)=>void;readObservation:(options?:{signal?:AbortSignal})=>T;close:()=>void
 }
}){
 let consumer:ReturnType<typeof options.createConsumer>;
 const worker=createMonitoredLocalWorker(pool,{maxFailedCycles:options.maxFailedCycles,now:options.now,observeQueue:sample=>consumer.observeQueue(sample)});
 consumer=options.createConsumer({localServiceHealth:worker.telemetry.localServiceHealth});
 let started=false,closed=false;
 return {
  readObservation(options?:{signal?:AbortSignal}){if(closed)throw Error('worker observation closed');return consumer.readObservation(options)},
  async run(signal:AbortSignal){
   if(started)throw Error('bound worker already started');
   started=true;
   try{await worker.run(signal)}
   finally{closed=true;consumer.close()}
  }
 };
}
