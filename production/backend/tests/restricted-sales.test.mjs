import test from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {buildApp} from '../dist/app.js';
import {assertRestrictedRuntime} from '../dist/db.js';
const url=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
test('BE-17 restricted HTTP: scoped reads, safe investor projection and concurrent receipt submission replay',{skip:!url||!process.env.DATABASE_URL},async()=>{
 const owner=new Pool({connectionString:process.env.DATABASE_URL});
 const runtime=new Pool({connectionString:url});
 const cfg={databaseUrl:url,issuer:'https://sales-ci.invalid/',audience:'ci',jwksUrl:'https://sales-ci.invalid/jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,runtime,async token=>({issuer:cfg.issuer,subject:token,email:token+'@example.invalid',emailVerified:true}));
 const call=(method,path,token,payload,key)=>app.inject({method,url:path,headers:{authorization:'Bearer '+token,...(key?{'idempotency-key':key}:{})},...(payload?{payload}:{})});
 try{
  await assertRestrictedRuntime(runtime);
  // database/validate.sh runs the actual two-session posting race first.
  const fixture=(await owner.query("SELECT s.id sale_id,s.shipment_id,s.created_by manager_id,s.confirmed_by finance_id,l.id listing_id,q.id request_id,q.evidence_version_id evidence_id,q.receiving_account_ref account_ref,(SELECT p.user_id FROM contributions c JOIN parties p ON p.id=c.party_id WHERE c.listing_id=l.id AND c.source='investor' ORDER BY c.id LIMIT 1) investor_id,(SELECT a.id FROM ledger_accounts a WHERE a.listing_id=l.id AND a.kind='escrow') escrow_id FROM shipment_sales s JOIN shipments sh ON sh.id=s.shipment_id JOIN listings l ON l.approved_version_id=sh.listing_version_id JOIN shipment_receipt_requests q ON q.sale_id=s.id WHERE s.invoice_reference='invoice-race' AND q.status='pending' ORDER BY s.created_at DESC LIMIT 1")).rows[0];
  assert.ok(fixture,'disposable race fixture required');
  const manager=crypto.randomUUID(),finance=crypto.randomUUID(),investor=crypto.randomUUID();
  for(const [id,token] of [[fixture.manager_id,manager],[fixture.finance_id,finance],[fixture.investor_id,investor]]) await owner.query('UPDATE users SET oidc_issuer=$1,oidc_subject=$2 WHERE id=$3',[cfg.issuer,token,id]);
  const shipment='/api/v1/shipments/'+fixture.shipment_id+'/sales';
  const receipt='/api/v1/sales/'+fixture.sale_id+'/receipts';
  const managerRead=await call('GET',shipment,manager);assert.equal(managerRead.statusCode,200,managerRead.body);
  assert.deepEqual(managerRead.json(),(await runtime.query('SELECT public.sale_read($1,$2) result',[fixture.manager_id,fixture.shipment_id])).rows[0].result);
  assert.equal(managerRead.json().sale.receivedCents,'40000');
  assert.equal((await call('GET',shipment,investor)).statusCode,403);
  assert.equal((await call('GET',receipt,investor)).statusCode,403);
  assert.equal((await call('POST','/api/v1/staff/receipts/'+fixture.request_id+'/decision',manager,{version:1,action:'confirm',reason:'Denied'})).statusCode,403);
  const progress=await call('GET','/api/v1/listings/'+fixture.listing_id+'/progress',investor);
  assert.equal(progress.statusCode,200,progress.body);
  assert.equal(progress.json().shipments[0].collection.receivedCents,'40000');
  assert.equal(progress.json().shipments[0].collection.collectionStatus,'partially_paid');
  assert.doesNotMatch(progress.body,/race-one|race-two|evidenceVersionId|storageKey|receiving_account_ref/);
  const summary='/api/v1/staff/listings/'+fixture.listing_id+'/sales-summary';
  const financeRead=await call('GET',summary,finance);
  assert.equal(financeRead.statusCode,200,financeRead.body);
  assert.deepEqual(financeRead.json(),(await runtime.query('SELECT public.sale_listing_reconciliation($1,$2) result',[fixture.finance_id,fixture.listing_id])).rows[0].result);
  assert.equal(financeRead.json().reconciliationStatus,'matched');
  assert.equal(financeRead.json().settlementAuthorized,false);
  assert.equal((await call('GET',summary,investor)).statusCode,403);
  assert.equal(financeRead.json().preconditionsSatisfied,false);
  assert.ok(financeRead.json().blockers.includes('shipment_or_collection_open'));
  const perShipment=await call('GET','/api/v1/staff/shipments/'+fixture.shipment_id+'/reconciliation',finance);
  assert.equal(perShipment.statusCode,200,perShipment.body);
  assert.deepEqual(perShipment.json(),(await runtime.query('SELECT public.sale_shipment_reconciliation($1,$2) result',[fixture.finance_id,fixture.shipment_id])).rows[0].result);
  assert.equal(perShipment.json().shipment.shipmentId,fixture.shipment_id);
  assert.equal(perShipment.json().receivedShipmentSaleCents,'40000');
  const accounts=await call('GET','/api/v1/staff/sale-receiving-accounts',finance);
  assert.equal(accounts.statusCode,200,accounts.body);assert.ok(accounts.json().items.some(x=>x.accountRef===fixture.account_ref));
  assert.equal((await call('GET','/api/v1/staff/sale-receiving-accounts',investor)).statusCode,403);
  const shortfalls=await call('GET','/api/v1/sales/'+fixture.sale_id+'/shortfalls',finance);
  assert.equal(shortfalls.statusCode,200,shortfalls.body);assert.deepEqual(shortfalls.json().items,[]);
  const financeReceipts=await call('GET',receipt,finance);
  assert.equal(financeReceipts.statusCode,200,financeReceipts.body);
  assert.deepEqual(financeReceipts.json(),(await runtime.query('SELECT public.sale_receipt_list($1,$2,$3) result',[fixture.finance_id,fixture.sale_id,0])).rows[0].result);
  assert.ok(financeReceipts.json().items.some(x=>x.receiving_account_ref===fixture.account_ref&&x.evidence_version_id===fixture.evidence_id&&x.payer_name==='Synthetic buyer'));


  const exceptions='/api/v1/staff/sales/'+fixture.sale_id+'/payment-exceptions';
  const exceptionRead=await call('GET',exceptions,finance);
  assert.equal(exceptionRead.statusCode,200,exceptionRead.body);
  assert.deepEqual(exceptionRead.json(),(await runtime.query('SELECT public.sale_payment_exception_list($1,$2,$3) result',[fixture.finance_id,fixture.sale_id,0])).rows[0].result);
  assert.equal(exceptionRead.json().items.length,1);
  assert.equal(exceptionRead.json().items[0].excess_cents,'15000');
  assert.equal(exceptionRead.json().items[0].independently_verified,true);
  assert.equal(exceptionRead.json().items[0].reconciliation_status,'open');
  assert.equal((await call('GET',exceptions,investor)).statusCode,403);
  assert.equal((await call('POST','/api/v1/staff/receipts/'+fixture.request_id+'/decision',finance,{version:1,action:'reject',reason:'Attempt to discard verified credit'})).statusCode,422);
  assert.ok(financeRead.json().blockers.includes('payment_reconciliation_open'));
  const before=(await owner.query('SELECT balance_cents::text balance FROM ledger_balances WHERE account_id=$1',[fixture.escrow_id])).rows[0].balance;
  const payload={amountCents:'1000',receivedAt:new Date(Date.now()-1000).toISOString(),receivingAccountRef:fixture.account_ref,externalReference:'http-idempotency',payerName:'Synthetic buyer',documentVersionId:fixture.evidence_id};
  const [a,b]=await Promise.all([call('POST',receipt,manager,payload,'http-replay'),call('POST',receipt,manager,payload,'http-replay')]);
  assert.deepEqual([a.statusCode,b.statusCode].sort(),[200,201],[a.body,b.body].join('\n'));
  assert.equal(a.json().id,b.json().id);
  assert.equal((await call('POST',receipt,manager,{...payload,amountCents:'1001'},'http-replay')).statusCode,409);
  assert.equal((await owner.query('SELECT balance_cents::text balance FROM ledger_balances WHERE account_id=$1',[fixture.escrow_id])).rows[0].balance,before);
  for(const table of ['shipment_sales','shipment_sale_receipts','shipment_receipt_requests','shipment_sale_shortfalls','sale_external_payment_registry','external_incoming_payment_claims','sale_payment_exceptions','sale_payment_exception_verifications']){
   const p=(await runtime.query("SELECT has_table_privilege(current_user,$1,'INSERT,UPDATE,DELETE,TRUNCATE') allowed",['public.'+table])).rows[0];
   assert.equal(p.allowed,false,table);
  }
 }finally{await app.close();await runtime.end();await owner.end();}
});
