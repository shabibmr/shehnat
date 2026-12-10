import test from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {assertRestrictedRuntime} from '../dist/db.js';
const safe={direct_identity:true,safe_attributes:true,not_database_owner:true,not_schema_owner:true,not_object_owner:true,no_raw_posting:true,no_direct_financial_writes:true};
test('runtime guard rejects every unsafe privilege category',async()=>{
 await assertRestrictedRuntime({query:async()=>({rows:[safe]})});
 for(const k of Object.keys(safe))await assert.rejects(assertRestrictedRuntime({query:async()=>({rows:[{...safe,[k]:false}]})}),new RegExp(k));
 await assert.rejects(assertRestrictedRuntime({query:async()=>({rows:[]})}),/Unsafe database runtime identity/);
});
test('runtime guard rejects disposable migration-owner connection',{skip:!process.env.DATABASE_URL},async()=>{
 const pool=new Pool({connectionString:process.env.DATABASE_URL});
 try{await assert.rejects(assertRestrictedRuntime(pool),/Unsafe database runtime identity/)}finally{await pool.end()}
});
