import type {Pool} from 'pg';
export async function dispatchFinancialNotice(pool:Pick<Pool,'query'>){
 const {rows:[event]}=await pool.query<{id:string;lease_token:string}>('SELECT * FROM public.outbox_claim_financial_notice($1)',[60]);
 if(!event)return 'idle' as const;
 const r=await pool.query<{ok:boolean}>('SELECT public.outbox_dispatch_financial_notice($1,$2) ok',[event.id,event.lease_token]);
 if(r.rows[0]?.ok===true)return 'published' as const;
 const f=await pool.query<{ok:boolean}>('SELECT public.outbox_finish($1,$2,false,$3) ok',[event.id,event.lease_token,'handler_failed']);
 return f.rows[0]?.ok===true?'failed' as const:'lease_lost' as const;
}
