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

test('runtime guard preserves the union of configuration and shipment evidence protected relations',async()=>{
 let sql='';
 await assertRestrictedRuntime({query:async statement=>{sql=statement;return {rows:[safe]}}});
 for(const relation of ['withdrawal_payout_history','configuration_rule_proposals','configuration_rule_reviews','configuration_template_draft_receipts','configuration_template_publications','shipment_step_evidence_uploads','shipment_expense_evidence_uploads'])assert.ok(sql.includes("'"+relation+"'"),'missing runtime protected relation '+relation);
 assert.match(sql,/has_table_privilege\(r\.oid,p\.oid,'INSERT,UPDATE,DELETE,TRUNCATE'\)/);
 assert.match(sql,/has_any_column_privilege\(r\.oid,p\.oid,'INSERT,UPDATE'\)/);
});
