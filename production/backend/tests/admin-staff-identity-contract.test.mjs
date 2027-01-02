import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';
const id='01900000-0000-7000-8000-000000000001';
const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
test('staff identity is actor-bound and directory delegates current owner check to SQL',async()=>{
 let role='staff',owner=true;const identity={id,email:'staff@example.invalid',username:null,displayName:null,roles:['owner'],roleNames:['owner']};
 const pool={query:async(sql,args)=>{
  if(sql.includes('FROM users u'))return {rowCount:1,rows:[{id,account_type:role,party_id:null,permissions:[]}]};
  assert.equal(args[0],id);
  if(sql.includes('staff_self_identity'))return {rowCount:1,rows:[{result:{...identity,password_hash:'hidden'}}]};
  assert.match(sql,/owner_staff_directory/);
  if(!owner)throw Object.assign(Error('denied'),{code:'42501'});
  return {rowCount:1,rows:[{result:{items:[],hasMore:false,nextCursor:null}}]};
 }};
 const app=await buildApp(config,pool,async()=>({issuer:config.issuer,subject:'test',emailVerified:true}));
 const headers={authorization:'Bearer test'};
 try{
  let res=await app.inject({url:'/api/v1/staff/identity',headers});assert.equal(res.statusCode,200,res.body);assert.deepEqual(res.json(),identity);assert.equal(res.headers['cache-control'],'no-store');
  res=await app.inject({url:'/api/v1/staff/directory',headers});assert.equal(res.statusCode,200,res.body);
  owner=false;assert.equal((await app.inject({url:'/api/v1/staff/directory',headers})).statusCode,403);
  role='customer';assert.equal((await app.inject({url:'/api/v1/staff/identity',headers})).statusCode,403);
  assert.equal((await app.inject('/api/v1/staff/identity')).statusCode,401);
 }finally{await app.close();}
});
