import {config} from './config.js';
import {makePool,assertRestrictedRuntime,assertVerifiedRuntimeConnection} from './db.js';
import {buildApp} from './app.js';
const host=process.env.LISTEN_HOST??'0.0.0.0';
if(!['0.0.0.0','127.0.0.1'].includes(host))throw Error('Invalid LISTEN_HOST');
const c=config(),requireTls=process.env.REQUIRE_VERIFIED_DB_TLS==='true',pool=makePool(c.databaseUrl,requireTls);
try{await assertRestrictedRuntime(pool);if(requireTls){const result=await assertVerifiedRuntimeConnection(pool);console.log('Verified staging database runtime:',JSON.stringify(result))}}catch(e){await pool.end();throw e}
const app=await buildApp(c,pool);
async function stop(){await app.close();await pool.end()}
process.once('SIGTERM',()=>void stop());process.once('SIGINT',()=>void stop());
try{await app.listen({host,port:c.port})}catch{await stop();process.exitCode=1}
