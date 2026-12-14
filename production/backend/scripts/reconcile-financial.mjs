import {Pool} from 'pg';
import {pathToFileURL} from 'node:url';
import {reconcileUnified} from '../dist/unified-reconciliation.js';
import {persistReconciliationReport} from '../dist/reconciliation-report-file.js';

// Explicit operator invocation only. No application credential fallback or financial writes.
export async function generateOperatorReport(pool,directory){
 if(typeof directory!=='string'||!directory.trim())throw Error('report directory required');
 const diagnostic=await reconcileUnified(pool);
 const saved=await persistReconciliationReport(directory,diagnostic);
 return {...saved,hasExceptions:diagnostic.report.hasExceptions,
  truncated:diagnostic.report.truncated,coverage:diagnostic.report.coverage,releaseCertified:false};
}
export async function main(args=process.argv.slice(2),env=process.env,io=console){
 if(args.length!==1||!args[0].trim()||!env.SHEHNAT_RECONCILIATION_DATABASE_URL){
  io.error('Usage: set SHEHNAT_RECONCILIATION_DATABASE_URL to an authorized read-only operator connection; pass an existing private report directory.');
  return 1;
 }
 let pool;
 try{
  pool=new Pool({connectionString:env.SHEHNAT_RECONCILIATION_DATABASE_URL,max:1,connectionTimeoutMillis:10000});
  const result=await generateOperatorReport(pool,args[0]);
  io.log(JSON.stringify(result));
  return result.hasExceptions||result.truncated?2:0;
 }catch{
  io.error('Unable to generate a reconciliation diagnostic. Check authorized access and the private report directory.');
  return 1;
 }finally{if(pool)await pool.end()}
}
if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href){
 process.exitCode=await main();
}
