import type {Pool} from 'pg';
export type OutboxEvent={id:string;event_type:string;aggregate_type:string;aggregate_id:string;dedupe_key:string;payload:unknown;attempt_count:number;lease_token:string};
export type OutboxHandler=(event:Readonly<OutboxEvent>,signal:AbortSignal)=>Promise<void>;
/** One batch, with bounded leases. Handlers MUST deduplicate durable effects using dedupe_key. */
export async function processOutboxBatch(pool:Pick<Pool,'query'>,handlers:ReadonlyMap<string,OutboxHandler>,signal:AbortSignal){
 let published=0,failed=0,lost=0;
 // Claim one at a time so a queued event cannot expire before its handler starts.
 for(let i=0;i<20&&!signal.aborted;i++){
  const {rows}=await pool.query<OutboxEvent>('SELECT * FROM public.outbox_claim($1,$2)',[1,60]);
  if(rows.length>1)throw Error('invalid outbox claim count');
  const event=rows[0];if(!event)break;
  // An incomplete claim cannot safely identify either the durable effect or its lease.
  if(![event.id,event.event_type,event.aggregate_type,event.aggregate_id,event.dedupe_key,event.lease_token].every(v=>typeof v==='string'&&v.length>0)||!Number.isInteger(event.attempt_count)||event.attempt_count<1||event.attempt_count>8)throw Error('invalid outbox claim identity');
  const handler=handlers.get(event.event_type);
  let error:string|null=signal.aborted?'timeout':handler?null:'unsupported_event';
  if(handler&&!signal.aborted){
   const deadline=AbortSignal.timeout(40000);
   const combined=AbortSignal.any([signal,deadline]);
   try{await handler(Object.freeze({...event}),combined);if(combined.aborted)error='timeout'}catch{error=combined.aborted?'timeout':'handler_failed'}
  }
  const finish=await pool.query<{ok:boolean}>('SELECT public.outbox_finish($1,$2,$3,$4) ok',[event.id,event.lease_token,error===null,error]);
  // Malformed completion is ambiguous, not proof of lease loss. Stop claiming
  // until the caller has recovered the session; never speculate a second finish.
  if(finish.rows.length!==1||typeof finish.rows[0]?.ok!=='boolean')throw Error('invalid outbox finish outcome');
  if(!finish.rows[0].ok)lost++;else if(error===null)published++;else failed++;
 }
 return {published,failed,lost};
}
