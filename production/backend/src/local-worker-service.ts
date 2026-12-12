import {readOutboxQueueHealth,type QueueHealth} from './outbox-queue-health.js';
import {dispatchDomainNotice} from './domain-notice-worker.js';
import {dispatchFinancialNotice} from './financial-notice-worker.js';
import {setTimeout as sleep} from 'node:timers/promises';
import type {Pool} from 'pg';
import {assertWorkerRuntime,deliverRegistrationInApp} from './worker-runtime.js';
import {reconcileRegistrationEvent} from './outbox-loop.js';
type WorkStatus='idle'|'published'|'failed'|'lease_lost';
export async function dispatchLocalEvent(pool:Pick<Pool,'query'>):Promise<WorkStatus>{
 const {rows:[event]}=await pool.query<{id:string;lease_token:string}>('SELECT * FROM public.outbox_claim_local_dispatch($1)',[60]);
 if(!event)return 'idle';
 const result=await pool.query<{ok:boolean}>('SELECT public.outbox_dispatch_local($1,$2) ok',[event.id,event.lease_token]);
 if(result.rows[0]?.ok===true)return 'published';
 const failed=await pool.query<{ok:boolean}>('SELECT public.outbox_finish($1,$2,false,$3) ok',[event.id,event.lease_token,'handler_failed']);
 return failed.rows[0]?.ok===true?'failed':'lease_lost';
}
/** Explicit service entry function; caller provisions an isolated restricted pool. No automatic launch. */
export async function runLocalWorker(pool:Pick<Pool,'connect'>,signal:AbortSignal,report:(status:string)=>void,observeQueue?:(sample:QueueHealth)=>void,maxFailedCycles?:number){
 if(maxFailedCycles!==undefined&&(!Number.isInteger(maxFailedCycles)||maxFailedCycles<1||maxFailedCycles>100))throw Error('invalid worker supervision budget');
 let nextQueueSample=0,failedCycles=0;
 while(!signal.aborted){
  let delay=0,discard=false,failed=false;
  const client=await pool.connect();
  try{
   if(signal.aborted)break;
   await assertWorkerRuntime(client);
 const {rows:[checks]}=await client.query(`SELECT has_function_privilege(current_user,'public.outbox_claim_local_dispatch(integer)','EXECUTE') AND has_function_privilege(current_user,'public.outbox_dispatch_local(uuid,uuid)','EXECUTE') AND has_function_privilege(current_user,'public.outbox_claim_financial_notice(integer)','EXECUTE') AND has_function_privilege(current_user,'public.outbox_dispatch_financial_notice(uuid,uuid)','EXECUTE') AND has_function_privilege(current_user,'public.outbox_claim_domain_notice(integer)','EXECUTE') AND has_function_privilege(current_user,'public.outbox_dispatch_domain_notice(uuid,uuid)','EXECUTE') AND NOT has_function_privilege(current_user,'public.outbox_claim(integer,integer)','EXECUTE') AND (NOT $1::boolean OR has_function_privilege(current_user,'public.outbox_queue_health()','EXECUTE')) AS safe`,[Boolean(observeQueue)]);
 if(checks?.safe!==true)throw Error('unsafe local dispatch grants');

   if(signal.aborted)break;
   let stage='registration';
   try{
    if(observeQueue&&performance.now()>=nextQueueSample){
     nextQueueSample=performance.now()+30000;stage='queue';observeQueue(await readOutboxQueueHealth(client));report('queue_sampled');stage='registration';
    }
    if(signal.aborted)break;
    const delivered=await deliverRegistrationInApp(client);report(delivered?'registration_delivered':'registration_idle');
    if(signal.aborted)break;
    const registration=await reconcileRegistrationEvent(client);report('registration_'+registration);
    if(signal.aborted)break;
    stage='local';const local=await dispatchLocalEvent(client);report('local_'+local);
    if(signal.aborted)break;
    stage='financial';const financial=await dispatchFinancialNotice(client);report('financial_'+financial);
    if(signal.aborted)break;
    stage='domain';const domain=await dispatchDomainNotice(client);report('domain_'+domain);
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
