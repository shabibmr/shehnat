import {Pool,type PoolClient} from 'pg';
export const makePool=(connectionString:string)=>new Pool({connectionString,max:10,connectionTimeoutMillis:5000,statement_timeout:15000});
export async function tx<T>(pool:Pool,work:(c:PoolClient)=>Promise<T>):Promise<T>{
 const c=await pool.connect();try{await c.query('BEGIN ISOLATION LEVEL READ COMMITTED');const result=await work(c);await c.query('COMMIT');return result}catch(e){try{await c.query('ROLLBACK')}catch{}throw e}finally{c.release()}
}

/** Fail closed before serving requests with an overprivileged database identity. */
export async function assertRestrictedRuntime(pool:Pool){
 const r=await pool.query(`WITH reachable AS (
 SELECT oid,rolsuper,rolcreaterole,rolcreatedb,rolreplication,rolbypassrls FROM pg_roles
 WHERE pg_has_role(session_user,oid,'MEMBER') OR pg_has_role(current_user,oid,'MEMBER')
 ), protected AS (
 SELECT oid FROM pg_class WHERE relnamespace='public'::regnamespace AND relname IN ('ledger_accounts','ledger_transactions','ledger_entries','contributions','contribution_refunds','fund_holds','payment_requests','payment_transactions','payment_webhook_events','withdrawals','system_settings')
 )
 SELECT current_user=session_user AS direct_identity,
 NOT EXISTS(SELECT 1 FROM reachable WHERE rolsuper OR rolcreaterole OR rolcreatedb OR rolreplication OR rolbypassrls) AS safe_attributes,
 NOT EXISTS(SELECT 1 FROM reachable r JOIN pg_database d ON d.datdba=r.oid WHERE d.datname=current_database()) AS not_database_owner,
 NOT EXISTS(SELECT 1 FROM reachable r JOIN pg_namespace n ON n.nspowner=r.oid WHERE n.nspname='public') AS not_schema_owner,
 NOT EXISTS(SELECT 1 FROM reachable r JOIN pg_class c ON c.relowner=r.oid WHERE c.relnamespace='public'::regnamespace AND c.relkind IN ('r','p','v','m','S','f')) AS not_object_owner,
 NOT EXISTS(SELECT 1 FROM reachable r WHERE has_schema_privilege(r.oid,'public','CREATE') OR has_function_privilege(r.oid,'public.ledger_post(text,text,jsonb,text,text,uuid,uuid)','EXECUTE')) AS no_raw_posting,
 NOT EXISTS(SELECT 1 FROM reachable r CROSS JOIN protected p WHERE has_table_privilege(r.oid,p.oid,'INSERT,UPDATE,DELETE,TRUNCATE') OR has_any_column_privilege(r.oid,p.oid,'INSERT,UPDATE')) AS no_direct_financial_writes`);
 const checks=r.rows[0];
 if(!checks||Object.values(checks).some(v=>v!==true))throw new Error('Unsafe database runtime identity: '+Object.entries(checks??{}).filter(([,v])=>v!==true).map(([k])=>k).join(', '));
}
