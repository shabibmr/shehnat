import type {Pool} from 'pg';
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
/** Operator-only bounded processor. One command per committed implicit transaction.
 * No scheduler or runtime grant. Abort prevents further claims, not an in-flight commit.
 */
export async function processTreasuryExports(pool:Pick<Pool,'query'>,signal:AbortSignal,maxJobs=10){
 if(!Number.isInteger(maxJobs)||maxJobs<1||maxJobs>20)throw Error('invalid export job budget');
 const results:{id:string;state:'ready'|'failed'}[]=[];
 let idle=false;
 while(!signal.aborted&&results.length<maxJobs){
  const {rows}=await pool.query<{result:unknown}>('SELECT public.process_next_treasury_export() result');
  if(rows.length!==1)throw Error('missing export processor response');
  const result=rows[0].result;
  if(result===null){idle=true;break}
  if(!result||typeof result!=='object'||!('id' in result)||!('state' in result)||typeof result.id!=='string'||!uuid.test(result.id)||(result.state!=='ready'&&result.state!=='failed'))throw Error('invalid export processor response');
  if(results.some(r=>r.id===result.id))throw Error('duplicate terminal export result');
  results.push({id:result.id,state:result.state});
 }
 return {processed:results,idle,budgetReached:results.length===maxJobs,aborted:signal.aborted};
}
