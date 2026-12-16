import {makePool} from './db.js';
import {runDisposableExportSchedule} from './export-scheduler.js';
/** Explicit isolated process; does not provision a login, schedule recurring reports or launch production. */
export async function disposableExportEntry(env:NodeJS.ProcessEnv=process.env){
 if(env.SHEHNAT_REPORT_MODE!=='disposable-local'||env.NODE_ENV==='production'||env.SHEHNAT_RUNTIME_ENV!==undefined)throw Error('report deployment not authorized');
 const uri=env.REPORT_DATABASE_URL;if(!uri)throw Error('report database URL required');
 const u=new URL(uri);
 if(!['postgres:','postgresql:'].includes(u.protocol)||u.hostname!=='127.0.0.1'||!/^\/shehnat_(ci|test|disposable)_[a-z0-9_]{1,40}$/.test(u.pathname)||u.search||u.hash)throw Error('isolated disposable target required');
 const pool=makePool(uri),abort=new AbortController();const stop=()=>abort.abort();
 process.once('SIGINT',stop);process.once('SIGTERM',stop);
 try{return await runDisposableExportSchedule(pool,abort.signal,{intervalMs:1000,maxJobs:10,maxBatches:60},sample=>console.log(JSON.stringify({reportProcessor:sample})))}finally{process.off('SIGINT',stop);process.off('SIGTERM',stop);await pool.end()}
}
