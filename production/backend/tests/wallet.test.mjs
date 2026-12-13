import test from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';import {buildApp} from '../dist/app.js';
test('own wallet balance and history; dual role shares wallet',{skip:!process.env.DATABASE_URL},async()=>{
const pool=new Pool({connectionString:process.env.DATABASE_URL});const cfg={databaseUrl:process.env.DATABASE_URL,issuer:'https://wallet-ci.invalid/',audience:'ci',jwksUrl:'https://wallet-ci.invalid/jwks',port:8080,swagger:false};const runtime=process.env.RESTRICTED_ONBOARDING_DATABASE_URL?new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL}):pool;const app=await buildApp(cfg,runtime,async t=>({issuer:cfg.issuer,subject:t,email:t+'@example.invalid',emailVerified:true}));const token=crypto.randomUUID();
const call=(method,url,payload)=>app.inject({method,url,headers:{authorization:'Bearer '+token},...(payload?{payload}:{})});
try{
const r=await call('POST','/api/v1/auth/register',{firstName:'Synthetic',displayName:'Wallet'});assert.equal(r.statusCode,201,r.body);const {partyId}=r.json();
assert.equal((await call('GET','/api/v1/me/wallet')).statusCode,409);
const country=(await pool.query("SELECT id FROM countries WHERE iso2='IN'")).rows[0].id;
const owner=(await pool.query("INSERT INTO users(email,password_hash,account_type,status) VALUES($1,'test','staff','active') RETURNING id",[crypto.randomUUID()+'@example.invalid'])).rows[0].id;
await pool.query("UPDATE parties SET kyc_status='approved',kyc_verified_at=now(),date_of_birth='1990-01-01',nationality_id=$1,residence_country_id=$1 WHERE id=$2",[country,partyId]);
await pool.query("INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES($1,'investor','active',$2,now()),($1,'manager','active',$2,now())",[partyId,owner]);
const w=await call('GET','/api/v1/me/wallet');assert.equal(w.statusCode,200,w.body);assert.equal(w.json().walletBalanceCents,'0');assert.equal(w.json().financialExecutionEnabled,false);
assert.equal((await pool.query("SELECT count(*)::int n FROM ledger_accounts WHERE party_id=$1 AND kind='wallet'",[partyId])).rows[0].n,1);
const h=await call('GET','/api/v1/me/wallet/transactions');assert.equal(h.statusCode,200,h.body);assert.deepEqual(h.json().items,[]);
const wallet=(await pool.query("SELECT id FROM ledger_accounts WHERE party_id=$1 AND kind='wallet'",[partyId])).rows[0].id;
const clearing=(await pool.query("SELECT id FROM ledger_accounts WHERE code='external:clearing'")).rows[0].id;
const journal=(await pool.query("SELECT ledger_post('synthetic_wallet_read',$1,$2::jsonb) id",[crypto.randomUUID(),JSON.stringify([{account_id:clearing,amount_cents:'-1001'},{account_id:wallet,amount_cents:'400'},{account_id:wallet,amount_cents:'601'}])])).rows[0].id;
const credit=await call('GET','/api/v1/me/wallet/transactions?direction=credit');
assert.equal(credit.statusCode,200,credit.body);assert.deepEqual(credit.json().items.map(x=>[x.id,x.amount_cents]),[[journal,'1001']]);
assert.deepEqual((await call('GET','/api/v1/me/wallet/transactions?direction=debit')).json().items,[]);
assert.equal((await call('GET','/api/v1/me/wallet')).json().walletBalanceCents,'1001');
const day=new Date(credit.json().items[0].posted_at).toISOString().slice(0,10);
const next=new Date(Date.parse(day)+86400000).toISOString().slice(0,10);
const byDay=async d=>{const result=await call('GET','/api/v1/me/wallet/transactions?from='+d+'&through='+d);assert.equal(result.statusCode,200,result.body);return result.json().items};
assert.deepEqual((await byDay(day)).map(e=>e.id),[journal]);
assert.deepEqual(await byDay(next),[]);
const requestId=crypto.randomUUID();
await pool.query("INSERT INTO payment_requests(id,party_id,provider_code,merchant_reference,amount_cents) VALUES($1,$2,'synthetic',$3,9007199254740993)",[requestId,partyId,crypto.randomUUID()]);
const recent=await call('GET','/api/v1/me/activity');
assert.equal(recent.statusCode,200,recent.body);
assert.equal(recent.headers['cache-control'],'no-store');
const events=recent.json().items;
assert.deepEqual(events.filter(e=>e.kind==='wallet').map(e=>[e.id,e.amount_cents]),[[journal,'1001']]);
assert.deepEqual(events.filter(e=>e.kind==='top_up_request').map(e=>[e.id,e.amount_cents]),[[requestId,'9007199254740993']]);
assert.ok(events.every((e,i)=>!i||Date.parse(e.occurred_at)<=Date.parse(events[i-1].occurred_at)));
}finally{await app.close();if(runtime!==pool)await runtime.end();await pool.end()}
});
