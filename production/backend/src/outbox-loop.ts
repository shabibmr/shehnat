import {setTimeout as sleep} from 'node:timers/promises';
import type {Pool} from 'pg';
const events=new Set(['kyc.approved','kyc.rejected','kyc.returned','manager.approved','manager.rejected','manager.returned','registration.reopened']);
type Claim={id:string;event_type:string;lease_token:string};
/** Registration notifications already materialized by the originating transaction.
 * Only confirm exact existing delivered notification, atomically with lease completion.
 * Other event families remain unclaimed; this loop is not deployed.
 */
export async function reconcileRegistrationEvent(pool:Pick<Pool,'query'>,signal?:AbortSignal){
 if(signal?.aborted)return 'idle' as const;
 const r=await pool.query<Claim>('SELECT id,event_type,lease_token FROM public.outbox_claim_registration($1)',[60]);
 if(r.rows.length>1)throw Error('invalid registration claim count');
 const e=r.rows[0];if(!e)return 'idle' as const;
 if(typeof e.id!=='string'||!e.id||typeof e.lease_token!=='string'||!e.lease_token)throw Error('invalid registration claim identity');
 if(!signal?.aborted&&events.has(e.event_type)){
  const checked=await pool.query<{ok:boolean}>('SELECT public.outbox_confirm_registration_notification($1,$2) ok',[e.id,e.lease_token]);
  if(checked.rows.length!==1||typeof checked.rows[0]?.ok!=='boolean')throw Error('invalid registration dispatch outcome');
  if(checked.rows[0].ok)return 'published' as const;
 }
 const failed=await pool.query<{ok:boolean}>('SELECT public.outbox_finish($1,$2,false,$3) ok',[e.id,e.lease_token,signal?.aborted?'timeout':events.has(e.event_type)?'handler_failed':'unsupported_event']);
 if(failed.rows.length!==1||typeof failed.rows[0]?.ok!=='boolean')throw Error('invalid registration finish outcome');
 return failed.rows[0].ok?'failed' as const:'lease_lost' as const;
}
/** Caller owns pool and startup permission checks. Cooperative shutdown between claims. */
export async function runRegistrationOutboxLoop(pool:Pick<Pool,'query'>,signal:AbortSignal,report:(status:string)=>void){
 while(!signal.aborted){
  let delay=0;
  try{const status=await reconcileRegistrationEvent(pool,signal);report(status);if(status==='idle')delay=1000;else if(status==='failed'||status==='lease_lost')delay=2000}
  catch{report('worker_error');delay=2000}
  if(delay&&!signal.aborted){try{await sleep(delay,undefined,{signal})}catch(e){if(!signal.aborted)throw e}}
 }
}
