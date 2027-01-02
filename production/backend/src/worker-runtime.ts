import type {Pool} from 'pg';
export async function assertWorkerRuntime(pool:Pick<Pool,'query'>){
 const {rows}=await pool.query(`WITH reachable AS (SELECT oid,rolsuper,rolcreatedb,rolcreaterole,rolreplication,rolbypassrls FROM pg_roles WHERE pg_has_role(session_user,oid,'MEMBER') OR pg_has_role(current_user,oid,'MEMBER'))
 SELECT current_user=session_user direct,pg_has_role(current_user,'shehnat_outbox_worker','USAGE') worker,
 NOT EXISTS(SELECT 1 FROM reachable WHERE rolsuper OR rolcreatedb OR rolcreaterole OR rolreplication OR rolbypassrls) safe_roles,
 NOT EXISTS(SELECT 1 FROM reachable r JOIN pg_database d ON d.datdba=r.oid WHERE d.datname=current_database()) not_database_owner,
 NOT EXISTS(SELECT 1 FROM reachable r JOIN pg_namespace n ON n.nspowner=r.oid WHERE n.nspname='public') AND NOT EXISTS(SELECT 1 FROM reachable r JOIN pg_proc p ON p.proowner=r.oid WHERE p.pronamespace='public'::regnamespace) AND NOT EXISTS(SELECT 1 FROM reachable r CROSS JOIN pg_proc p WHERE p.pronamespace='public'::regnamespace AND p.prosecdef AND has_function_privilege(r.oid,p.oid,'EXECUTE') AND p.oid NOT IN ('public.outbox_claim_registration(integer)'::regprocedure,'public.outbox_confirm_registration_notification(uuid,uuid)'::regprocedure,'public.deliver_registration_in_app(integer)'::regprocedure,'public.outbox_finish(uuid,uuid,boolean,text)'::regprocedure,'public.outbox_claim_local_dispatch(integer)'::regprocedure,'public.outbox_dispatch_local(uuid,uuid)'::regprocedure,'public.outbox_claim_financial_notice(integer)'::regprocedure,'public.outbox_dispatch_financial_notice(uuid,uuid)'::regprocedure,'public.outbox_claim_domain_notice(integer)'::regprocedure,'public.outbox_dispatch_domain_notice(uuid,uuid)'::regprocedure,'public.outbox_queue_health()'::regprocedure,'public.kyc_send_renewal_reminders()'::regprocedure)) AND NOT EXISTS(SELECT 1 FROM reachable r WHERE has_schema_privilege(r.oid,'public','CREATE') OR has_function_privilege(r.oid,'public.ledger_post(text,text,jsonb,text,text,uuid,uuid)','EXECUTE') OR has_function_privilege(r.oid,'public.fund_listing(uuid,uuid,text,bigint,text)','EXECUTE')) no_privileged_commands,
 NOT EXISTS(SELECT 1 FROM reachable r CROSS JOIN pg_class t WHERE t.relnamespace='public'::regnamespace AND t.relkind IN ('r','p','v','m','f','S') AND (t.relowner=r.oid OR CASE WHEN t.relkind='S' THEN has_sequence_privilege(r.oid,t.oid,'USAGE,SELECT,UPDATE') ELSE has_table_privilege(r.oid,t.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE') OR has_any_column_privilege(r.oid,t.oid,'SELECT,INSERT,UPDATE') END)) no_raw_access,
 has_function_privilege(current_user,'public.outbox_claim_registration(integer)','EXECUTE') AND has_function_privilege(current_user,'public.outbox_confirm_registration_notification(uuid,uuid)','EXECUTE') AND has_function_privilege(current_user,'public.deliver_registration_in_app(integer)','EXECUTE') AND has_function_privilege(current_user,'public.outbox_finish(uuid,uuid,boolean,text)','EXECUTE') commands`);
 const checks=rows[0];
 if(rows.length!==1||!checks||Object.keys(checks).length!==7||!['direct','worker','safe_roles','not_database_owner','no_privileged_commands','no_raw_access','commands'].every(key=>Object.hasOwn(checks,key)&&checks[key]===true))throw Error('unsafe worker identity');
}
export async function deliverRegistrationInApp(pool:Pick<Pool,'query'>,limit=20){
 if(!Number.isInteger(limit)||limit<1||limit>50)throw Error('invalid limit');
 const {rows}=await pool.query<{count:number}>('SELECT public.deliver_registration_in_app($1) count',[limit]);
 const count=rows[0]?.count;
 if(rows.length!==1||typeof count!=='number'||!Number.isInteger(count)||count<0||count>limit)throw Error('invalid delivery count');
 return count;
}
