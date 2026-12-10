import {config} from './config.js';
import {makePool,assertRestrictedRuntime} from './db.js';
import {buildApp} from './app.js';
const c=config(),pool=makePool(c.databaseUrl);
try{await assertRestrictedRuntime(pool)}catch(e){await pool.end();throw e}
const app=await buildApp(c,pool);
async function stop(){await app.close();await pool.end()}
process.once('SIGTERM',()=>void stop());process.once('SIGINT',()=>void stop());
try{await app.listen({host:'0.0.0.0',port:c.port})}catch{await stop();process.exitCode=1}
