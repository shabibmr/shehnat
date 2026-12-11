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
export async function runLocalWorker(pool:Pick<Pool,'query'>,signal:AbortSignal,report:(status:string)=>void){
 if(signal.aborted)return;
 await assertWorkerRuntime(pool);
 const {rows:[checks]}=await pool.query(`SELECT has_function_privilege(current_user,'public.outbox_claim_local_dispatch(integer)','EXECUTE') AND has_function_privilege(current_user,'public.outbox_dispatch_local(uuid,uuid)','EXECUTE') AND has_function_privilege(current_user,'public.outbox_claim_financial_notice(integer)','EXECUTE') AND has_function_privilege(current_user,'public.outbox_dispatch_financial_notice(uuid,uuid)','EXECUTE') AND has_function_privilege(current_user,'public.outbox_claim_domain_notice(integer)','EXECUTE') AND has_function_privilege(current_user,'public.outbox_dispatch_domain_notice(uuid,uuid)','EXECUTE') AND NOT has_function_privilege(current_user,'public.outbox_claim(integer,integer)','EXECUTE') AS safe`);
 if(checks?.safe!==true)throw Error('unsafe local dispatch grants');
 while(!signal.aborted){
  let delay=0;
  try{
   const delivered=await deliverRegistrationInApp(pool);report(delivered?'registration_delivered':'registration_idle');
   if(signal.aborted)break;
   const registration=await reconcileRegistrationEvent(pool);report('registration_'+registration);
   if(signal.aborted)break;
   const local=await dispatchLocalEvent(pool);report('local_'+local);
   if(signal.aborted)break;
   const financial=await dispatchFinancialNotice(pool);report('financial_'+financial);
   if(signal.aborted)break;
   const domain=await dispatchDomainNotice(pool);report('domain_'+domain);
   if(!delivered&&registration==='idle'&&local==='idle'&&financial==='idle'&&domain==='idle')delay=1000;
  }catch{report('worker_error');delay=2000}
  if(delay&&!signal.aborted){try{await sleep(delay,undefined,{signal})}catch(e){if(!signal.aborted)throw e}}
 }
}
