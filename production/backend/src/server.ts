import {config} from './config.js';
import {makePool} from './db.js';
import {buildApp} from './app.js';
const c=config(),pool=makePool(c.databaseUrl),app=await buildApp(c,pool);
async function stop(){await app.close();await pool.end()}
process.once('SIGTERM',()=>void stop());process.once('SIGINT',()=>void stop());
try{await app.listen({host:'0.0.0.0',port:c.port})}catch{await stop();process.exitCode=1}
