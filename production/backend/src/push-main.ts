import {readFile} from 'node:fs/promises';
import {makePool} from './db.js';
import {fcmSender,parseServiceAccount} from './fcm.js';
import {runPushWorker} from './push-worker.js';

// Explicit invocation only: node dist/push-main.js. Needs its own restricted
// login holding only shehnat_push_worker. Production is not authorised.
export async function pushEntry(env:NodeJS.ProcessEnv=process.env){
 if(env.SHEHNAT_PUSH_ENABLED!=='true'||env.SHEHNAT_RUNTIME_ENV!=='staging')throw Error('push worker deployment not authorized');
 const uri=env.PUSH_DATABASE_URL,file=env.FCM_SERVICE_ACCOUNT_FILE;
 if(!uri||!file)throw Error('push worker configuration required');
 const send=fcmSender(parseServiceAccount(await readFile(file,'utf8')));
 const pool=makePool(uri,true),abort=new AbortController();const stop=()=>abort.abort();
 process.once('SIGINT',stop);process.once('SIGTERM',stop);
 try{await runPushWorker(pool,send,abort.signal,status=>console.log(JSON.stringify({pushWorker:status})))}
 finally{process.off('SIGINT',stop);process.off('SIGTERM',stop);await pool.end()}
}
if(import.meta.url===`file://${process.argv[1]}`)pushEntry().catch(()=>{console.error('push worker startup or service failed');process.exitCode=1});
