import type {Pool} from 'pg';
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
/** Trusted operator connection only. Returns after commit; never creates settlement. */
export async function captureDiagnostic(pool:Pick<Pool,'connect'>,actorId:string,listingId:string,expectedRevision:number){
 if(typeof actorId!=='string'||typeof listingId!=='string'||!uuid.test(actorId)||!uuid.test(listingId)||!Number.isSafeInteger(expectedRevision)||expectedRevision<0||expectedRevision>=2147483647)throw Error('invalid diagnostic identity');
 const c=await pool.connect();let broken=false,committing=false;
 try{
  await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
  const {rows}=await c.query<{result:unknown}>('SELECT public.capture_settlement_diagnostic($1,$2,$3) result',[actorId,listingId,expectedRevision]);
  const result=rows[0]?.result;
  if(rows.length!==1||!result||typeof result!=='object'||Array.isArray(result)||!('executionEnabled' in result)||result.executionEnabled!==false||!('eligibleForApproval' in result)||result.eligibleForApproval!==false||!('revision' in result)||result.revision!==expectedRevision+1||!('id' in result)||typeof result.id!=='string'||!uuid.test(result.id)||!('evidenceHash' in result)||typeof result.evidenceHash!=='string'||!/^[0-9a-f]{64}$/.test(result.evidenceHash))throw Error('invalid diagnostic receipt');
  committing=true;
  const committed=await c.query('COMMIT');
  if(committed.command!=='COMMIT')throw Error('diagnostic transaction did not commit');
  return result;
 }catch(e){if(committing)broken=true;try{await c.query('ROLLBACK')}catch{broken=true}throw e}finally{c.release(broken)}
}
