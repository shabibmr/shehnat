import { Pool } from 'pg';
import { parseArgs } from 'node:util';
import { pathToFileURL } from 'node:url';
import { randomUUID } from 'node:crypto';

const staffRoles = new Set(['owner','reviewer','operations','finance']);
const actions = new Set(['create','grant','revoke','activate','suspend']);
export async function provision(pool, input) {
  const {action, issuer, uid, email, role, actorId, reason, apply=false} = input;
  if (!actions.has(action) || !/^https:\/\/securetoken\.google\.com\/[a-z0-9-]+$/.test(issuer ?? '') ||
      typeof uid !== 'string' || !uid.trim() || uid.length>128 ||
      !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(actorId ?? '') ||
      typeof reason !== 'string' || !reason.trim() || reason.length>1000) throw new Error('Invalid action, issuer, Firebase UID, owner ID or reason');
  if (['create','grant','revoke'].includes(action) && !staffRoles.has(role)) throw new Error('Invalid staff role');
  if (action==='create' && (typeof email!=='string' || email.length>254 || !/^[^\s@]+@[^\s@]+$/.test(email))) throw new Error('Valid verified Firebase email required');
  const c=await pool.connect();
  try {
    await c.query('BEGIN');
    // Serialize with other provisioning calls and direct role/status writes.
    await c.query('LOCK TABLE public.users, public.roles, public.user_roles IN SHARE ROW EXCLUSIVE MODE');
    const owner=await c.query(`SELECT u.id FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id JOIN public.roles r ON r.id=ur.role_id WHERE u.id=$1 AND u.account_type='staff' AND u.status='active' AND ur.revoked_at IS NULL AND r.code='owner' AND r.is_active`,[actorId]);
    if (!owner.rowCount) throw new Error('Active owner required');
    let target=(await c.query('SELECT id,account_type,status,email FROM public.users WHERE oidc_issuer=$1 AND oidc_subject=$2',[issuer,uid])).rows[0];
    let changed=false;
    const before=target?.status??null;
    let roleId;
    if (['create','grant','revoke'].includes(action)) {
      roleId=(await c.query('SELECT id FROM public.roles WHERE code=$1 AND is_active',[role])).rows[0]?.id;
      if (!roleId) throw new Error('Active role not found');
    }
    if (action==='create') {
      if (target) throw new Error('Identity already exists; use explicit grant');
      target=(await c.query(`INSERT INTO public.users(email,password_hash,account_type,status,email_verified_at,oidc_issuer,oidc_subject) VALUES(lower($1),'!external-oidc-disabled','staff','active',now(),$2,$3) RETURNING id,account_type,status`,[email,issuer,uid])).rows[0];
      await c.query('INSERT INTO public.user_roles(user_id,role_id,assigned_by) VALUES($1,$2,$3)',[target.id,roleId,actorId]);
      changed=true;
    } else {
      if (!target || target.account_type!=='staff') throw new Error('Staff identity not found');
      if (action==='grant') {
        const exists=await c.query('SELECT 1 FROM public.user_roles WHERE user_id=$1 AND role_id=$2 AND revoked_at IS NULL',[target.id,roleId]);
        if (!exists.rowCount) {await c.query('INSERT INTO public.user_roles(user_id,role_id,assigned_by) VALUES($1,$2,$3)',[target.id,roleId,actorId]);changed=true;}
      } else if (action==='revoke') {
        changed=!!(await c.query('UPDATE public.user_roles SET revoked_at=now(),revoked_by=$3 WHERE user_id=$1 AND role_id=$2 AND revoked_at IS NULL',[target.id,roleId,actorId])).rowCount;
      } else {
        const status=action==='activate'?'active':'suspended';
        if (target.status==='disabled') throw new Error('Disabled account requires separate recovery procedure');
        if (target.status!==status) {
          await c.query('UPDATE public.users SET status=$2,token_version=token_version+1,version=version+1,updated_at=now() WHERE id=$1',[target.id,status]);
          target.status=status;changed=true;
        }
      }
    }
    const remaining=await c.query(`SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id JOIN public.roles r ON r.id=ur.role_id WHERE u.account_type='staff' AND u.status='active' AND ur.revoked_at IS NULL AND r.code='owner' AND r.is_active LIMIT 1`);
    if (!remaining.rowCount) throw new Error('Cannot remove last active owner');
    if(changed) await c.query(`INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details) VALUES($1,'user',$2,'staff_user',$3,$4,$5::jsonb)`,[actorId,'staff.'+action,target.id,randomUUID(),JSON.stringify({reason:reason.trim(),role:role??null,previousStatus:before,status:target.status})]);
    await c.query(apply?'COMMIT':'ROLLBACK');
    return {action,changed,applied:apply,userId:apply||action!=='create'?target.id:null};
  } catch(e) {await c.query('ROLLBACK');throw e;} finally {c.release();}
}

async function main(){
  const {values}=parseArgs({options:{action:{type:'string'},issuer:{type:'string'},uid:{type:'string'},email:{type:'string'},role:{type:'string'},'actor-id':{type:'string'},reason:{type:'string'},apply:{type:'boolean',default:false}},strict:true});
  if(!process.env.STAFF_ADMIN_DATABASE_URL) throw new Error('STAFF_ADMIN_DATABASE_URL required (operator connection, never API credentials)');
  const pool=new Pool({connectionString:process.env.STAFF_ADMIN_DATABASE_URL,max:1,connectionTimeoutMillis:5000,statement_timeout:15000});
  try {console.log(JSON.stringify(await provision(pool,{...values,actorId:values['actor-id']})));} finally {await pool.end();}
}
if(process.argv[1] && import.meta.url===pathToFileURL(process.argv[1]).href) main().catch(e=>{console.error(e.code?'Database operation failed: '+e.code:e.message);process.exitCode=1;});
