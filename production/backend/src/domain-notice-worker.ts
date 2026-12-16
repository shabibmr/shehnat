import type {Pool} from 'pg';
type Claim={id:string;lease_token:string};
export type NoticeStatus='idle'|'published'|'failed'|'lease_lost';
/** Fixed SQL commands only; database dispatch owns atomic notice creation and completion.
 * A thrown query may have an uncertain committed outcome: propagate, discard the session
 * and let the durable lease recover rather than issuing a speculative second command. */
export async function dispatchClaimedNotice(pool:Pick<Pool,'query'>,family:'domain'|'financial'|'local',signal?:AbortSignal):Promise<NoticeStatus>{
 if(signal?.aborted)return 'idle';
 const commands={
  domain:['SELECT * FROM public.outbox_claim_domain_notice($1)','SELECT public.outbox_dispatch_domain_notice($1,$2) ok'],
  financial:['SELECT * FROM public.outbox_claim_financial_notice($1)','SELECT public.outbox_dispatch_financial_notice($1,$2) ok'],
  local:['SELECT * FROM public.outbox_claim_local_dispatch($1)','SELECT public.outbox_dispatch_local($1,$2) ok']
 } as const;
 const [claim,dispatch]=commands[family];
 const {rows}=await pool.query<Claim>(claim,[60]);
 if(rows.length>1)throw Error('invalid notice claim count');
 const event=rows[0];if(!event)return 'idle';
 if(typeof event.id!=='string'||!event.id||typeof event.lease_token!=='string'||!event.lease_token)throw Error('invalid notice claim identity');
 if(!signal?.aborted){
  const result=await pool.query<{ok:boolean}>(dispatch,[event.id,event.lease_token]);
  if(result.rows.length!==1||typeof result.rows[0]?.ok!=='boolean')throw Error('invalid notice dispatch outcome');
  if(result.rows[0].ok)return 'published';
 }
 const failed=await pool.query<{ok:boolean}>('SELECT public.outbox_finish($1,$2,false,$3) ok',[event.id,event.lease_token,signal?.aborted?'timeout':'handler_failed']);
 if(failed.rows.length!==1||typeof failed.rows[0]?.ok!=='boolean')throw Error('invalid notice finish outcome');
 return failed.rows[0].ok?'failed':'lease_lost';
}
export function dispatchDomainNotice(pool:Pick<Pool,'query'>,signal?:AbortSignal){return dispatchClaimedNotice(pool,'domain',signal)}
