import type {Pool} from 'pg';
export async function dispatchDomainNotice(pool:Pick<Pool,'query'>){
 const {rows:[e]}=await pool.query<{id:string;lease_token:string}>('SELECT * FROM public.outbox_claim_domain_notice($1)',[60]);
 if(!e)return 'idle' as const;
 const r=await pool.query<{ok:boolean}>('SELECT public.outbox_dispatch_domain_notice($1,$2) ok',[e.id,e.lease_token]);
 if(r.rows[0]?.ok===true)return 'published' as const;
 const f=await pool.query<{ok:boolean}>('SELECT public.outbox_finish($1,$2,false,$3) ok',[e.id,e.lease_token,'handler_failed']);
 return f.rows[0]?.ok===true?'failed' as const:'lease_lost' as const;
}
