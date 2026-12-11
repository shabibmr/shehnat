import {setTimeout as sleep} from 'node:timers/promises';
import type {Pool} from 'pg';
const events=new Set(['kyc.approved','kyc.rejected','kyc.returned','manager.approved','manager.rejected','manager.returned','registration.reopened']);
type Claim={id:string;event_type:string;lease_token:string};
/** Registration notifications already materialized by the originating transaction.
 * Only confirm exact existing delivered notification, atomically with lease completion.
 * Other event families deliberately remain unsupported; this loop is not deployed.
 */
export async function reconcileRegistrationEvent(pool:Pick<Pool,'query'>){
 const r=await pool.query<Claim>('SELECT id,event_type,lease_token FROM public.outbox_claim($1,$2)',[1,60]);
 const e=r.rows[0];if(!e)return 'idle' as const;
 if(events.has(e.event_type)){
  const checked=await pool.query<{ok:boolean}>('SELECT public.outbox_confirm_registration_notification($1,$2) ok',[e.id,e.lease_token]);
  if(checked.rows[0]?.ok===true)return 'published' as const;
 }
 const failed=await pool.query<{ok:boolean}>('SELECT public.outbox_finish($1,$2,false,$3) ok',[e.id,e.lease_token,events.has(e.event_type)?'handler_failed':'unsupported_event']);
 return failed.rows[0]?.ok===true?'failed' as const:'lease_lost' as const;
}
/** Caller owns pool and startup permission checks. Cooperative shutdown between claims. */
export async function runRegistrationOutboxLoop(pool:Pick<Pool,'query'>,signal:AbortSignal,report:(status:string)=>void){
 while(!signal.aborted){
  let delay=0;
  try{const status=await reconcileRegistrationEvent(pool);report(status);if(status==='idle')delay=1000}
  catch{report('worker_error');delay=2000}
  if(delay&&!signal.aborted){try{await sleep(delay,undefined,{signal})}catch(e){if(!signal.aborted)throw e}}
 }
}
