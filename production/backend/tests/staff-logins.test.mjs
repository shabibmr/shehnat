import test from 'node:test';
import assert from 'node:assert/strict';
import {generateKeyPairSync} from 'node:crypto';
import {buildApp} from '../dist/app.js';
import {ApiError} from '../dist/auth.js';
import {firebaseAccounts} from '../dist/firebase-accounts.js';

const id='01900000-0000-7000-8000-000000000001',target='01900000-0000-7000-8000-000000000002';
const config={databaseUrl:'',issuer:'https://securetoken.google.com/synthetic-project',audience:'synthetic-project',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
const password='synthetic-password-1';
const body={username:'ahmed.ops',password,name:'Synthetic',role:'finance',reason:'Synthetic'};
const base='/api/v1/staff/directory';

async function rig({logins,fail={},accountType='staff',saved=0}={}){
 const calls=[];
 const client={query:async(sql,args)=>{
  calls.push(sql.match(/staff_create|staff_password_target/)?.[0]??sql.split(' ')[0]);
  assert.ok(!JSON.stringify(args??[]).includes(password),'password sent to the database');
  if(fail[calls.at(-1)])throw fail[calls.at(-1)];
  if(sql.includes('staff_create')){assert.deepEqual([args[0],args[1],...args.slice(3)],[id,config.issuer,'ahmed.ops','Synthetic','finance','Synthetic']);return {rowCount:1,rows:[{result:{id:target,version:2}}]}}
  if(sql.includes('staff_password_target')){assert.deepEqual(args,[id,target,2,'Synthetic']);return {rowCount:1,rows:[{result:{id:target,version:3,subject:'firebase-uid'}}]}}
  return {rows:[]};
 },release(){}};
 const pool={connect:async()=>client,query:async sql=>{
  if(sql.includes('FROM users u'))return {rowCount:1,rows:[{id,account_type:accountType,permissions:[]}]};
  calls.push('saved?');return {rowCount:saved,rows:[]};
 }};
 const recorded=logins&&Object.fromEntries(['create','setPassword','remove'].map(name=>[name,async(...args)=>{calls.push(name);await logins[name]?.(...args)}]));
 const app=await buildApp(config,pool,async()=>({issuer:config.issuer,subject:'owner',emailVerified:true}),recorded);
 const post=(url,payload)=>app.inject({method:'POST',url,headers:{authorization:'Bearer synthetic'},payload});
 return {app,calls,post};
}

test('creates the staff record and its login together',async()=>{
 const {app,calls,post}=await rig({logins:{create:async(uid,username,value)=>{assert.match(uid,/^[0-9a-f-]{36}$/);assert.deepEqual([username,value],['ahmed.ops',password])}}});
 try{
  const r=await post(base,body);
  assert.equal(r.statusCode,201,r.body);assert.deepEqual(r.json(),{id:target,version:2});assert.equal(r.headers['cache-control'],'no-store');
  assert.deepEqual(calls,['BEGIN','staff_create','create','COMMIT']);
 }finally{await app.close()}
});

test('a Firebase refusal leaves no staff record and no login',async()=>{
 for(const [error,status] of [[new ApiError(409,'username_taken'),409],[new ApiError(422,'weak_password'),422],[new ApiError(503,'staff_login_unavailable'),503]]){
  const {app,calls,post}=await rig({logins:{create:async()=>{throw error}}});
  try{
   const r=await post(base,body);assert.equal(r.statusCode,status);assert.equal(r.json().code,error.code);
   assert.deepEqual(calls,['BEGIN','staff_create','create','ROLLBACK','saved?','remove']);
  }finally{await app.close()}
 }
});

test('a failed commit removes the login, unless the record was saved after all',async()=>{
 for(const saved of [0,1]){
  const {app,calls,post}=await rig({logins:{},fail:{COMMIT:new Error('connection lost')},saved});
  try{
   assert.equal((await post(base,body)).statusCode,500);
   assert.equal(calls.includes('remove'),saved===0);
  }finally{await app.close()}
 }
});

test('database refusals never reach Firebase',async()=>{
 for(const [code,status,name] of [['42501',403,'forbidden'],['23505',409,'username_taken'],['22023',400,'invalid_request']]){
  const {app,calls,post}=await rig({logins:{},fail:{staff_create:Object.assign(Error('denied'),{code})}});
  try{const r=await post(base,body);assert.equal(r.statusCode,status);assert.equal(r.json().code,name);assert.deepEqual(calls,['BEGIN','staff_create','ROLLBACK'])}finally{await app.close()}
 }
});

test('refuses bad input, customers and a missing service account',async()=>{
 const {app,calls,post}=await rig({logins:{}});
 try{
  for(const bad of [{role:'Owner'},{username:'Ahmed'},{username:'a@b.c'},{username:'ahmed.'},{password:'short'},{password:'x'.repeat(129)},{extra:1}]){
   const r=await post(base,{...body,...bad});assert.equal(r.statusCode,400,JSON.stringify(bad));assert.ok(!r.body.includes(bad.password??password));
  }
  assert.deepEqual(calls,[]);
 }finally{await app.close()}
 const customer=await rig({logins:{},accountType:'customer'});
 try{for(const [url,payload] of [[base,body],[base+'/'+target+'/password',{version:2,password,reason:'Synthetic'}]])assert.equal((await customer.post(url,payload)).json().code,'staff_required')}finally{await customer.app.close()}
 const off=await rig();
 try{
  for(const [url,payload] of [[base,body],[base+'/'+target+'/password',{version:2,password,reason:'Synthetic'}]]){const r=await off.post(url,payload);assert.equal(r.statusCode,503);assert.equal(r.json().code,'staff_login_unavailable')}
  assert.ok(!off.calls.includes('COMMIT'));
 }finally{await off.app.close()}
});

test('a reset is audited before the password changes',async()=>{
 const payload={version:2,password,reason:'Synthetic'};
 const ok=await rig({logins:{setPassword:async(...args)=>assert.deepEqual(args,['firebase-uid',password])}});
 try{
  const r=await ok.post(base+'/'+target+'/password',payload);assert.equal(r.statusCode,200,r.body);
  assert.deepEqual(r.json(),{id:target,version:3});assert.deepEqual(ok.calls,['BEGIN','staff_password_target','COMMIT','setPassword']);
 }finally{await ok.app.close()}
 const lost=await rig({logins:{},fail:{COMMIT:new Error('connection lost')}});
 try{assert.equal((await lost.post(base+'/'+target+'/password',payload)).statusCode,500);assert.ok(!lost.calls.includes('setPassword'))}finally{await lost.app.close()}
});

test('the password never reaches the log',async()=>{
 const {app,post}=await rig({logins:{create:async()=>{throw new Error('unexpected '+password)}}});
 const stream=app.log[Object.getOwnPropertySymbols(app.log).find(s=>s.description==='pino.stream')];
 const written=[],write=stream.write;stream.write=line=>{written.push(line);return true};
 try{const r=await post(base,body);assert.equal(r.statusCode,500);assert.ok(!r.body.includes(password))}finally{stream.write=write;await app.close()}
 assert.ok(written.join('').includes('request failed'));
 assert.ok(!written.join('').includes(password));
});

test('Firebase client sends the documented requests and maps refusals',async()=>{
 const account={project_id:'synthetic-project',client_email:'staff@synthetic-project.iam.gserviceaccount.com',private_key:generateKeyPairSync('rsa',{modulusLength:2048}).privateKey.export({type:'pkcs8',format:'pem'})};
 const sent=[];let answer=()=>Response.json({});
 const logins=firebaseAccounts(account,async(url,init)=>{
  if(String(url).includes('oauth2'))return Response.json({access_token:'synthetic-token',expires_in:3600});
  sent.push([String(url),JSON.parse(init.body),init.headers.authorization]);return answer();
 });
 const root='https://identitytoolkit.googleapis.com/v1/projects/synthetic-project/accounts';
 await logins.create('uid','ahmed.ops',password);await logins.setPassword('uid',password);await logins.remove('uid');
 assert.deepEqual(sent[0],[root,{localId:'uid',email:'ahmed.ops@staff.shehnat.invalid',emailVerified:true,password},'Bearer synthetic-token']);
 assert.equal(sent[1][0],root+':update');assert.match(sent[1][1].validSince,/^\d{10}$/);assert.equal(sent[1][1].password,password);
 assert.deepEqual(sent[2].slice(0,2),[root+':delete',{localId:'uid'}]);
 for(const [message,status,code] of [['EMAIL_EXISTS',409,'username_taken'],['WEAK_PASSWORD : Password should be at least 6 characters',422,'weak_password'],['PASSWORD_DOES_NOT_MEET_REQUIREMENTS : Missing',422,'weak_password'],['PERMISSION_DENIED',503,'staff_login_unavailable']]){
  answer=()=>Response.json({error:{message}},{status:400});
  await assert.rejects(logins.create('uid','ahmed.ops',password),e=>e.statusCode===status&&e.code===code);
 }
 answer=()=>{throw Error('network')};
 await assert.rejects(logins.remove('uid'),e=>e.code==='staff_login_unavailable');
});
