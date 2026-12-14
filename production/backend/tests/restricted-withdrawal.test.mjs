import test from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {buildApp} from '../dist/app.js';
import {assertRestrictedRuntime} from '../dist/db.js';

const url=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const ownerUrl=process.env.DATABASE_URL;
test('reviewed withdrawal HTTP: masked ownership, closed gate, bank review, country restriction, exact hold and replay',
 {skip:!url||!ownerUrl},async()=>{
 // The gate changes below are synthetic tests only, on the dedicated CI database.
 const db=new URL(ownerUrl), restricted=new URL(url);
 assert.equal(process.env.GITHUB_ACTIONS,'true');
 assert.equal(db.hostname,'127.0.0.1');
 assert.equal(restricted.hostname,db.hostname);
 assert.equal(restricted.port,db.port);
 assert.equal(db.port,process.env.CI_PG_PORT);
 assert.equal(restricted.pathname,db.pathname);
 assert.ok(['/shehnat_ci','/adm006_validation'].includes(db.pathname));
 const owner=new Pool({connectionString:ownerUrl});
 const runtime=new Pool({connectionString:url});
 const cfg={databaseUrl:url,issuer:'https://withdrawal-ci.invalid/',audience:'ci',jwksUrl:'https://withdrawal-ci.invalid/jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,runtime,async token=>({issuer:cfg.issuer,subject:token,email:token+'@example.invalid',emailVerified:true}));
 const first=crypto.randomUUID(),other=crypto.randomUUID(),staffToken=crypto.randomUUID();
 const options='/api/v1/me/withdrawals/options',reviewed='/api/v1/me/withdrawals/reviewed',legacy='/api/v1/me/withdrawals';
 const call=(token,method,path,payload,key)=>app.inject({method,url:path,headers:{authorization:'Bearer '+token,...(key?{'idempotency-key':key}:{})},...(payload?{payload}:{})});
 let restriction,staff,opened=false;
 try{
  await assertRestrictedRuntime(runtime);
  assert.equal((await owner.query("SELECT value FROM system_settings WHERE key='finance.withdrawal_requests_enabled'")).rows[0].value,false);
  const register=async token=>{
   const result=await call(token,'POST','/api/v1/auth/register',{firstName:'Synthetic',displayName:'Withdrawal'});
   assert.equal(result.statusCode,201,result.body);return result.json().partyId;
  };
  const p=await register(first),q=await register(other);
  const country=(await owner.query("SELECT id FROM countries WHERE iso2='IN'")).rows[0].id;
  staff=(await owner.query("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'test','staff','active',$2,$3) RETURNING id",[staffToken+'@example.invalid',cfg.issuer,staffToken])).rows[0].id;
  await owner.query("UPDATE parties SET status='active',kyc_status='approved',kyc_verified_at=now(),date_of_birth='1990-01-01',nationality_id=$1,residence_country_id=$1 WHERE id=$2",[country,p]);
  await owner.query("INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES($1,'investor','active',$2,now())",[p,staff]);
  const bank=async party=>(await owner.query("INSERT INTO party_bank_accounts(party_id,bank_name,bank_country_id,account_holder_name,account_number_encrypted,account_fingerprint,encryption_key_id,verification_status,verified_by,verified_at) VALUES($1,'Synthetic Bank',$2,'Synthetic',decode('abcd','hex'),$3,'test','verified',$4,now()) RETURNING id",[party,country,crypto.randomUUID(),staff])).rows[0].id;
  const own=await bank(p),foreign=await bank(q);
  const read=await call(first,'GET',options);
  assert.equal(read.statusCode,200,read.body);assert.equal(read.headers['cache-control'],'no-store');
  assert.deepEqual(read.json(),{requestEnabled:false,externalPayoutEnabled:false,maxAmountCents:'1000000000',banks:[{id:own,bank_name:'Synthetic Bank',account_last_four:null,version:1,is_default:false}],hasMoreBanks:false});
  assert.equal((await app.inject({url:options})).statusCode,401);
  assert.equal((await call(staffToken,'GET',options)).statusCode,403);
  const pagePath=options+'/page';
  const extra=(await owner.query("INSERT INTO party_bank_accounts(party_id,bank_name,bank_country_id,account_holder_name,account_number_encrypted,account_fingerprint,encryption_key_id,verification_status,verified_by,verified_at) SELECT $1,'Paged Synthetic Bank',$2,'Synthetic',decode('abcd','hex'),uuidv7()::text,'test','verified',$3,now() FROM generate_series(1,105) RETURNING id",[p,country,staff])).rows.map(b=>b.id);
  const expected=[own,...extra].sort();
  const page1=await call(first,'GET',pagePath);
  assert.equal(page1.statusCode,200,page1.body);assert.equal(page1.headers['cache-control'],'no-store');
  assert.equal(page1.json().banks.length,100);
  assert.deepEqual(page1.json().banks.map(b=>b.id),expected.slice(0,100));
  assert.equal(page1.json().requestEnabled,false);
  assert.equal(page1.json().nextBankCursor,expected[99]);
  const page2=await call(first,'GET',pagePath+'?after='+page1.json().nextBankCursor);
  assert.equal(page2.statusCode,200,page2.body);
  assert.deepEqual(page2.json().banks.map(b=>b.id),expected.slice(100));
  assert.equal(page2.json().nextBankCursor,null);
  assert.equal(page2.json().hasMoreBanks,false);
  for(const b of [...page1.json().banks,...page2.json().banks]) assert.deepEqual(Object.keys(b).sort(),['account_last_four','bank_name','id','is_default','version']);
  assert.equal((await call(first,'GET',pagePath+'?after=invalid')).statusCode,400);
  assert.equal((await call(staffToken,'GET',pagePath)).statusCode,403);
  assert.equal((await app.inject({url:pagePath})).statusCode,401);
  assert.deepEqual((await call(other,'GET',pagePath)).json().banks.map(b=>b.id),[foreign]);
  await owner.query("UPDATE party_bank_accounts SET is_active=false WHERE id=ANY($1::uuid[])",[extra]);

  const wallet=(await owner.query("SELECT id FROM ledger_accounts WHERE party_id=$1 AND kind='wallet'",[p])).rows[0].id;
  const external=(await owner.query("SELECT id FROM ledger_accounts WHERE code='external:clearing'")).rows[0].id;
  await owner.query("SELECT ledger_post('synthetic_test_credit','test:'||uuidv7(),jsonb_build_array(jsonb_build_object('account_id',$1::uuid,'amount_cents','-1000'),jsonb_build_object('account_id',$2::uuid,'amount_cents','1000')))",[external,wallet]);
  const body={bankAccountId:own,bankVersion:1,amountCents:'100'};
  const balance=async()=>(await owner.query("SELECT balance_cents::text FROM ledger_balances WHERE account_id=$1",[wallet])).rows[0].balance_cents;
  const outcome='/api/v1/me/withdrawals/outcome';
  const unresolved={state:'unresolved',receipt:null,executionAuthorized:false};
  const missing=await call(first,'POST',outcome,body,'closed');
  assert.equal(missing.statusCode,200,missing.body);
  assert.deepEqual(missing.json(),unresolved);
  assert.equal(missing.headers['cache-control'],'no-store');
  assert.equal((await call(first,'POST',outcome,body)).statusCode,400);
  assert.equal((await call(staffToken,'POST',outcome,body,'closed')).statusCode,403);
  assert.equal((await app.inject({method:'POST',url:outcome,payload:body})).statusCode,401);
  const deniedReviewed=await call(first,'POST',reviewed,body,'closed');
  const deniedLegacy=await call(first,'POST',legacy,{bankAccountId:own,amountCents:'100'},'legacy-closed');
  for(const denied of [deniedReviewed,deniedLegacy]){
   assert.equal(denied.statusCode,503,denied.body);
   assert.equal(denied.headers['cache-control'],'no-store');
  }
  assert.equal(await balance(),'1000');
  await owner.query("UPDATE system_settings SET value='true'::jsonb WHERE key='finance.withdrawal_requests_enabled'");opened=true;
  assert.equal((await call(first,'POST',reviewed,{...body,bankAccountId:foreign},'foreign')).statusCode,409);
  assert.equal((await call(first,'POST',reviewed,{...body,bankVersion:2},'stale')).statusCode,409);
  restriction=(await owner.query("INSERT INTO country_restrictions(country_id,restriction_type,reason,effective_from,created_by) VALUES($1,'banking','Synthetic withdrawal restriction',now(),$2) RETURNING id",[country,staff])).rows[0].id;
  assert.deepEqual((await call(first,'GET',options)).json().banks,[]);
  assert.equal((await call(first,'POST',reviewed,body,'restricted')).statusCode,403);
  assert.equal(await balance(),'1000');
  await owner.query("UPDATE country_restrictions SET revoked_at=now(),revoked_by=$2 WHERE id=$1",[restriction,staff]);restriction=null;
  const key=crypto.randomUUID();
  const responses=await Promise.all([call(first,'POST',reviewed,body,key),call(first,'POST',reviewed,body,key)]);
  assert.deepEqual(responses.map(x=>x.statusCode).sort(),[200,201],responses.map(x=>x.body).join('\n'));
  for(const response of responses) assert.equal(response.headers['cache-control'],'no-store');
  const created=responses.find(x=>x.statusCode===201).json(),replay=responses.find(x=>x.statusCode===200).json();
  const activityPath='/api/v1/me/activity';
  assert.equal((await call(staffToken,'GET',activityPath)).statusCode,403);
  const activity=await call(first,'GET',activityPath);
  assert.equal(activity.statusCode,200,activity.body);
  assert.deepEqual(activity.json().items.filter(e=>e.kind==='withdrawal_request').map(e=>e.id),[created.id]);
  assert.ok(!(await call(other,'GET',activityPath)).body.includes(created.id));
  assert.ok(!activity.body.includes('Synthetic Bank'));

  assert.equal(created.ownerApprovalRequired,false);assert.equal(created.replayed,false);
  assert.deepEqual(replay,{id:created.id,status:created.status,version:created.version,replayed:true});
  assert.equal(await balance(),'900');
  assert.equal((await owner.query("SELECT count(*)::int n FROM withdrawals WHERE party_id=$1",[p])).rows[0].n,1);
  const hold=(await owner.query("SELECT h.amount_cents::text,h.status FROM withdrawals w JOIN fund_holds h ON h.id=w.fund_hold_id WHERE w.id=$1",[created.id])).rows[0];
  const statement=await call(first,'GET','/api/v1/me/wallet/transactions?from=2000-01-01&through=9999-12-31');
  assert.equal(statement.statusCode,200,statement.body);
  assert.equal(statement.json().summary.closingCents,'900');
  assert.equal(statement.json().summary.withdrawalHoldCents,'100');
  assert.equal(statement.json().summary.complianceHoldCents,'0');
  assert.deepEqual(hold,{amount_cents:'100',status:'held'});
  await owner.query("UPDATE system_settings SET value='false'::jsonb WHERE key='finance.withdrawal_requests_enabled'");opened=false;
  assert.equal((await call(first,'POST',reviewed,body,key)).json().id,created.id);
  const recovered=await call(first,'POST',outcome,body,key);
  assert.equal(recovered.statusCode,200,recovered.body);
  assert.equal(recovered.headers['cache-control'],'no-store');
  assert.deepEqual(recovered.json(),{state:'recorded',executionAuthorized:false,receipt:{id:created.id,status:created.status,version:created.version}});
  assert.deepEqual((await call(other,'POST',outcome,body,key)).json(),unresolved);
  for(const changed of [{...body,amountCents:'101'},{...body,bankVersion:2},{...body,bankAccountId:foreign}]){
   assert.equal((await call(first,'POST',outcome,changed,key)).statusCode,409);
  }
  assert.deepEqual((await call(first,'POST',outcome,body,'unrecorded')).json(),unresolved);
  assert.equal(await balance(),'900');
  assert.equal((await owner.query("SELECT count(*)::int n FROM withdrawals WHERE party_id=$1",[p])).rows[0].n,1);
  const legacyReplay=await call(first,'POST',legacy,{bankAccountId:own,amountCents:'100'},key);
  assert.equal(legacyReplay.json().id,created.id);
  assert.equal(legacyReplay.headers['cache-control'],'no-store');
  assert.equal((await call(first,'POST',reviewed,{...body,amountCents:'101'},key)).statusCode,409);
  assert.equal(await balance(),'900');
  const history=await call(first,'GET',legacy+'?offset=0');
  assert.equal(history.statusCode,200,history.body);assert.equal(history.json().items[0].amount_cents,'100');
  assert.equal(history.headers['cache-control'],'no-store');
  const historyRow=history.json().items[0];
  assert.deepEqual(Object.keys(historyRow).sort(),['amount_cents','bank_last_four_snapshot','bank_name_snapshot','created_at','hold_status','id','payout_confirmed_at','payout_journal_id','payout_sent_on','status','version']);
  assert.equal(historyRow.id,created.id);
  assert.equal(historyRow.status,created.status);
  assert.equal(historyRow.hold_status,'held');
  assert.equal(historyRow.payout_journal_id,null);
  assert.equal(historyRow.payout_sent_on,null);
  assert.equal(historyRow.payout_confirmed_at,null);
  assert.equal(historyRow.version,created.version);
  assert.equal(history.json().externalPayoutEnabled,false);
  assert.equal((await call(staffToken,'GET',legacy+'?offset=0')).statusCode,403);
  assert.equal((await app.inject({url:legacy+'?offset=0'})).statusCode,401);
  assert.deepEqual((await call(other,'GET',legacy+'?offset=0')).json().items,[]);
 }finally{
  try{
   if(restriction)await owner.query("UPDATE country_restrictions SET revoked_at=now(),revoked_by=$2 WHERE id=$1",[restriction,staff]);
  }finally{
   try{if(opened)await owner.query("UPDATE system_settings SET value='false'::jsonb WHERE key='finance.withdrawal_requests_enabled'");}
   finally{await app.close();await runtime.end();await owner.end();}
  }
 }
});
