import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';
const id='01900000-0000-7000-8000-000000000001';
const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
test('approval history is authenticated and database authorization is authoritative',async()=>{
 let deny=false,called=0;
 const pool={query:async(sql,args)=>{if(sql.includes('staff_approval_history')){called++;assert.deepEqual(args,[id,id]);if(deny)throw Object.assign(new Error('denied'),{code:'42501'});return {rows:[{result:{items:[],hasMore:false,status:'rejected',version:2}}]}}return {rowCount:1,rows:[{id,account_type:'staff',permissions:['application.review']}]}}};
 const app=await buildApp(config,pool,async()=>({issuer:config.issuer,subject:'staff',emailVerified:true}));
 const url='/api/v1/staff/approvals/'+id+'/history';
 try{assert.equal((await app.inject(url)).statusCode,401);const r=await app.inject({url,headers:{authorization:'Bearer test'}});assert.equal(r.statusCode,200);assert.equal(r.headers['cache-control'],'no-store');deny=true;assert.equal((await app.inject({url,headers:{authorization:'Bearer test'}})).statusCode,403);assert.equal(called,2)}finally{await app.close()}
});
