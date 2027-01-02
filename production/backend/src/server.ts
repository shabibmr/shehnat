import {config} from './config.js';
import {makePool,assertRestrictedRuntime,assertVerifiedRuntimeConnection} from './db.js';
import {buildApp} from './app.js';
import {parseServiceAccount} from './fcm.js';
import {firebaseAccounts} from './firebase-accounts.js';
const host=process.env.LISTEN_HOST??'0.0.0.0';
if(!['0.0.0.0','127.0.0.1'].includes(host))throw Error('Invalid LISTEN_HOST');
const c=config(),requireTls=c.requireVerifiedDbTls===true,pool=makePool(c.databaseUrl,requireTls);
try{await assertRestrictedRuntime(pool);if(requireTls){const result=await assertVerifiedRuntimeConnection(pool);console.log('Verified staging database runtime:',JSON.stringify(result))}}catch(e){await pool.end();throw e}
// Without this key the API still runs; creating staff and resetting passwords answer 503.
let logins;
if(c.staffLoginServiceAccount){
 const account=parseServiceAccount(c.staffLoginServiceAccount);
 if(account.project_id!==c.audience)throw Error('Staff login service account belongs to another Firebase project');
 logins=firebaseAccounts(account);
}
const app=await buildApp(c,pool,undefined,logins);
async function stop(){await app.close();await pool.end()}
process.once('SIGTERM',()=>void stop());process.once('SIGINT',()=>void stop());
try{await app.listen({host,port:c.port})}catch{await stop();process.exitCode=1}
