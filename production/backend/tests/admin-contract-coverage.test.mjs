import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';

// ADM-010 operation identity is HTTP METHOD + normalized OpenAPI path, not
// a path alone, a schema object, a frontend wrapper, or an error status.
// Keep staff coverage distinct from common and shared Admin-consumed routes.
const staffContractedBaseline = new Set([
  "GET /api/v1/staff/approvals",
  "GET /api/v1/staff/approvals/{id}/history",
  "GET /api/v1/staff/approvals/{id}/reviewers",
  "GET /api/v1/staff/kyc/{id}",
  "GET /api/v1/staff/kyc/{id}/documents/{documentId}",
  "GET /api/v1/staff/listing-reviews/{id}",
  "GET /api/v1/staff/listing-reviews/{id}/documents/{documentId}",
  "GET /api/v1/staff/listing-reviews/{id}/shareholder",
  "GET /api/v1/staff/listings",
  "GET /api/v1/staff/listings/{id}/waiver-assessment",
  "GET /api/v1/staff/manager-applications/{id}",
  "GET /api/v1/staff/manager-applications/{id}/documents/{documentId}",
  "GET /api/v1/staff/master-data/{kind}",
  "GET /api/v1/staff/registrations/rejected",
  "GET /api/v1/staff/shareholder-candidates",
  "GET /api/v1/staff/shareholders",
  "GET /api/v1/staff/treasury/overdue",
  "GET /api/v1/staff/treasury/requests",
  "GET /api/v1/staff/treasury/requests/{id}",
  "GET /api/v1/staff/withdrawals",
  "PATCH /api/v1/staff/settings/manager-default-exposure",
  "PATCH /api/v1/staff/shareholders/{id}",
  "POST /api/v1/staff/approvals/{id}/actions",
  "POST /api/v1/staff/expenses/{id}/decision",
  "POST /api/v1/staff/kyc/{id}/checks",
  "POST /api/v1/staff/kyc/{id}/decision",
  "POST /api/v1/staff/listing-reviews/{id}/assessment",
  "POST /api/v1/staff/listing-reviews/{id}/decision",
  "POST /api/v1/staff/listing-reviews/{id}/shareholder",
  "POST /api/v1/staff/listing-reviews/{id}/terms-offer",
  "POST /api/v1/staff/manager-applications/{id}/decision",
  "POST /api/v1/staff/master-data/country-restrictions",
  "POST /api/v1/staff/master-data/country-restrictions/{id}/revoke",
  "POST /api/v1/staff/master-data/prohibited-goods",
  "POST /api/v1/staff/master-data/{kind}/categories",
  "POST /api/v1/staff/registrations/{id}/reopen",
  "POST /api/v1/staff/shareholders/{id}",
  "POST /api/v1/staff/treasury/requests",
  "POST /api/v1/staff/treasury/requests/{id}/cancel",
  "POST /api/v1/staff/treasury/requests/{id}/decision",
  "POST /api/v1/staff/treasury/requests/{id}/execute",
  "POST /api/v1/staff/withdrawals/{id}/decision"
]);
const staffOutstanding = new Set([
  "GET /api/v1/staff/listings/{id}",
  "GET /api/v1/staff/listings/{id}/funding-reconciliation",
  "GET /api/v1/staff/listings/{id}/sales-summary",
  "GET /api/v1/staff/overrun/capabilities",
  "GET /api/v1/staff/overrun/commands",
  "GET /api/v1/staff/overrun/discovery",
  "GET /api/v1/staff/proceeds-utilizations/{id}/evidence-context",
  "GET /api/v1/staff/sale-receiving-accounts",
  "GET /api/v1/staff/sales/command-access",
  "GET /api/v1/staff/sales/commands",
  "GET /api/v1/staff/sales/{id}/payment-exceptions",
  "GET /api/v1/staff/sales/{id}/receiving-accounts",
  "GET /api/v1/staff/settings",
  "GET /api/v1/staff/shipments/{id}/reconciliation",
  "POST /api/v1/staff/expenses/{id}/overrun-requests",
  "POST /api/v1/staff/listings/{id}/cancellation",
  "POST /api/v1/staff/overrun-requests/{id}/decision",
  "POST /api/v1/staff/overrun/commands",
  "POST /api/v1/staff/overrun/commands/{id}/abandon",
  "POST /api/v1/staff/overrun/commands/{id}/run",
  "POST /api/v1/staff/receipts/{id}/decision",
  "POST /api/v1/staff/sales/commands",
  "POST /api/v1/staff/sales/commands/{id}/abandon",
  "POST /api/v1/staff/sales/commands/{id}/run",
  "POST /api/v1/staff/sales/{id}/confirm",
  "POST /api/v1/staff/sales/{id}/return",
  "POST /api/v1/staff/sales/{id}/shortfalls",
  "POST /api/v1/staff/shortfalls/{id}/decision"
]);
const commonAdmin = new Set([
  "GET /api/v1/me",
  "GET /api/v1/meta/categories",
  "GET /api/v1/meta/countries"
]);
// Shared operations actually referenced by Admin overrun.ts and sales.ts.
// These are not part of the 70 staff operations or the original 28 gaps.
const sharedAdmin = new Set([
  "GET /api/v1/expenses/{id}/overrun-quote",
  "GET /api/v1/listings/{id}/overrun-requests",
  "GET /api/v1/listings/{id}/proceeds-utilizations",
  "GET /api/v1/sales/{id}/receipts",
  "GET /api/v1/sales/{id}/shortfalls",
  "GET /api/v1/shipments/{id}/expenses",
  "GET /api/v1/shipments/{id}/sale-evidence/{documentId}",
  "GET /api/v1/shipments/{id}/sales",
  "POST /api/v1/shipments/{id}/sale-evidence"
]);
const sharedOutstanding = new Set(sharedAdmin);
const methods = new Set(['get','put','post','delete','options','head','patch','trace']);
const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'offline',
  jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
const fail=async()=>{throw Error('Contract inventory must not access DB or identity')};
const sort=values=>[...values].sort();

function inventory(spec){
  const operations=new Map();
  for(const [path,entry] of Object.entries(spec.paths??{})){
    for(const [method,operation] of Object.entries(entry)){
      if(!methods.has(method)) continue;
      const key=method.toUpperCase()+' '+path;
      assert.ok(!operations.has(key),'Duplicate operation '+key);
      const declared=Object.entries(operation.responses??{}).some(([status,response])=>
        /^2[0-9]{2}$/.test(status) && (
          status==='204' || Object.values(response.content??{}).some(media=>
            media.schema && Object.keys(media.schema).length>0)
        ));
      operations.set(key,{path,declared});
    }
  }
  return operations;
}
function checkScope(operations,keys,expectedMissing,label){
  for(const key of keys) assert.ok(operations.has(key),label+' route missing: '+key);
  const missing=sort([...keys].filter(key=>!operations.get(key).declared));
  // Both directions matter: reject a new gap AND a stale outstanding entry.
  assert.deepEqual(missing,sort(expectedMissing),label+' outstanding inventory differs; reconcile actual producer contracts and baseline');
  const count=keys.size,paths=new Set([...keys].map(key=>operations.get(key).path)).size;
  console.log(`${label}: ${count-missing.length}/${count} operations contracted; ${missing.length} outstanding; ${paths} unique paths`);
  for(const key of missing) console.log('Outstanding: '+key);
  return {total:count,covered:count-missing.length,missing:missing.length};
}

test('staff and Admin shared API operation counts reconcile without coverage regression', async()=>{
  const app=await buildApp(config,{query:fail,connect:fail},fail);
  try {
    await app.ready();
    const operations=inventory(app.swagger());
    const staff=new Set([...operations].filter(([,v])=>v.path.startsWith('/api/v1/staff/')).map(([key])=>key));
    // Every previously audited staff method/path must remain registered.
    for(const key of [...staffContractedBaseline,...staffOutstanding])
      assert.ok(staff.has(key),'Previously audited staff operation removed: '+key);
    const a=checkScope(operations,staff,staffOutstanding,'ADM-010 staff success contracts');
    const b=checkScope(operations,commonAdmin,new Set(),'ADM-010 common session/metadata contracts');
    const c=checkScope(operations,sharedAdmin,sharedOutstanding,'ADM-010 shared Admin-consumed contracts');
    const scoped=[...staff,...commonAdmin,...sharedAdmin];
    assert.equal(new Set(scoped).size,scoped.length,'Admin operation scopes overlap');
    console.log(`ADM-010 original scope (staff + common): ${a.covered+b.covered}/${a.total+b.total}; ${a.missing+b.missing} outstanding`);
    console.log(`ADM-010 expanded audited Admin scope (including shared): ${a.covered+b.covered+c.covered}/${a.total+b.total+c.total}; ${a.missing+b.missing+c.missing} outstanding`);
  } finally { await app.close(); }
});
