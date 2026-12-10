import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';
const id='01900000-0000-7000-8000-000000000001';
const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
const url='/api/v1/staff/approvals/'+id+'/reviewers';
test('reviewer picker binds actor and request, denies customer and suspended accounts',async()=>{
 let actor={id,account_type:'staff',permissions:['application.review']};let calls=0;let deny=false;
 const pool={query:async(sql,args)=>{if(sql.includes('staff_eligible_reviewers')){calls++;assert.deepEqual(args,[id,id]);if(deny)throw Object.assign(new Error('denied'),{code:'42501'});return {rows:[{result:{items:[{id,email:'reviewer@example.invalid'}],hasMore:false}}]}}return {rowCount:actor?1:0,rows:actor?[actor]:[]}}};
 const app=await buildApp(config,pool,async()=>({issuer:config.issuer,subject:'staff',emailVerified:true}));
 const inject=()=>app.inject({url,headers:{authorization:'Bearer test'}});
 try{assert.equal((await app.inject(url)).statusCode,401);let r=await inject();assert.equal(r.statusCode,200);assert.equal(r.headers['cache-control'],'no-store');assert.equal(r.json().items[0].id,id);
 deny=true;assert.equal((await inject()).statusCode,403);actor={id,account_type:'customer',permissions:['application.review']};assert.equal((await inject()).statusCode,403);actor=null;assert.equal((await inject()).statusCode,403);assert.equal(calls,2)}finally{await app.close()}
});
