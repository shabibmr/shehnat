import {readDisposableQueueAlertPolicy,createDisposableQueueAlertMonitor} from './queue-alert-evaluation.js';
import {renderQueueMetrics} from './outbox-queue-health.js';
import {createWorkerTelemetry} from './worker-telemetry.js';
import {makePool} from './db.js';
import {runLocalWorker} from './local-worker-service.js';
/** Explicit opt-in process: disposable local tests, or staging. */
export async function workerEntry(env:NodeJS.ProcessEnv=process.env){
 // Staging workers were approved by the owner (WORKER-AUTH); production was not.
 const staging=env.SHEHNAT_WORKER_MODE==='staging'&&env.SHEHNAT_RUNTIME_ENV==='staging';
 if(!staging&&(env.SHEHNAT_WORKER_MODE!=='disposable-local' || env.NODE_ENV==='production'||env.SHEHNAT_RUNTIME_ENV!==undefined))throw Error('worker deployment not authorized');
 const uri=env.WORKER_DATABASE_URL;if(!uri)throw Error('worker database URL required');
 if(!staging){
  const u=new URL(uri);
  if(!['postgres:','postgresql:'].includes(u.protocol)||u.hostname!=='127.0.0.1'||!/^\/shehnat_(ci|test|disposable)_[a-z0-9_]{1,40}$/.test(u.pathname)||u.search||u.hash)throw Error('isolated disposable target required');
 }
 const alertPolicy=readDisposableQueueAlertPolicy(env),observeAlerts=alertPolicy?createDisposableQueueAlertMonitor(alertPolicy):undefined;
 const pool=makePool(uri,staging),abort=new AbortController();const stop=()=>abort.abort();
 process.once('SIGINT',stop);process.once('SIGTERM',stop);
 const telemetry=createWorkerTelemetry();
 try{await runLocalWorker(pool,abort.signal,s=>{telemetry.reportLocal(s);console.log(JSON.stringify({workerStatus:s,workerFamilies:telemetry.familyHealth(60000),workerService:telemetry.localServiceHealth(60000)}))},sample=>{
  console.log(JSON.stringify({queueHealth:sample,queueMetrics:renderQueueMetrics(sample)}));
  if(observeAlerts){const observation=observeAlerts(sample,Date.now());if(observation.stateChanged||observation.raised.length||observation.cleared.length)console.log(JSON.stringify({disposableQueueAlert:observation}))}
 },5)}finally{process.off('SIGINT',stop);process.off('SIGTERM',stop);await pool.end()}
}
