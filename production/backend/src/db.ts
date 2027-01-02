import {Pool,type PoolClient} from 'pg';
// Validate staging policy without logging the connection URI or credentials.
export function assertVerifiedDatabaseUrl(connectionString:string,env=process.env){
 let url:URL;
 try{url=new URL(connectionString)}catch{throw Error('Invalid database URL')}
 const modes=url.searchParams.getAll('sslmode');
 if(!['postgres:','postgresql:'].includes(url.protocol)||modes.length!==1||modes[0]!=='verify-full')throw Error('Database TLS requires sslmode=verify-full');
 // Reject URL options that can override certificate policy or connection identity.
 const allowed=new Set(['sslmode']);
 for(const key of url.searchParams.keys())if(!allowed.has(key))throw Error('Unsupported staging database URL option');
 if(env.NODE_TLS_REJECT_UNAUTHORIZED==='0')throw Error('Database TLS certificate validation cannot be disabled');
}
export const makePool=(connectionString:string,requireTls=false)=> {
 if(requireTls)assertVerifiedDatabaseUrl(connectionString);
 // Explicit TLS configuration avoids pg connection-string sslmode interpretation
 // differences; remove the validated sslmode before pg parses the URL.
 let uri=connectionString;
 if(requireTls){const url=new URL(uri);url.searchParams.delete('sslmode');uri=url.toString()}
 const pool=new Pool({connectionString:uri,max:10,connectionTimeoutMillis:5000,statement_timeout:15000,...(requireTls?{ssl:{rejectUnauthorized:true}}:{})});
 // A restart or dropped pooler connection emits 'error'; unhandled, it ends the
 // process. pg discards the broken client itself, so only report it.
 const lost=(e:Error)=>console.error(JSON.stringify({code:'database_connection_lost',sqlState:(e as {code?:string}).code}));
 pool.on('error',lost);
 pool.on('connect',client=>{client.on('error',lost)});
 return pool;
};
export async function assertVerifiedRuntimeConnection(pool:Pool){
 const client=await pool.connect();
 try{
  // The TLS stream measures the actual client-to-pooler connection, whereas
  // pg_stat_ssl would measure the pooler-to-database connection.
  const stream=(client as unknown as {connection?:{stream?:{encrypted?:boolean;authorized?:boolean;getProtocol?:()=>string|null}}}).connection?.stream;
  if(stream?.encrypted!==true||stream.authorized!==true||!['TLSv1.2','TLSv1.3'].includes(stream.getProtocol?.()??''))throw Error('Verified database TLS connection required');
  const r=await client.query('SELECT current_user AS role, current_user=session_user AS direct');
  const row=r.rows[0];
  if(!row||row.direct!==true||!['shehnat','shehnat_api'].includes(row.role))throw Error('Unexpected staging database runtime role');
  return {role:row.role as string,tls:stream.getProtocol!()};
 }finally{client.release()}
}
type TransactionCounters={attempts:number;acquisitionFailures:number;committed:number;failed:number;rollbackFailures:number;inFlight:number;totalDurationMs:number;maxDurationMs:number};
const transactionCounters=new WeakMap<Pool,TransactionCounters>();
function counters(pool:Pool){
 let value=transactionCounters.get(pool);
 if(!value){value={attempts:0,acquisitionFailures:0,committed:0,failed:0,rollbackFailures:0,inFlight:0,totalDurationMs:0,maxDurationMs:0};transactionCounters.set(pool,value)}
 return value;
}
/** Internal process-local metrics; never expose SQL, connection strings or identity. */
export function snapshotDatabaseTelemetry(pool:Pool){
 return {pool:{total:pool.totalCount,idle:pool.idleCount,waiting:pool.waitingCount},transactions:{...counters(pool)}};
}
export async function tx<T>(pool:Pool,work:(c:PoolClient)=>Promise<T>,options:{readOnlySnapshot?:true;snapshot?:true}={}):Promise<T>{
 const metrics=counters(pool),started=performance.now();
 metrics.attempts++;metrics.inFlight++;
 let c:PoolClient|undefined;
 let discard=false;
 try{
  try{c=await pool.connect()}catch(e){metrics.acquisitionFailures++;throw e}
  try{
   await c.query(options.readOnlySnapshot?'BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY':options.snapshot?'BEGIN ISOLATION LEVEL REPEATABLE READ':'BEGIN ISOLATION LEVEL READ COMMITTED');
   const result=await work(c);
   await c.query('COMMIT');
   metrics.committed++;
   return result;
  }catch(e){try{await c.query('ROLLBACK')}catch{metrics.rollbackFailures++;discard=true}throw e}
 }catch(e){metrics.failed++;throw e}
 finally{
  metrics.inFlight--;
  const elapsed=Math.max(0,Math.round(performance.now()-started));
  metrics.totalDurationMs+=elapsed;metrics.maxDurationMs=Math.max(metrics.maxDurationMs,elapsed);
  if(c){if(discard)c.release(true);else c.release()}
 }
}

/** Fail closed before serving requests with an overprivileged database identity. */
export async function assertRestrictedRuntime(pool:Pool){
 const r=await pool.query(`WITH reachable AS (
 SELECT oid,rolsuper,rolcreaterole,rolcreatedb,rolreplication,rolbypassrls FROM pg_roles
 WHERE pg_has_role(session_user,oid,'MEMBER') OR pg_has_role(current_user,oid,'MEMBER')
 ), protected AS (
 SELECT oid FROM pg_class WHERE relnamespace='public'::regnamespace AND relname IN ('ledger_accounts','ledger_transactions','ledger_entries','contributions','contribution_refunds','staff_investments','fund_holds','payment_requests','payment_transactions','payment_webhook_events','withdrawals','party_bank_accounts','manual_topups','manual_topup_reversals','withdrawal_payouts','system_settings','shipment_sales','shipment_sale_receipts','shipment_receipt_requests','shipment_sale_shortfalls','shipment_sale_evidence','sale_external_payment_registry','sale_receiving_accounts','external_incoming_payment_claims','external_incoming_payment_recredits','withdrawal_payout_history','withdrawal_command_fences','settlement_v11_execution_receipts','settlement_v11_reserve_transfer_requests','settlement_v11_reserve_transfer_executions','sale_payment_exceptions','sale_payment_exception_verifications','sale_proceeds_utilizations','expense_overrun_requests','overrun_command_journal','sales_command_journal','shipment_plan_changes','shipment_amendment_requests','shipment_incident_reports','shipment_change_events','shipment_resolutions','shipment_steps','shipment_step_requirements','shipment_execution_runs','shipment_execution_history','shipment_execution_evidence','shipment_step_evidence_uploads','shipment_expense_evidence_uploads','listing_shareholder_reviews','listing_shareholder_approvals','funding_requests','shipment_expenses','expense_payments','investment_review_receipts','configuration_rule_proposals','configuration_rule_reviews','configuration_template_draft_receipts','configuration_template_publications')
 )
 SELECT current_user=session_user AS direct_identity,
 NOT EXISTS(SELECT 1 FROM reachable WHERE rolsuper OR rolcreaterole OR rolcreatedb OR rolreplication OR rolbypassrls) AS safe_attributes,
 NOT EXISTS(SELECT 1 FROM reachable r JOIN pg_database d ON d.datdba=r.oid WHERE d.datname=current_database()) AS not_database_owner,
 NOT EXISTS(SELECT 1 FROM reachable r JOIN pg_namespace n ON n.nspowner=r.oid WHERE n.nspname='public') AS not_schema_owner,
 NOT EXISTS(SELECT 1 FROM reachable r JOIN pg_class c ON c.relowner=r.oid WHERE c.relnamespace='public'::regnamespace AND c.relkind IN ('r','p','v','m','S','f')) AS not_object_owner,
 NOT EXISTS(SELECT 1 FROM reachable r WHERE has_schema_privilege(r.oid,'public','CREATE') OR has_function_privilege(r.oid,'public.ledger_post(text,text,jsonb,text,text,uuid,uuid)','EXECUTE') OR has_function_privilege(r.oid,'public.fund_listing(uuid,uuid,text,bigint,text)','EXECUTE')) AS no_raw_posting,
 NOT EXISTS(SELECT 1 FROM reachable r CROSS JOIN protected p WHERE has_table_privilege(r.oid,p.oid,'INSERT,UPDATE,DELETE,TRUNCATE') OR has_any_column_privilege(r.oid,p.oid,'INSERT,UPDATE')) AS no_direct_financial_writes`);
 const checks=r.rows[0];
 if(!checks||Object.values(checks).some(v=>v!==true))throw new Error('Unsafe database runtime identity: '+Object.entries(checks??{}).filter(([,v])=>v!==true).map(([k])=>k).join(', '));
}
