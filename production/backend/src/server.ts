import {config} from './config.js';
import {makePool,assertRestrictedRuntime,assertVerifiedRuntimeConnection} from './db.js';
import {buildApp} from './app.js';
const c=config(),requireTls=process.env.REQUIRE_VERIFIED_DB_TLS==='true',pool=makePool(c.databaseUrl,requireTls);
try{await assertRestrictedRuntime(pool);if(requireTls){const result=await assertVerifiedRuntimeConnection(pool);console.log('Verified staging database runtime:',JSON.stringify(result))}}catch(e){await pool.end();throw e}
const app=await buildApp(c,pool);
async function stop(){await app.close();await pool.end()}
process.once('SIGTERM',()=>void stop());process.once('SIGINT',()=>void stop());
try{await app.listen({host:'0.0.0.0',port:c.port})}catch{await stop();process.exitCode=1}
