import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {Pool} from 'pg';
import {buildApp} from '../dist/app.js';
import {assertRestrictedRuntime} from '../dist/db.js';

const runtimeUrl=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const operatorUrl=process.env.DATABASE_URL;

test('named operator enrollment binds issuer and subject, not email, and denies API provisioning',
 {skip:!runtimeUrl||!operatorUrl},async()=>{
  const runtimeAddress=new URL(runtimeUrl),operatorAddress=new URL(operatorUrl);
  for(const u of [runtimeAddress,operatorAddress]){
    assert.ok(['127.0.0.1','localhost','[::1]'].includes(u.hostname));
    assert.ok(['/shehnat_ci','/adm006_validation'].includes(u.pathname));
  }
  assert.equal(runtimeAddress.host,operatorAddress.host);
  assert.equal(runtimeAddress.pathname,operatorAddress.pathname);
  assert.equal(runtimeAddress.username,'shehnat_ci_onboarding');
  const operator=new Pool({connectionString:operatorUrl}),runtime=new Pool({connectionString:runtimeUrl});
  const issuer='https://securetoken.google.com/ci-enrollment';
  const subject=randomUUID(),email=subject+'@example.invalid';
  const config={databaseUrl:runtimeUrl,issuer,audience:'ci-enrollment',jwksUrl:issuer+'/jwks',port:8080,swagger:false};
  const tokens=new Map([
    ['correct',{issuer,subject,email,emailVerified:true,requireStaffMfa:true,secondFactor:'totp'}],
    ['different-subject',{issuer,subject:randomUUID(),email,emailVerified:true,requireStaffMfa:true,secondFactor:'totp'}],
    ['different-issuer',{issuer:issuer+'-other',subject,email,emailVerified:true,requireStaffMfa:true,secondFactor:'totp'}],
    ['changed-email',{issuer,subject,email:randomUUID()+'@example.invalid',emailVerified:true,requireStaffMfa:true,secondFactor:'totp'}],
    ['no-mfa',{issuer,subject,email,emailVerified:true,requireStaffMfa:true}]
  ]);
  let app;
  try{
    await assertRestrictedRuntime(runtime);
    const {rows:[owner]}=await operator.query("INSERT INTO users(email,password_hash,account_type,status) VALUES($1,'!ci','staff','active') RETURNING id",[randomUUID()+'@example.invalid']);
    await operator.query("INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code='owner'",[owner.id]);
    const args=[owner.id,issuer,subject,email,'reviewer','Synthetic reviewer','Approved CI fixture'];
    const sql='SELECT public.iam_provision_named_staff($1,$2,$3,$4,$5,$6,$7) result';
    await assert.rejects(runtime.query(sql,args),e=>e.code==='42501');
    app=await buildApp(config,runtime,async token=>tokens.get(token));
    const read=token=>app.inject({url:'/api/v1/staff/identity',headers:{authorization:'Bearer '+token}});
    assert.equal((await read('correct')).statusCode,403);
    const {rows:[{result:created}]}=await operator.query(sql,args);
    assert.equal(created.version,2);
    await assert.rejects(operator.query(sql,args),e=>e.code==='23505');
    for(const token of ['correct','changed-email']){
      const response=await read(token);
      assert.equal(response.statusCode,200,response.body);
      assert.equal(response.json().id,created.id);
      assert.equal(response.json().displayName,'Synthetic reviewer');
      assert.deepEqual(response.json().roles,['reviewer']);
    }
    for(const token of ['different-subject','different-issuer','no-mfa']){
      const response=await read(token);
      assert.equal(response.statusCode,403,response.body);
      assert.equal(response.json().code,token==='no-mfa'?'staff_mfa_required':'account_not_active');
    }
    const audit=await operator.query("SELECT action FROM audit_logs WHERE entity_id=$1 AND actor_id=$2 ORDER BY action",[created.id,owner.id]);
    assert.deepEqual(audit.rows.map(x=>x.action),['staff.display_name','staff.provision']);
    const sameEmail=await operator.query('SELECT count(*)::int n FROM users WHERE email=$1',[email]);
    assert.equal(sameEmail.rows[0].n,1);
    await assert.rejects(operator.query(sql,[owner.id,issuer,randomUUID(),email,'reviewer','Duplicate','CI fixture']),e=>e.code==='23505');
    await assert.rejects(operator.query(sql,[created.id,issuer,randomUUID(),randomUUID()+'@example.invalid','owner','Denied','CI fixture']),e=>e.code==='42501');
  }finally{
    if(app)await app.close();
    await runtime.end();
    await operator.end();
  }
});
