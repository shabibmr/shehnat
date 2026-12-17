import test from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {readInvestorShipmentQuantities} from '../dist/investor-shipment-quantities.js';
const id=n=>'00000000-0000-4000-8000-'+String(n).padStart(12,'0');
const actor=id(1),listing=id(2),version=id(3);
const auth={listingId:listing,listingVersionId:version,expectedCostCents:'12000001'};
const row={listingVersionId:version,dealAmountCents:'12000001',shipments:[
 {number:1,items:[{quantity:'999999999999.123456',unit:'kg',private:'hidden'},{quantity:'2.000000',unit:'container'}]},
 {number:2,items:[]}]};
function fake(access={rows:[{result:auth}]},data={rows:[row]}){
 const calls=[];
 const query=async(sql,args)=>{
  calls.push({sql,args});
  if(/^(BEGIN |COMMIT$|ROLLBACK$)/.test(sql))return {rows:[]};
  if(sql.includes('investor_listing_progress')||sql.includes('investor_holding_progress')){
   if(access instanceof Error)throw access;return access;
  }
  return data;
 };
 return {pool:{connect:async()=>({query,release(){}})},calls};
}
test('quantity reader authorizes current revision before reading exact amounts and mixed units',async()=>{
 const {pool,calls}=fake();
 const out=await readInvestorShipmentQuantities(pool,actor,listing);
 assert.deepEqual(out,{listingId:listing,listingVersionId:version,currency:'USD',dealAmountCents:'12000001',shipments:[
  {number:1,items:[{quantity:'999999999999.123456',unit:'kg'},{quantity:'2.000000',unit:'container'}]},
  {number:2,items:[]}]});
 assert.equal(calls[0].sql,'BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
 assert.match(calls[1].sql,/investor_listing_progress/);
 assert.deepEqual(calls[1].args,[actor,listing]);
 assert.deepEqual(calls[2].args,[listing,null]);
 assert.match(calls[2].sql,/i.quantity::text/);
 assert.match(calls[2].sql,/v.id=coalesce\(\$2::uuid,l.approved_version_id\)/);
 assert.doesNotMatch(calls[2].sql,/description|listing_parties|SELECT \*/i);
 assert.equal(calls[3].sql,'COMMIT');
});
test('historical quantity reader binds the owned version, never current terms',async()=>{
 const {pool,calls}=fake();
 await readInvestorShipmentQuantities(pool,actor,listing,version);
 assert.match(calls[1].sql,/investor_holding_progress/);
 assert.deepEqual(calls[1].args,[actor,listing,version]);
 assert.deepEqual(calls[2].args,[listing,version]);
 const wrong=fake({rows:[{result:{...auth,listingVersionId:id(9)}}]});
 await assert.rejects(readInvestorShipmentQuantities(wrong.pool,actor,listing,version),/invalid investor shipment quantity/);
 assert.equal(wrong.calls.length,3);
 assert.equal(wrong.calls[2].sql,'ROLLBACK');
});
test('denied actors and missing listings never read item data',async()=>{
 for(const [access,status] of [[Object.assign(new Error('denied'),{code:'42501'}),403],[Object.assign(new Error('missing'),{code:'P0002'}),404],[{rows:[]},404]]){
  const {pool,calls}=fake(access);
  await assert.rejects(readInvestorShipmentQuantities(pool,actor,listing),e=>e.statusCode===status);
  assert.equal(calls.length,3);assert.equal(calls[2].sql,'ROLLBACK');
 }
});
test('invalid persisted quantities and mismatched deal cost fail closed',async()=>{
 for(const quantity of [1,'0','0.000000','-1','1e3','1.1234567','1000000000000.000001']){
  const {pool}=fake(undefined,{rows:[{...row,shipments:[{number:1,items:[{quantity,unit:'kg'}]}]}]});
  await assert.rejects(readInvestorShipmentQuantities(pool,actor,listing),/invalid investor shipment quantity/);
 }
 const {pool}=fake(undefined,{rows:[{...row,dealAmountCents:'12000002'}]});
 await assert.rejects(readInvestorShipmentQuantities(pool,actor,listing),/invalid investor shipment quantity/);
});
test('restricted database login has existing read privilege and rejects unrecognized actor before quantity read',{skip:!process.env.RESTRICTED_ONBOARDING_DATABASE_URL},async()=>{
 const pool=new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL});
 try{
  const acl=(await pool.query("SELECT has_table_privilege(current_user,'public.shipment_items','SELECT') AS readable,has_table_privilege(current_user,'public.shipment_items','INSERT,UPDATE,DELETE') AS writable")).rows[0];
  assert.equal(acl.readable,true);assert.equal(acl.writable,false);
  await assert.rejects(readInvestorShipmentQuantities(pool,crypto.randomUUID(),crypto.randomUUID()),e=>e.statusCode===403);
  await assert.rejects(readInvestorShipmentQuantities(pool,crypto.randomUUID(),crypto.randomUUID(),crypto.randomUUID()),e=>e.statusCode===403);
 }finally{await pool.end();}
});
