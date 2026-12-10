import {Pool,type PoolClient} from 'pg';
export const makePool=(connectionString:string)=>new Pool({connectionString,max:10,connectionTimeoutMillis:5000,statement_timeout:15000});
export async function tx<T>(pool:Pool,work:(c:PoolClient)=>Promise<T>):Promise<T>{
 const c=await pool.connect();try{await c.query('BEGIN ISOLATION LEVEL READ COMMITTED');const result=await work(c);await c.query('COMMIT');return result}catch(e){try{await c.query('ROLLBACK')}catch{}throw e}finally{c.release()}
}
