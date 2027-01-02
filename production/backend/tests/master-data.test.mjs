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
test('product save passes editable fields only and maps database errors',async()=>{
 const id='01900000-0000-7000-8000-000000000001';let failure;let seen;
 const query=async(sql,args)=>{if(sql.includes('product_save')){seen=args;throw failure}if(sql==='BEGIN ISOLATION LEVEL READ COMMITTED'||sql==='ROLLBACK')return {};return {rowCount:1,rows:[{id,account_type:'staff',permissions:['settings.manage']}]}};
 const pool={query,connect:async()=>({query,release(){}})};
 const app=await buildApp(cfg,pool,async()=>({issuer:cfg.issuer,subject:'test',emailVerified:true}));
 const request=payload=>app.inject({method:'POST',url:'/api/v1/staff/master-data/products',headers:{authorization:'Bearer test'},payload});
 const valid={code:'rice',name:'Rice',categoryId:id,unit:'bag',active:true,reason:'Test'};
 try{
  for(const [code,message,status,error] of [['23514','invalid_category',422,'invalid_category'],['23514','active_children',422,'active_children'],['23505','',409,'duplicate_master'],['40001','',409,'stale_version'],['22023','',400,'invalid_request']]){
   failure=Object.assign(new Error(message),{code});const r=await request(valid);assert.equal(r.statusCode,status,r.body);assert.equal(r.json().code,error);
  }
  assert.deepEqual(seen,[id,null,null,JSON.stringify({code:'rice',name:'Rice',categoryId:id,unit:'bag',active:true}),'Test']);
  for(const bad of [{netWeightKg:'0'},{netWeightKg:'1.2345'},{hsCode:'12'},{certificates:['']}])assert.equal((await request({...valid,...bad})).statusCode,400,JSON.stringify(bad));
 }finally{await app.close()}
});
test('unit save passes its fields and maps database errors',async()=>{
 const id='01900000-0000-7000-8000-000000000001';let failure;let seen;
 const query=async(sql,args)=>{if(sql.includes('unit_save')){seen=args;throw failure}if(sql==='BEGIN ISOLATION LEVEL READ COMMITTED'||sql==='ROLLBACK')return {};return {rowCount:1,rows:[{id,account_type:'staff',permissions:['settings.manage']}]}};
 const pool={query,connect:async()=>({query,release(){}})};
 const app=await buildApp(cfg,pool,async()=>({issuer:cfg.issuer,subject:'test',emailVerified:true}));
 const request=payload=>app.inject({method:'POST',url:'/api/v1/staff/master-data/units',headers:{authorization:'Bearer test'},payload});
 const valid={code:'bag',name:'Bag',active:true,reason:'Test'};
 try{
  for(const [code,status,error] of [['23505',409,'duplicate_master'],['40001',409,'stale_version'],['22023',400,'invalid_request']]){
   failure=Object.assign(new Error(''),{code});const r=await request(valid);assert.equal(r.statusCode,status,r.body);assert.equal(r.json().code,error);
  }
  assert.deepEqual(seen,[id,null,null,'bag','Bag',true,'Test']);
  for(const bad of [{code:'Bag'},{name:''},{name:'x'.repeat(41)}])assert.equal((await request({...valid,...bad})).statusCode,400,JSON.stringify(bad));
 }finally{await app.close()}
});
test('port save passes its fields and maps database errors',async()=>{
 const id='01900000-0000-7000-8000-000000000001';let failure;let seen;
 const query=async(sql,args)=>{if(sql.includes('port_save')){seen=args;throw failure}if(sql==='BEGIN ISOLATION LEVEL READ COMMITTED'||sql==='ROLLBACK')return {};return {rowCount:1,rows:[{id,account_type:'staff',permissions:['settings.manage']}]}};
 const pool={query,connect:async()=>({query,release(){}})};
 const app=await buildApp(cfg,pool,async()=>({issuer:cfg.issuer,subject:'test',emailVerified:true}));
 const request=payload=>app.inject({method:'POST',url:'/api/v1/staff/master-data/ports',headers:{authorization:'Bearer test'},payload});
 const valid={code:'INMUN',name:'Mundra',countryId:id,active:true,reason:'Test'};
 try{
  for(const [code,message,status,error] of [['23514','port_country_mismatch',422,'port_country_mismatch'],['23505','',409,'duplicate_master']]){
   failure=Object.assign(new Error(message),{code});const r=await request(valid);assert.equal(r.statusCode,status,r.body);assert.equal(r.json().code,error);
  }
  assert.deepEqual(seen,[id,null,null,'INMUN','Mundra',id,true,'Test']);
  for(const bad of [{code:'inmun'},{code:'INMU'},{name:''}])assert.equal((await request({...valid,...bad})).statusCode,400,JSON.stringify(bad));
 }finally{await app.close()}
});
test('country and currency saves pass their fields and map database errors',async()=>{
 const id='01900000-0000-7000-8000-000000000001';let failure;let seen;
 const query=async(sql,args)=>{if(/(country|currency)_save/.test(sql)){seen=args;throw failure}if(sql==='BEGIN ISOLATION LEVEL READ COMMITTED'||sql==='ROLLBACK')return {};return {rowCount:1,rows:[{id,account_type:'staff',permissions:['settings.manage']}]}};
 const pool={query,connect:async()=>({query,release(){}})};
 const app=await buildApp(cfg,pool,async()=>({issuer:cfg.issuer,subject:'test',emailVerified:true}));
 const request=(kind,payload)=>app.inject({method:'POST',url:'/api/v1/staff/master-data/'+kind,headers:{authorization:'Bearer test'},payload});
 const country={iso2:'AE',iso3:'ARE',name:'United Arab Emirates',phoneCode:'+971',active:true,reason:'Test'};
 const currency={code:'USD',name:'US Dollar',minorUnits:2,active:true,reason:'Test'};
 try{
  failure=Object.assign(new Error(''),{code:'23505'});
  assert.equal((await request('countries',country)).json().code,'duplicate_master');
  assert.deepEqual(seen,[id,null,null,'AE','ARE','United Arab Emirates','+971',true,'Test']);
  failure=Object.assign(new Error('usd_required'),{code:'23514'});
  const r=await request('currencies',currency);assert.equal(r.statusCode,422,r.body);assert.equal(r.json().code,'usd_required');
  assert.deepEqual(seen,[id,null,null,'USD','US Dollar',null,2,true,'Test']);
  for(const bad of [{iso2:'ae'},{iso3:'AE'},{phoneCode:'971'}])assert.equal((await request('countries',{...country,...bad})).statusCode,400,JSON.stringify(bad));
  for(const bad of [{code:'usd'},{minorUnits:5},{symbol:'x'.repeat(9)}])assert.equal((await request('currencies',{...currency,...bad})).statusCode,400,JSON.stringify(bad));
 }finally{await app.close()}
});
