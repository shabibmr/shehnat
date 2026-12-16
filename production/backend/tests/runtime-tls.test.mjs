import test from 'node:test';
import assert from 'node:assert/strict';
import {assertVerifiedDatabaseUrl,assertVerifiedRuntimeConnection,makePool} from '../dist/db.js';
const base='postgresql://shehnat_api.project:synthetic@pooler.example.invalid:5432/postgres';
test('verified database URL requires exactly verify-full and no overrides',async()=>{
 assert.doesNotThrow(()=>assertVerifiedDatabaseUrl(base+'?sslmode=verify-full',{}));
 for(const suffix of ['', '?sslmode=require','?sslmode=disable','?sslmode=verify-ca','?sslmode=verify-full&sslmode=disable','?sslmode=verify-full&sslcert=x','?sslmode=verify-full&sslrootcert=x','?sslmode=verify-full&host=other','?sslmode=verify-full&uselibpqcompat=true']){
  assert.throws(()=>assertVerifiedDatabaseUrl(base+suffix,{}),/TLS requires|Unsupported/);
 }
 assert.throws(()=>assertVerifiedDatabaseUrl(base+'?sslmode=verify-full',{NODE_TLS_REJECT_UNAUTHORIZED:'0'}),/cannot be disabled/);
 assert.throws(()=>assertVerifiedDatabaseUrl('invalid',{}),/Invalid database URL/);
 const pool=makePool(base+'?sslmode=verify-full',true);
 try {
  assert.equal(pool.options.ssl.rejectUnauthorized,true);
  assert.equal(new URL(pool.options.connectionString).searchParams.has('sslmode'),false);
 } finally {await pool.end();}
});
test('runtime connection requires authorized TLS and direct restricted role',async()=>{
 const secure={encrypted:true,authorized:true,getProtocol:()=> 'TLSv1.3'};
 const identity={role:'shehnat_api',direct:true};
 let released=0;
 const pool=(stream,row=identity)=>({connect:async()=>({connection:{stream},query:async()=>({rows:[row]}),release:()=>{released++}})});
 assert.deepEqual(await assertVerifiedRuntimeConnection(pool(secure)),{role:'shehnat_api',tls:'TLSv1.3'});
 for(const stream of [undefined,{...secure,encrypted:false},{...secure,authorized:false},{...secure,getProtocol:()=> 'TLSv1.1'}]){
  await assert.rejects(assertVerifiedRuntimeConnection(pool(stream)),/Verified database TLS/);
 }
 for(const row of [{role:'postgres',direct:true},{role:'shehnat_api',direct:false}]){
  await assert.rejects(assertVerifiedRuntimeConnection(pool(secure,row)),/Unexpected staging database runtime role/);
 }
 assert.equal(released,7);
});
