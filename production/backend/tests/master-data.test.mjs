import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';
const cfg={databaseUrl:'',issuer:'https://master-ci.invalid/',audience:'ci',jwksUrl:'https://master-ci.invalid/jwks',port:8080,swagger:false};
test('master read authorization, pagination and no-store',async()=>{
 const id='01900000-0000-7000-8000-000000000001';let calls=0;let denied=false;
 const pool={query:async(sql,args)=>{if(sql.includes('master_read')){calls++;assert.deepEqual(args,[id,'prohibited-goods',100]);if(denied)throw Object.assign(new Error('denied'),{code:'42501'});return {rows:[{result:{items:[],hasMore:false}}]}}return {rowCount:1,rows:[{id,account_type:'staff',permissions:['settings.manage']}]}}};
 const app=await buildApp(cfg,pool,async()=>({issuer:cfg.issuer,subject:'test',emailVerified:true}));
 const url='/api/v1/staff/master-data/prohibited-goods?offset=100';const headers={authorization:'Bearer test'};
 try{assert.equal((await app.inject(url)).statusCode,401);const r=await app.inject({url,headers});assert.equal(r.statusCode,200);assert.equal(r.headers['cache-control'],'no-store');denied=true;assert.equal((await app.inject({url,headers})).statusCode,403);assert.equal(calls,2)}finally{await app.close()}
});
