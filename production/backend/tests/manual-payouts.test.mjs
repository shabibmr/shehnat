import test from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';
import {mkdtemp,writeFile,chmod,rm} from 'node:fs/promises';import {tmpdir} from 'node:os';import {join} from 'node:path';
import {buildApp} from '../dist/app.js';
import {reconcileFinancialLifecycle} from '../dist/financial-lifecycle-reconciliation.js';

test('an approved Withdrawal is paid or returned only after a second person confirms',{skip:!process.env.DATABASE_URL},async()=>{
 const root=await mkdtemp(join(tmpdir(),'payout-')),scanner=join(root,'scan');
 await writeFile(scanner,'#!/bin/sh\ncat >/dev/null\nexit 0\n');await chmod(scanner,0o700);
 Object.assign(process.env,{KYC_STORAGE_DIR:root,KYC_ENCRYPTION_KEY_HEX:'ab'.repeat(32),KYC_ENCRYPTION_KEY_ID:'payout-test',KYC_CLAMSCAN_PATH:scanner});
 const pool=new Pool({connectionString:process.env.DATABASE_URL});
 const runtime=process.env.RESTRICTED_ONBOARDING_DATABASE_URL?new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL}):pool;
 const run=crypto.randomUUID(),issuer='https://payout-ci.invalid/';
 const cfg={databaseUrl:process.env.DATABASE_URL,issuer,audience:'ci',jwksUrl:issuer+'jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,runtime,async token=>({issuer,subject:token+run,email:token+run+'@example.invalid',emailVerified:true}));
 const as=who=>(method,url,payload,headers={})=>app.inject({method,url,headers:{authorization:'Bearer '+who,...headers},...(payload?{payload}:{})});
 const party=as('party'),maker=as('maker'),checker=as('checker'),releaser=as('releaser'),reviewer=as('reviewer');
 const enable=on=>pool.query("UPDATE system_settings SET value=$1 WHERE key IN ('finance.manual_bank_enabled','finance.withdrawal_requests_enabled')",[JSON.stringify(on)]);
 try{
  const country=(await pool.query("SELECT id FROM countries WHERE iso2='AE'")).rows[0].id;
  const registered=await party('POST','/api/v1/auth/register',{firstName:'Synthetic',displayName:'Payout '+run});
  assert.equal(registered.statusCode,201,registered.body);const {partyId}=registered.json();
  await pool.query("UPDATE parties SET kyc_status='approved',kyc_verified_at=now(),date_of_birth='1990-01-01',nationality_id=$1,residence_country_id=$1 WHERE id=$2",[country,partyId]);
  const staffIds={};
  for(const [who,role] of [['maker','finance'],['checker','finance'],['releaser','finance'],['reviewer','reviewer']]){
   staffIds[who]=(await pool.query("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'test','staff','active',$2,$3) RETURNING id",[who+run+'@example.invalid',issuer,who+run])).rows[0].id;
   await pool.query('INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code=$2',[staffIds[who],role]);
  }
  await pool.query("INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES($1,'investor','active',$2,now())",[partyId,staffIds.checker]);
  const bank=(await pool.query(`INSERT INTO party_bank_accounts(party_id,bank_country_id,bank_name,account_holder_name,account_number_encrypted,account_fingerprint,account_last_four,encryption_key_id,verification_status,verified_by,verified_at)
   VALUES($1,$2,'Synthetic Bank','Synthetic','\\x01',$3,'3456','synthetic','verified',$4,now()) RETURNING id,version`,[partyId,country,run.replaceAll('-','').repeat(2),staffIds.checker])).rows[0];
  const wallet=(await pool.query('SELECT ensure_party_wallet($1) id',[partyId])).rows[0].id;
  const external=(await pool.query("SELECT id FROM ledger_accounts WHERE code='external:clearing'")).rows[0].id;
  await pool.query("SELECT ledger_post('synthetic_seed',$1,$2::jsonb)",['payout-seed-'+run,JSON.stringify([{account_id:external,amount_cents:'-1000'},{account_id:wallet,amount_cents:'1000'}])]);
  await enable(true);

  const ask=async(amountCents,n)=>{
   const body={bankAccountId:bank.id,bankVersion:bank.version,amountCents},headers={'idempotency-key':n+run};
   const res=await party('POST','/api/v1/me/withdrawals/reviewed',body,headers);assert.equal(res.statusCode,201,res.body);
   const approved=await maker('POST',`/api/v1/staff/withdrawals/${res.json().id}/decision`,{version:1,action:'finance_approve',reason:'Synthetic'});
   assert.equal(approved.statusCode,200,approved.body);
   return {id:res.json().id,url:`/api/v1/staff/withdrawals/${res.json().id}/payout`,replay:()=>party('POST','/api/v1/me/withdrawals/reviewed',body,headers),outcome:()=>party('POST','/api/v1/me/withdrawals/outcome',body,headers)};
  };
  const paid=await ask('400','a'),failed=await ask('300','b'),held=await ask('200','c');
  const recover=async(w,status,version)=>{
   const response=await w.outcome();
   assert.equal(response.statusCode,200,response.body);
   assert.equal(response.headers['cache-control'],'no-store');
   assert.deepEqual(response.json(),{state:'recorded',executionAuthorized:false,receipt:{id:w.id,status,version}});
  };
  await recover(paid,'approved',2);
  assert.equal((await checker('GET',held.url)).json().canCancel,true);
  assert.equal((await checker('GET',held.url)).json().bankVersion,bank.version);
  assert.equal((await maker('GET',held.url)).json().canCancel,false);
  assert.equal((await party('POST',`/api/v1/staff/withdrawals/${held.id}/decision`,{version:2,action:'cancel',reason:'Customer cannot release a hold'})).statusCode,403);
  assert.equal((await maker('POST',`/api/v1/staff/withdrawals/${held.id}/decision`,{version:2,action:'cancel',reason:'Approver cannot release the hold'})).json().code,'independent_approval_required');
  const cancelled=await checker('POST',`/api/v1/staff/withdrawals/${held.id}/decision`,{version:2,action:'cancel',reason:'Synthetic cancel'});
  assert.equal(cancelled.json().status,'cancelled',cancelled.body);
  assert.equal((await checker('POST',`/api/v1/staff/withdrawals/${held.id}/decision`,{version:2,action:'cancel',reason:'Synthetic cancel'})).statusCode,409);
  assert.equal((await held.replay()).json().status,'cancelled');
  const audit=await checker('GET',`/api/v1/staff/withdrawals/${held.id}/approval-history`);
  assert.equal(audit.statusCode,200,audit.body);
  assert.equal(audit.headers['cache-control'],'no-store');
  assert.equal(audit.json().items.filter(x=>x.action==='withdrawal.cancel').length,1);
  assert.equal(audit.json().items.find(x=>x.action==='withdrawal.cancel').reason,'Synthetic cancel');
  assert.ok(!audit.body.includes('ciphertext'));
  assert.equal((await party('GET',`/api/v1/staff/withdrawals/${held.id}/approval-history`)).statusCode,403);
  assert.equal((await pool.query('SELECT count(*)::text AS n FROM ledger_transactions WHERE idempotency_key=$1',['withdrawal-release:'+held.id])).rows[0].n,'1');
  const pdf=Buffer.from('%PDF-1.7 synthetic transfer advice');
  const send=async(w,reference)=>{
   const up=await maker('POST',w.url+'/proof',{filename:'sent.pdf',mimeType:'application/pdf',base64:pdf.toString('base64')});assert.equal(up.statusCode,201,up.body);
   return maker('POST',w.url,{version:3,action:'sent',bankReference:reference,sentOn:'2026-12-01',proofDocumentVersionId:up.json().documentVersionId});
  };
  assert.equal((await reviewer('GET',paid.url)).statusCode,403);
  assert.equal((await maker('GET',paid.url)).json().canClaim,true);
  const claim=(who,w)=>who('POST',w.url,{version:2,action:'claim'});
  const claimed=await ask('100','d');
  assert.equal((await claim(maker,claimed)).json().status,'processing');
  assert.equal((await maker('POST',`/api/v1/staff/withdrawals/${claimed.id}/decision`,{version:3,action:'cancel',reason:'Claimant cannot release'})).json().code,'independent_approval_required');
  assert.equal((await releaser('POST',`/api/v1/staff/withdrawals/${claimed.id}/decision`,{version:3,action:'cancel',reason:'Unsent claim cancelled'})).json().status,'cancelled');
  assert.equal((await claim(maker,paid)).json().status,'processing');
  await recover(paid,'processing',3);
  assert.equal((await claim(checker,paid)).json().code,'stale_withdrawal');
  const reject=await checker('POST',`/api/v1/staff/withdrawals/${paid.id}/decision`,{version:3,action:'reject',reason:'Synthetic'});
  assert.equal(reject.statusCode,409,reject.body);
  assert.equal((await maker('GET',paid.url)).json().canRecordSent,true);
  const sent=await send(paid,'OUT-A-'+run);assert.equal(sent.statusCode,200,sent.body);assert.equal(sent.json().status,'processing');
  assert.equal((await maker('POST',paid.url,{version:4,action:'confirm'})).json().code,'independent_approval_required');
  const seen=(await checker('GET',paid.url)).json();
  assert.equal(seen.canConfirm,true);assert.equal(seen.sentByYou,false);assert.equal(seen.bankReference,'OUT-A-'+run);
  const proof=await checker('GET',paid.url+'/proof');assert.equal(proof.statusCode,200,proof.body);assert.deepEqual(proof.rawPayload,pdf);
  const processingHistory=await party('GET','/api/v1/me/withdrawals');
  assert.equal(processingHistory.statusCode,200,processingHistory.body);
  const processingRow=processingHistory.json().items.find(x=>x.id===paid.id);
  assert.equal(processingRow.payout_journal_id,null);
  assert.equal(processingRow.payout_sent_on,null);
  assert.equal(processingRow.payout_confirmed_at,null);
  assert.equal((await party('POST',paid.url,{version:4,action:'confirm'})).statusCode,403);
  assert.equal((await pool.query('SELECT h.status FROM withdrawals w JOIN fund_holds h ON h.id=w.fund_hold_id WHERE w.id=$1',[paid.id])).rows[0].status,'held');
  assert.equal((await checker('POST',`/api/v1/staff/withdrawals/${paid.id}/decision`,{version:4,action:'cancel',reason:'Too late'})).statusCode,409);
  const done=await checker('POST',paid.url,{version:4,action:'confirm'});assert.equal(done.json().status,'paid',done.body);
  const replayedConfirm=await checker('POST',paid.url,{version:4,action:'confirm'});
  assert.equal(replayedConfirm.json().replayed,true);
  assert.equal(replayedConfirm.json().status,'paid');
  assert.equal((await pool.query('SELECT count(*)::text AS n FROM ledger_transactions WHERE idempotency_key=$1',['withdrawal-payout:'+paid.id])).rows[0].n,'1');
  assert.equal((await pool.query('SELECT provider_payout_ref FROM withdrawals WHERE id=$1',[paid.id])).rows[0].provider_payout_ref,null);
  assert.equal((await paid.replay()).json().status,'paid');
  await recover(paid,'paid',done.json().version);

  assert.equal((await claim(maker,failed)).statusCode,200);
  assert.equal((await send(failed,'OUT-A-'+run)).json().code,'duplicate_bank_reference');
  assert.equal((await send(failed,'OUT-B-'+run)).statusCode,200);
  const report=await maker('POST',failed.url,{version:4,action:'failed',reason:'Returned by bank'});assert.equal(report.json().status,'processing',report.body);
  const returned=await checker('POST',failed.url,{version:5,action:'confirm'});assert.equal(returned.json().status,'failed',returned.body);

  const balance=await party('GET','/api/v1/me/wallet');
  assert.equal(balance.json().walletBalanceCents,'600',balance.body);assert.equal(balance.json().withdrawalHoldCents,'0');
  await enable(false);
  await recover(paid,'paid',done.json().version);
  await recover(failed,'failed',returned.json().version);
  assert.equal((await failed.replay()).json().id,failed.id);
  assert.equal((await party('GET','/api/v1/me/wallet')).json().walletBalanceCents,'600');
  const historyResponse=await party('GET','/api/v1/me/withdrawals');
  assert.equal(historyResponse.statusCode,200,historyResponse.body);
  assert.equal(historyResponse.headers['cache-control'],'no-store');
  const history=historyResponse.json().items;
  assert.deepEqual(history.map(x=>[x.status,x.hold_status]).sort(),[['cancelled','released'],['cancelled','released'],['failed','released'],['paid','consumed']]);
  const paidRow=history.find(x=>x.id===paid.id),failedRow=history.find(x=>x.id===failed.id);
  const journal=(await pool.query('SELECT h.resolution_transaction_id FROM withdrawals w JOIN fund_holds h ON h.id=w.fund_hold_id WHERE w.id=$1',[paid.id])).rows[0].resolution_transaction_id;
  const confirmation=(await pool.query('SELECT confirmed_at FROM withdrawal_payouts WHERE withdrawal_id=$1',[paid.id])).rows[0].confirmed_at;
  assert.equal(paidRow.payout_journal_id,journal);
  assert.equal(paidRow.payout_sent_on,'2026-12-01');
  assert.equal(new Date(paidRow.payout_confirmed_at).toISOString(),confirmation.toISOString());
  assert.equal(failedRow.payout_journal_id,null);
  assert.equal(failedRow.payout_sent_on,null);
  assert.equal(failedRow.payout_confirmed_at,null);
  assert.ok(!historyResponse.body.includes('OUT-A-'+run));
  assert.ok(!historyResponse.body.includes(staffIds.maker));
  assert.ok(!historyResponse.body.includes(staffIds.checker));
  const other=as('other');
  assert.equal((await other('POST','/api/v1/auth/register',{firstName:'Other',displayName:'Other payout '+run})).statusCode,201);
  assert.deepEqual((await other('GET','/api/v1/me/withdrawals')).json().items,[]);
  assert.equal((await maker('GET','/api/v1/me/withdrawals')).statusCode,403);
  const {exceptions}=await reconcileFinancialLifecycle(pool,100);
  assert.deepEqual(exceptions.filter(x=>[paid.id,failed.id,held.id,claimed.id].includes(x.entity_id)),[]);
 }finally{
  await enable(false);
  await app.close();await pool.end();if(runtime!==pool)await runtime.end();await rm(root,{recursive:true,force:true});
 }
});

 
// The actual transaction helper must roll back a command whose returned
// identity or receipt is invalid, even when the SQL statement succeeded.
test('banking receipt validation rejects malformed results and rolls back before commit',async()=>{
 const {validateBankingReceipt}=await import('../dist/bank-accounts.js');
 const {tx}=await import('../dist/db.js');
 const id='12345678-1234-1234-1234-123456789abc';
 const good={id,status:'processing',version:3,replayed:false};
 assert.equal(validateBankingReceipt(good,['processing'],id),good);
 const replay={...good,replayed:true};
 assert.equal(validateBankingReceipt(replay,['processing'],id),replay);
 for(const bad of [null,[],{}, {...good,id:'87654321-1234-1234-1234-123456789abc'}, {...good,status:'unknown'}, {...good,version:0}, {...good,version:1.5}, {...good,replayed:'false'}]){
  const statements=[];
  const client={query:async(sql)=>{statements.push(sql);return {rows:[{result:bad}]}},release(){}};
  const pool={connect:async()=>client};
  await assert.rejects(tx(pool,async c=>validateBankingReceipt((await c.query('synthetic command')).rows[0].result,['processing'],id)));
  assert.deepEqual(statements,['BEGIN ISOLATION LEVEL READ COMMITTED','synthetic command','ROLLBACK']);
 }
});

 test('banking input validation rejects PostgreSQL-invalid text and out-of-range versions',async()=>{
 const {validateBankingInput}=await import('../dist/bank-accounts.js');
 for(const text of ['a\u0000b','\ud800','\udc00']) assert.throws(()=>validateBankingInput([text]));
 for(const version of [0,-1,1.5,2147483648]) assert.throws(()=>validateBankingInput([],undefined,version));
 assert.doesNotThrow(()=>validateBankingInput(['valid 😀',undefined],'2024-02-29',2147483647));
 assert.throws(()=>validateBankingInput([],'2025-02-29'));
});


test('banking proof and party search reject invalid Unicode before domain SQL or storage',async()=>{
 const {default:Fastify}=await import('fastify');
 const {registerManualTopups}=await import('../dist/manual-topups.js');
 const {registerManualPayouts}=await import('../dist/manual-payouts.js');
 const app=Fastify();
 const id='12345678-1234-1234-1234-123456789abc';
 const domain=[],saved=[];
 const client={async query(sql,args){if(/^(BEGIN|COMMIT|ROLLBACK)/.test(sql))return {rows:[]};domain.push([sql,args]);return {rows:[{result:{documentVersionId:id}}]}},release(){}};
 const pool={async query(sql,args){
  if(sql.includes('FROM users u'))return {rowCount:1,rows:[{id,account_type:'staff',party_id:null,permissions:['treasury.manage']}]};
  domain.push([sql,args]);
  return {rows:[{result:sql.includes('manual_topup_options')?{enabled:true}:{items:[]}}]};
 },async connect(){return client}};
 const store={async save(...args){saved.push(args);return {sha256:'a'.repeat(64),storageKey:'synthetic',keyId:'test'}}};
 const verify=async()=>({issuer:'https://test.invalid',subject:'finance',emailVerified:true});
 app.setErrorHandler((e,req,reply)=>reply.code(e.statusCode??500).send({code:e.code??'internal_error',requestId:req.id}));
 registerManualTopups(app,pool,verify,store);
 registerManualPayouts(app,pool,verify,store);
 const headers={authorization:'Bearer test'};
 const base='/api/v1/staff/manual-topups';
 const proof={mimeType:'application/pdf',base64:Buffer.from('%PDF-1.7 synthetic').toString('base64')};
 try{
  for(const [url,extra] of [[base+'/proof',{partyId:id}],['/api/v1/staff/withdrawals/'+id+'/payout/proof',{}]]){
   for(const filename of ['bad\ud800.pdf','bad\udc00.pdf']){
    const result=await app.inject({method:'POST',url,headers,payload:{...proof,...extra,filename}});
    assert.equal(result.statusCode,400,result.body);
    assert.equal(result.json().code,'invalid_request');
    assert.equal(domain.length,0);assert.equal(saved.length,0);
   }
  }
  const badSearch=await app.inject({method:'GET',url:base+'/parties?q=ab%00cd',headers});
  assert.equal(badSearch.statusCode,400,badSearch.body);
  assert.equal(badSearch.json().code,'invalid_request');assert.equal(domain.length,0);
  const search='മലയാളം 😀';
  const goodSearch=await app.inject({method:'GET',url:base+'/parties?q='+encodeURIComponent(search),headers});
  assert.equal(goodSearch.statusCode,200,goodSearch.body);assert.equal(domain.at(-1)[1][1],search);
  const filename='كشف/😀\u0000.pdf',sanitized='كشف_😀_.pdf';
  for(const [url,extra] of [[base+'/proof',{partyId:id}],['/api/v1/staff/withdrawals/'+id+'/payout/proof',{}]]){
   const result=await app.inject({method:'POST',url,headers,payload:{...proof,...extra,filename}});
   assert.equal(result.statusCode,201,result.body);assert.equal(domain.at(-1)[1][2],sanitized);
  }
  assert.equal(saved.length,2);
 }finally{await app.close()}
});
