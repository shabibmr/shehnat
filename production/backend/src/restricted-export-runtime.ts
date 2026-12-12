import type {Pool} from 'pg';
import {processTreasuryExports} from './treasury-export-processor.js';
/** Runtime entry for a separately provisioned restricted identity, never a migration owner. */
export async function assertExportRuntime(pool:Pick<Pool,'query'>){
 const {rows}=await pool.query<{safe:boolean}>(`WITH reachable AS (SELECT oid,rolsuper,rolcreatedb,rolcreaterole,rolreplication,rolbypassrls FROM pg_roles WHERE pg_has_role(session_user,oid,'MEMBER') OR pg_has_role(current_user,oid,'MEMBER'))
 SELECT current_user=session_user AND pg_has_role(current_user,'shehnat_report_processor','USAGE')
 AND has_function_privilege(current_user,'public.process_next_treasury_export()','EXECUTE')
 AND NOT EXISTS(SELECT 1 FROM reachable r WHERE r.rolsuper OR r.rolcreatedb OR r.rolcreaterole OR r.rolreplication OR r.rolbypassrls OR has_schema_privilege(r.oid,'public','CREATE'))
 AND NOT EXISTS(SELECT 1 FROM reachable r JOIN pg_database d ON d.datdba=r.oid WHERE d.datname=current_database())
 AND NOT EXISTS(SELECT 1 FROM reachable r JOIN pg_namespace n ON n.nspowner=r.oid WHERE n.nspname='public')
 AND NOT EXISTS(SELECT 1 FROM reachable r CROSS JOIN pg_class c WHERE c.relnamespace='public'::regnamespace AND c.relkind IN ('r','p','v','m','f','S') AND (c.relowner=r.oid OR CASE WHEN c.relkind='S' THEN has_sequence_privilege(r.oid,c.oid,'USAGE,SELECT,UPDATE') ELSE has_table_privilege(r.oid,c.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE') OR has_any_column_privilege(r.oid,c.oid,'SELECT,INSERT,UPDATE') END))
 AND NOT EXISTS(SELECT 1 FROM reachable r CROSS JOIN pg_proc p WHERE p.pronamespace='public'::regnamespace AND (p.proowner=r.oid OR (p.prosecdef AND p.oid<>'public.process_next_treasury_export()'::regprocedure AND has_function_privilege(r.oid,p.oid,'EXECUTE')))) AS safe`);
 if(rows.length!==1||rows[0].safe!==true)throw Error('unsafe export processor identity');
}
export async function runRestrictedExportBatch(pool:Pick<Pool,'connect'>,signal:AbortSignal,maxJobs=10){
 if(signal.aborted)return {processed:[],idle:false,budgetReached:false,aborted:true};
 if(!Number.isInteger(maxJobs)||maxJobs<1||maxJobs>20)throw Error('invalid export job budget');
 // A pool query can select another connection after the privilege check. Hold one
 // client for the complete batch so the checked session is the claiming session.
 const client=await pool.connect();let discard=false;
 try{
  if(signal.aborted)return {processed:[],idle:false,budgetReached:false,aborted:true};
  await assertExportRuntime(client);
  return await processTreasuryExports(client,signal,maxJobs);
 }catch(error){discard=true;throw error}finally{client.release(discard)}
}
