import {test} from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';

const id='00000000-0000-7000-8000-000000000001',entity='00000000-0000-7000-8000-000000000002';
const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
async function withApp({type='staff',fail}={},run){
 const calls=[];
 const pool={async query(sql,args){
  if(sql.includes('FROM users u'))return {rowCount:1,rows:[{id,account_type:type,party_id:null,permissions:[]}]};
  if(sql.includes('staff_record_export')){calls.push(args);if(fail)throw Object.assign(Error('refused'),{code:fail});return {rows:[{result:{exportId:entity,exportedAt:'2027-01-02T00:00:00+00:00'}}]};}
  throw Error('unexpected query');
 }};
 const app=await buildApp(config,pool,async()=>({issuer:config.issuer,subject:'staff',emailVerified:true}));
 const post=payload=>app.inject({method:'POST',url:'/api/v1/staff/exports',headers:{authorization:'Bearer test'},payload});
 try{await run(post,calls);}finally{await app.close();}
}
const body={report:'investor-statement',format:'pdf',rows:12};

test('records who exported what, and about whom',()=>withApp({},async(post,calls)=>{
 const r=await post({...body,entityId:entity});
 assert.equal(r.statusCode,201);assert.equal(r.headers['cache-control'],'no-store');
 assert.deepEqual(r.json(),{exportId:entity,exportedAt:'2027-01-02T00:00:00+00:00'});
 assert.equal((await post(body)).statusCode,201);
 assert.deepEqual(calls,[[id,'investor-statement','pdf',12,entity],[id,'investor-statement','pdf',12,null]]);
}));
test('refuses anything but a known shape before the database',()=>withApp({},async(post,calls)=>{
 for(const bad of [{...body,format:'csv'},{...body,report:'Free text'},{...body,rows:-1},{...body,rows:10001},{...body,entityId:'x'},{report:'investors',format:'pdf'}])assert.equal((await post(bad)).statusCode,400);
 assert.equal(calls.length,0);
}));
test('customers and refused staff get no export record',async()=>{
 await withApp({type:'customer'},async(post,calls)=>{assert.equal((await post(body)).statusCode,403);assert.equal(calls.length,0);});
 await withApp({fail:'42501'},async post=>assert.equal((await post(body)).statusCode,403));
 await withApp({fail:'22023'},async post=>assert.equal((await post(body)).statusCode,400));
});
