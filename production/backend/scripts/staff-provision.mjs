import { Pool } from 'pg';
import { parseArgs } from 'node:util';
import { pathToFileURL } from 'node:url';

const staffRoles = new Set(['owner','reviewer','operations','finance']);
const actions = new Set(['create','grant','revoke','activate','suspend']);
export async function provision(pool, input) {
  const {action, issuer, uid, email, role, actorId, reason, apply=false} = input;
  const expectedVersion=Number(input.version);
  if (!actions.has(action) || !/^https:\/\/securetoken\.google\.com\/[a-z0-9-]+$/.test(issuer ?? '') ||
      typeof uid !== 'string' || !uid.trim() || uid.length>128 ||
      !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(actorId ?? '') ||
      typeof reason !== 'string' || !reason.trim() || reason.length>1000) throw new Error('Invalid action, issuer, Firebase UID, owner ID or reason');
  if (['create','grant','revoke'].includes(action) && !staffRoles.has(role)) throw new Error('Invalid staff role');
  if (action==='create' && (typeof email!=='string' || email.length>254 || !/^[^\s@]+@[^\s@]+$/.test(email))) throw new Error('Valid verified Firebase email required');
  if(action!=='create' && (!(typeof input.version==='number'||typeof input.version==='string') || !/^[1-9][0-9]*$/.test(String(input.version)) || !Number.isSafeInteger(expectedVersion) || expectedVersion>2147483647)) throw new Error('Current staff version required for mutation');
  if(action!=='create' && role==='owner') throw new Error('Existing owner role changes require a separate authorized recovery procedure');
  const c=await pool.connect();
  try {
    await c.query('BEGIN');
    // Share the canonical management serialization lock; never take broad
    // table locks or write role/status tables directly.
    await c.query('SELECT pg_advisory_xact_lock(41902)');
    const owner=await c.query('SELECT public.common_is_owner($1) allowed',[actorId]);
    if (!owner.rows[0]?.allowed) throw new Error('Active owner required');
    const target=(await c.query('SELECT id,account_type,status,version FROM public.users WHERE oidc_issuer=$1 AND oidc_subject=$2',[issuer,uid])).rows[0];
    let userId,version;
    if(action==='create'){
      if(target) throw new Error('Identity already exists; use explicit grant');
      // Existing independently verified operator enrollment command.
      userId=(await c.query('SELECT public.iam_provision_staff($1,$2,$3,$4,$5,$6) id',[actorId,issuer,uid,email,role,reason])).rows[0].id;
      version=1;
    }else{
      if(!target||target.account_type!=='staff') throw new Error('Staff identity not found');
      if(target.status==='disabled') throw new Error('Disabled account requires separate recovery procedure');
      if(target.version!==expectedVersion) throw Object.assign(new Error('Stale staff version'),{code:'40001'});
      const command=action==='grant'?'grant_role':action==='revoke'?'revoke_role':'status';
      const value=action==='grant'||action==='revoke'?role:action==='activate'?'active':'suspended';
      const {result}= (await c.query('SELECT public.owner_staff_manage($1,$2,$3,$4,$5,$6) result',[actorId,target.id,expectedVersion,command,value,reason])).rows[0];
      userId=result.id;version=result.version;
    }
    await c.query(apply?'COMMIT':'ROLLBACK');
    return {action,changed:true,applied:apply,userId:apply||action!=='create'?userId:null,version};
  } catch(e) {await c.query('ROLLBACK');throw e;} finally {c.release();}
}

async function main(){
  const {values}=parseArgs({options:{action:{type:'string'},issuer:{type:'string'},uid:{type:'string'},email:{type:'string'},role:{type:'string'},version:{type:'string'},'actor-id':{type:'string'},reason:{type:'string'},apply:{type:'boolean',default:false}},strict:true});
  if(!process.env.STAFF_ADMIN_DATABASE_URL) throw new Error('STAFF_ADMIN_DATABASE_URL required (operator connection, never API credentials)');
  const pool=new Pool({connectionString:process.env.STAFF_ADMIN_DATABASE_URL,max:1,connectionTimeoutMillis:5000,statement_timeout:15000});
  try {console.log(JSON.stringify(await provision(pool,{...values,actorId:values['actor-id']})));} finally {await pool.end();}
}
if(process.argv[1] && import.meta.url===pathToFileURL(process.argv[1]).href) main().catch(e=>{console.error(e.code?'Database operation failed: '+e.code:e.message);process.exitCode=1;});
