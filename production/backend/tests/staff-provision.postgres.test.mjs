import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {Pool} from 'pg';
import {provision} from '../scripts/staff-provision.mjs';
const url=process.env.DATABASE_URL;
test('staff provisioning transactional lifecycle and audit',{skip:!url},async()=>{
 const pool=new Pool({connectionString:url});
 const uid=randomUUID(), issuer='https://securetoken.google.com/ci-test';
 const owner=(await pool.query("INSERT INTO public.users(email,password_hash,account_type,status) VALUES($1,'!test','staff','active') RETURNING id",[randomUUID()+'@example.invalid'])).rows[0].id;
 try{
  await pool.query("INSERT INTO public.user_roles(user_id,role_id) SELECT $1,id FROM public.roles WHERE code='owner'",[owner]);
  const input={issuer,uid,email:uid+'@example.invalid',actorId:owner,reason:'synthetic test',role:'reviewer',action:'create'};
  assert.equal((await provision(pool,input)).applied,false);
  assert.equal((await pool.query('SELECT id FROM public.users WHERE oidc_issuer=$1 AND oidc_subject=$2',[issuer,uid])).rowCount,0);
  const created=await provision(pool,{...input,apply:true});
  assert.equal(created.changed,true);
  await assert.rejects(provision(pool,{...input,apply:true}),/already exists/);
  await assert.rejects(provision(pool,{...input,action:'grant',actorId:created.userId,role:'finance',apply:true}),/Active owner required/);
  assert.equal((await provision(pool,{...input,action:'grant',apply:true})).changed,false);
  assert.equal((await provision(pool,{...input,action:'grant',role:'finance',apply:true})).changed,true);
  assert.equal((await provision(pool,{...input,action:'revoke',role:'finance',apply:true})).changed,true);
  await provision(pool,{...input,action:'suspend',apply:true});
  assert.equal((await pool.query('SELECT status FROM public.users WHERE id=$1',[created.userId])).rows[0].status,'suspended');
  await provision(pool,{...input,action:'activate',apply:true});
  const audit=await pool.query("SELECT action FROM public.audit_logs WHERE entity_id=$1 AND entity_type='staff_user'",[created.userId]);
  assert.deepEqual(audit.rows.map(x=>x.action).sort(),['staff.activate','staff.create','staff.grant','staff.revoke','staff.suspend']);
 } finally {await pool.end();}
});
