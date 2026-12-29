import {setTimeout as sleep} from 'node:timers/promises';
import type {Pool} from 'pg';
import {renderInAppNotificationTemplate} from './notification-templates.js';
import type {PushMessage,PushOutcome} from './fcm.js';

// Manual bank notices are shown in the inbox but are not in the template lists.
const bankCopy:Record<string,string>={
 'withdrawal.paid':'Withdrawal recorded as paid','withdrawal.failed':'Withdrawal failed',
 'wallet.topup_credited':'Wallet top-up recorded','wallet.topup_reversed':'Wallet top-up reversal recorded'
};

/** Fixed wording only. An unknown code is sent as a plain account notice. */
export function pushCopy(code:string){
 const suffix='. Open the app for current details.';
 if(Object.hasOwn(bankCopy,code))return {notice:code,title:'SHEHNAT',body:bankCopy[code]+suffix};
 try{return {notice:code,...renderInAppNotificationTemplate(code)}}
 catch{return {notice:'account_notice',title:'SHEHNAT',body:'Account notice'+suffix}}
}

const groupOf=(code:string)=>{
 const family=code.split('.')[0];
 if(['withdrawal','wallet','contribution'].includes(family))return 'money';
 if(family==='shipment')return 'shipments';
 if(['listing','expense','overrun','proceeds'].includes(family))return 'investments';
 return 'identity';
};

type Claim={id:string;lease_token:string;token:string;template_code:string;notification_id:string;record_id:string|null};

/** Sends one leased batch. Delivery is at least once; the message tag hides repeats. */
export async function deliverPushBatch(pool:Pick<Pool,'query'>,send:(message:PushMessage,signal?:AbortSignal)=>Promise<PushOutcome>,signal?:AbortSignal){
 const {rows}=await pool.query<Claim>('SELECT * FROM public.push_claim($1,$2)',[20,120]);
 for(const row of rows){
  if(signal?.aborted)break;
  const limit=AbortSignal.timeout(5000);
  let outcome:PushOutcome;
  try{outcome=await send({token:row.token,...pushCopy(row.template_code),notificationId:row.notification_id,recordId:row.record_id,group:groupOf(row.template_code)},signal?AbortSignal.any([signal,limit]):limit)}
  catch{outcome='retry'}
  await pool.query('SELECT public.push_finish($1,$2,$3)',[row.id,row.lease_token,outcome]);
 }
 return rows.length;
}

export async function runPushWorker(pool:Pick<Pool,'query'>,send:Parameters<typeof deliverPushBatch>[1],signal:AbortSignal,report:(status:string)=>void){
 while(!signal.aborted){
  let delay=5000;
  try{const count=await deliverPushBatch(pool,send,signal);if(count){report(`push_batch_${count}`);delay=0}}
  catch{report('push_failed')}
  if(delay&&!signal.aborted){try{await sleep(delay,undefined,{signal})}catch(error){if(!signal.aborted)throw error}}
 }
}
