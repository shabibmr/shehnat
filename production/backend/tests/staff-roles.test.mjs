import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';

const id='01900000-0000-7000-8000-000000000001',target='01900000-0000-7000-8000-000000000002';
const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
const base='/api/v1/staff/roles';
const item={id:target,code:'custom_x',name:'Junior Reviewer',system:false,active:true,version:2,permissions:['application.review'],holders:1,canEdit:true,canAssign:true};
const create={name:'Junior Reviewer',permissions:['application.review'],reason:'Synthetic'};
const edit={...create,version:2,active:true};

async function rig({result={items:[item]},error,accountType='staff'}={}){
 const calls=[];
 const run=async(sql,args)=>{
  if(sql.includes('FROM users u'))return {rowCount:1,rows:[{id,account_type:accountType,party_id:null,permissions:[]}]};
  if(!sql.includes('staff_role_'))return {rows:[]};
  calls.push(args);if(error)throw error;
  return {rowCount:1,rows:[{result}]};
 };
 const pool={query:run,connect:async()=>({query:run,release(){}})};
 const app=await buildApp(config,pool,async()=>({issuer:config.issuer,subject:'owner',emailVerified:true}));
 const send=(method,url,payload)=>app.inject({method,url,headers:{authorization:'Bearer synthetic'},payload});
 return {app,calls,send};
}

test('lists, creates and edits roles through the access-checked functions',async()=>{
 for(const [method,url,payload,result,status,args] of [
  ['GET',base,undefined,{items:[{...item,secret:'x'}]},200,[id]],
  ['POST',base,create,{id:target,version:1},201,[id,null,null,'Junior Reviewer',['application.review'],true,'Synthetic']],
  ['PATCH',base+'/'+target,edit,{id:target,version:3},200,[id,target,2,'Junior Reviewer',['application.review'],true,'Synthetic']],
 ]){
  const {app,calls,send}=await rig({result});
  try{
   const r=await send(method,url,payload);
   assert.equal(r.statusCode,status,r.body);assert.equal(r.headers['cache-control'],'no-store');
   assert.deepEqual(calls,[args]);
   assert.deepEqual(r.json(),method==='GET'?{items:[item]}:result);
  }finally{await app.close()}
 }
});

test('database refusals keep their meaning',async()=>{
 for(const [code,message,status,name] of [['42501','owner required',403,'forbidden'],['22023','invalid role',400,'invalid_request'],['40001','stale role version',409,'stale_version'],['23505','role_name_taken',409,'role_name_taken'],['23514','role_in_use',422,'role_in_use'],['23514','pending_assignments',422,'role_has_pending_reviews'],['23514','manage_staff_conflict',422,'manage_staff_conflict']]){
  const {app,send}=await rig({error:Object.assign(Error(message),{code})});
  try{const r=await send('PATCH',base+'/'+target,edit);assert.equal(r.statusCode,status,r.body);assert.equal(r.json().code,name)}finally{await app.close()}
 }
});

test('refuses ticks that cannot be given, bad input and customers before the database',async()=>{
 const {app,calls,send}=await rig();
 try{
  for(const bad of [{permissions:['staff.view']},{permissions:['settings.manage']},{permissions:[]},{permissions:['bank.verify','bank.verify']},{name:''},{name:'x'.repeat(101)},{reason:''},{code:'owner'}]){
   assert.equal((await send('POST',base,{...create,...bad})).statusCode,400,JSON.stringify(bad));
  }
  assert.deepEqual(calls,[]);
 }finally{await app.close()}
 const customer=await rig({accountType:'customer'});
 try{for(const [method,url,payload] of [['GET',base],['POST',base,create],['PATCH',base+'/'+target,edit]])assert.equal((await customer.send(method,url,payload)).json().code,'staff_required')}finally{await customer.app.close()}
});

test('an inconsistent role projection is refused',async()=>{
 for(const result of [{items:[{...item,permissions:['a','a']}]},{items:[{...item,holders:-1}]},{items:[{...item,canEdit:undefined}]},{items:null}]){
  const {app,send}=await rig({result});
  try{const r=await send('GET',base);assert.equal(r.statusCode,503,r.body);assert.equal(r.json().code,'staff_projection_unavailable')}finally{await app.close()}
 }
});
