import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {Pool} from 'pg';
import {buildApp} from '../dist/app.js';
import {assertRestrictedRuntime} from '../dist/db.js';

const runtimeUrl=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const ownerUrl=process.env.DATABASE_URL;
function disposable(url){
  const u=new URL(url);
  assert.ok(['127.0.0.1','localhost','[::1]'].includes(u.hostname),'fixtures require local disposable database');
  assert.ok(['/shehnat_ci','/adm006_validation'].includes(u.pathname),'fixtures require a named disposable CI database');
  return u;
}

test('a staff manager runs staff and roles within their own access, through the restricted runtime',
  {skip:!runtimeUrl||!ownerUrl},async()=>{
  disposable(runtimeUrl);disposable(ownerUrl);
  const owner=new Pool({connectionString:ownerUrl}),runtime=new Pool({connectionString:runtimeUrl});
  const config={databaseUrl:runtimeUrl,issuer:'https://securetoken.google.com/staff-managers-ci',audience:'ci',
    jwksUrl:'https://staff-managers-ci.invalid/jwks',port:8080,swagger:false};
  const done=[];
  const logins={create:async(_,username)=>{done.push(['create',username])},setPassword:async()=>{done.push(['password'])},remove:async()=>{done.push(['remove'])}};
  const run=randomUUID().slice(0,8),password='synthetic-password-1';
  let app,clients=0;
  try{
    await assertRestrictedRuntime(runtime);
    app=await buildApp(config,runtime,async token=>({
      issuer:config.issuer,subject:token,email:token+'@example.invalid',emailVerified:true,requireStaffMfa:true,secondFactor:'totp'
    }),logins);
    const person=async role=>{
      const token=randomUUID();
      const {rows:[user]}=await owner.query(
        "INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'!ci','staff','active',$2,$3) RETURNING id,version",
        [token+'@example.invalid',config.issuer,token]);
      assert.equal((await owner.query('INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code=$2',[user.id,role])).rowCount,1,'role '+role);
      // A separate client address for each person stays under the API's per-minute limits.
      return {id:user.id,token,address:'127.0.2.'+(++clients)};
    };
    const call=(who,method,url,payload)=>app.inject({method,url:'/api/v1/staff'+url,remoteAddress:who.address,headers:{authorization:'Bearer '+who.token},...(payload?{payload}:{})});
    const ok=async(who,method,url,payload,status=200)=>{const r=await call(who,method,url,payload);assert.equal(r.statusCode,status,method+' '+url+' '+r.body);return r.json()};
    const refused=async(who,method,url,payload,status=403,code='forbidden')=>{const r=await call(who,method,url,payload);assert.equal(r.statusCode,status,method+' '+url+' '+r.body);assert.equal(r.json().code,code)};
    const boss=await person('owner'),finance=await person('finance');
    const newRole=async(who,name,permissions)=>{
      const {id}=await ok(who,'POST','/roles',{name:name+' '+run,permissions,reason:'Synthetic'},201);
      return {id,name:name+' '+run,code:(await ok(who,'GET','/roles')).items.find(r=>r.id===id).code};
    };
    const managerRole=await newRole(boss,'Manager',['application.review','staff.manage']);
    const junior=await newRole(boss,'Junior',['application.review']);
    const manager=await person(managerRole.code);

    // Their own sign-in data is what the Admin app reads to show the staff screens.
    assert.deepEqual((await app.inject({url:'/api/v1/me',remoteAddress:manager.address,headers:{authorization:'Bearer '+manager.token}})).json().permissions.toSorted(),['application.review','staff.manage']);

    const create={username:'m'+run,password,name:'Synthetic',role:junior.code,reason:'Synthetic'};
    for(const role of ['finance','reviewer','operations',managerRole.code])await refused(manager,'POST','/directory',{...create,username:'x'+run,role});
    const made=await ok(manager,'POST','/directory',create,201);
    assert.deepEqual(done,[['create','m'+run]]);
    const rows=(await ok(manager,'GET','/directory?limit=100')).items;
    const row=id=>rows.find(r=>r.id===id);
    // The shared CI database may hold more than one page, so only check rows that are on it.
    for(const [id,canManage] of [[made.id,true],[manager.id,false],[boss.id,false],[finance.id,false]])if(row(id))assert.equal(row(id).can_manage,canManage,id);
    const reset=await ok(manager,'POST','/directory/'+made.id+'/password',{version:made.version,password,reason:'Synthetic'});
    const suspended=await ok(manager,'PATCH','/directory/'+made.id,{version:reset.version,action:'status',value:'suspended',reason:'Synthetic'});
    const active=await ok(manager,'PATCH','/directory/'+made.id,{version:suspended.version,action:'status',value:'active',reason:'Synthetic'});
    await refused(manager,'PATCH','/directory/'+made.id,{version:active.version,action:'grant_role',value:'finance',reason:'Synthetic'});
    for(const target of [finance.id,boss.id,manager.id]){
      await refused(manager,'PATCH','/directory/'+target,{version:1,action:'display_name',value:'No',reason:'Synthetic'});
      await refused(manager,'POST','/directory/'+target+'/password',{version:1,password,reason:'Synthetic'});
    }

    const roles=(await ok(manager,'GET','/roles')).items;
    const flags=code=>{const r=roles.find(x=>x.code===code);return [r.canEdit,r.canAssign]};
    assert.deepEqual([flags(junior.code),flags(managerRole.code),flags('finance'),flags('owner')],[[true,true],[false,false],[false,false],[false,false]]);
    await refused(manager,'POST','/roles',{name:'Wide '+run,permissions:['treasury.manage'],reason:'Synthetic'});
    await refused(manager,'PATCH','/roles/'+managerRole.id,{version:1,name:managerRole.name,permissions:['staff.manage'],active:true,reason:'Synthetic'});
    await ok(manager,'PATCH','/roles/'+junior.id,{version:1,name:junior.name,permissions:['application.review'],active:true,reason:'Synthetic'});
    await refused(boss,'POST','/roles',{name:'Mixed '+run,permissions:['staff.manage','treasury.manage'],reason:'Synthetic'},400,'invalid_request');
    await refused(boss,'PATCH','/directory/'+manager.id,{version:1,action:'grant_role',value:'finance',reason:'Synthetic'},422,'manage_staff_conflict');

    // Each change alone is allowed; together they would pair Manage staff with Treasury.
    // Whichever is saved second must be refused, however the two overlap.
    const second=await newRole(boss,'Second',['application.review']);
    const both=await person(second.code);
    const [grant,tick]=await Promise.all([
      call(boss,'PATCH','/directory/'+both.id,{version:1,action:'grant_role',value:'finance',reason:'Synthetic'}),
      call(boss,'PATCH','/roles/'+second.id,{version:1,name:second.name,permissions:['application.review','staff.manage'],active:true,reason:'Synthetic'}),
    ]);
    assert.deepEqual([grant.statusCode,tick.statusCode].toSorted(),[200,422],grant.body+tick.body);
    assert.equal((grant.statusCode===422?grant:tick).json().code,'manage_staff_conflict');

    // Removing the tick stops the very next request.
    await ok(boss,'PATCH','/roles/'+managerRole.id,{version:1,name:managerRole.name,permissions:['application.review'],active:true,reason:'Synthetic'});
    await refused(manager,'GET','/directory');
    await refused(manager,'GET','/roles');
  }finally{
    await app?.close();
    await runtime.end();await owner.end();
  }
});
