import test from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';
import {mkdtemp,writeFile,chmod,rm} from 'node:fs/promises';import {tmpdir} from 'node:os';import {join} from 'node:path';
import {buildApp} from '../dist/app.js';

// Issue #136 gap 8b (#196): a refused proof download of a known version is logged as 'denied'.
test('refused manual bank proof downloads are logged as denied, unknown ids are not',{skip:!process.env.DATABASE_URL},async()=>{
 const root=await mkdtemp(join(tmpdir(),'denied-')),scanner=join(root,'scan');
 await writeFile(scanner,'#!/bin/sh\ncat >/dev/null\nexit 0\n');await chmod(scanner,0o700);
 Object.assign(process.env,{KYC_STORAGE_DIR:root,KYC_ENCRYPTION_KEY_HEX:'dc'.repeat(32),KYC_ENCRYPTION_KEY_ID:'denied-test',KYC_CLAMSCAN_PATH:scanner});
 const pool=new Pool({connectionString:process.env.DATABASE_URL});
 const runtime=process.env.RESTRICTED_ONBOARDING_DATABASE_URL?new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL}):pool;
 const run=crypto.randomUUID(),issuer='https://denied-ci.invalid/';
 const cfg={databaseUrl:process.env.DATABASE_URL,issuer,audience:'ci',jwksUrl:issuer+'jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,runtime,async token=>({issuer,subject:token+run,email:token+run+'@example.invalid',emailVerified:true}));
 const as=who=>(method,url,payload,headers={})=>app.inject({method,url,headers:{authorization:'Bearer '+who,...headers},...(payload?{payload}:{})});
 const party=as('party'),maker=as('maker'),checker=as('checker'),reviewer=as('reviewer');
 const enable=on=>pool.query("UPDATE system_settings SET value=$1 WHERE key IN ('finance.manual_bank_enabled','finance.withdrawal_requests_enabled')",[JSON.stringify(on)]);
 const logs=async(version,action)=>(await pool.query('SELECT count(*)::int n,array_agg(DISTINCT actor_id::text) actors FROM document_access_logs WHERE document_version_id=$1 AND action=$2',[version,action])).rows[0];
 const unknown=crypto.randomUUID();
 try{
  const country=(await pool.query("SELECT id FROM countries WHERE iso2='AE'")).rows[0].id;
  const registered=await party('POST','/api/v1/auth/register',{firstName:'Synthetic',displayName:'Denied '+run});
  assert.equal(registered.statusCode,201,registered.body);const {partyId}=registered.json();
  await pool.query("UPDATE parties SET kyc_status='approved',kyc_verified_at=now(),date_of_birth='1990-01-01',nationality_id=$1,residence_country_id=$1 WHERE id=$2",[country,partyId]);
  const staffIds={};
  for(const [who,role] of [['maker','finance'],['checker','finance'],['reviewer','reviewer']]){
   staffIds[who]=(await pool.query("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'test','staff','active',$2,$3) RETURNING id",[who+run+'@example.invalid',issuer,who+run])).rows[0].id;
   await pool.query('INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code=$2',[staffIds[who],role]);
  }
  await pool.query("INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES($1,'investor','active',$2,now())",[partyId,staffIds.checker]);
  await pool.query('INSERT INTO sale_receiving_accounts(account_ref) VALUES($1)',['DENIED-'+run]);
  await enable(true);
  const pdf=Buffer.from('%PDF-1.7 synthetic transfer advice');

  // Top-up proof
  const topupProof=await maker('POST','/api/v1/staff/manual-topups/proof',{partyId,filename:'advice.pdf',mimeType:'application/pdf',base64:pdf.toString('base64')});
  assert.equal(topupProof.statusCode,201,topupProof.body);
  const recorded=await maker('POST','/api/v1/staff/manual-topups',{partyId,amountCents:'1000',receivingAccountRef:'DENIED-'+run,bankReference:'DENIED-'+run,payerName:'Synthetic',receivedOn:'2026-12-01',proofDocumentVersionId:topupProof.json().documentVersionId},{'idempotency-key':'denied-'+run});
  assert.equal(recorded.statusCode,201,recorded.body);
  const topupId=recorded.json().id,topupVersion=topupProof.json().documentVersionId;

  // Bank account proof
  const bankUpload=await party('POST','/api/v1/me/documents',{documentType:'bank_proof',mimeType:'application/pdf',filename:'statement.pdf',base64:pdf.toString('base64')});
  assert.equal(bankUpload.statusCode,201,bankUpload.body);
  const added=await party('POST','/api/v1/me/bank-accounts',{bankCountryId:country,bankName:'Synthetic Bank',accountHolderName:'Synthetic',iban:'AE07 0331 2345 6789 0123 456',swiftCode:'ABCDAEAA',proofDocumentVersionId:bankUpload.json().documentVersionId});
  assert.equal(added.statusCode,201,added.body);
  const bankId=added.json().id,bankVersion=bankUpload.json().documentVersionId;
  assert.equal((await checker('POST','/api/v1/staff/bank-accounts/'+bankId+'/decision',{version:1,action:'verify',reason:'Synthetic'})).statusCode,200);
  const bank=(await pool.query('SELECT version FROM party_bank_accounts WHERE id=$1',[bankId])).rows[0];

  // Payout proof
  const wallet=(await pool.query('SELECT ensure_party_wallet($1) id',[partyId])).rows[0].id;
  const external=(await pool.query("SELECT id FROM ledger_accounts WHERE code='external:clearing'")).rows[0].id;
  await pool.query("SELECT ledger_post('synthetic_seed',$1,$2::jsonb)",['denied-seed-'+run,JSON.stringify([{account_id:external,amount_cents:'-1000'},{account_id:wallet,amount_cents:'1000'}])]);
  const withdrawal=await party('POST','/api/v1/me/withdrawals/reviewed',{bankAccountId:bankId,bankVersion:bank.version,amountCents:'300'},{'idempotency-key':'denied-w-'+run});
  assert.equal(withdrawal.statusCode,201,withdrawal.body);
  const w=withdrawal.json().id,payout='/api/v1/staff/withdrawals/'+w+'/payout';
  assert.equal((await maker('POST','/api/v1/staff/withdrawals/'+w+'/decision',{version:1,action:'finance_approve',reason:'Synthetic'})).statusCode,200);
  assert.equal((await maker('POST',payout,{version:2,action:'claim'})).statusCode,200);
  const payoutUpload=await maker('POST',payout+'/proof',{filename:'sent.pdf',mimeType:'application/pdf',base64:pdf.toString('base64')});
  assert.equal(payoutUpload.statusCode,201,payoutUpload.body);
  const payoutVersion=payoutUpload.json().documentVersionId;
  const sent=await maker('POST',payout,{version:3,action:'sent',bankReference:'DENIED-OUT-'+run,sentOn:'2026-12-01',proofDocumentVersionId:payoutVersion});
  assert.equal(sent.statusCode,200,sent.body);

  for(const [url,version] of [
   ['/api/v1/staff/manual-topups/'+topupId+'/proof',topupVersion],
   ['/api/v1/staff/bank-accounts/'+bankId+'/proof',bankVersion],
   [payout+'/proof',payoutVersion],
  ]){
   const refused=await reviewer('GET',url);assert.equal(refused.statusCode,403,url+' '+refused.body);
   const denied=await logs(version,'denied');
   assert.equal(denied.n,1,url+' denied rows');assert.deepEqual(denied.actors,[staffIds.reviewer]);
   const ok=await checker('GET',url);assert.equal(ok.statusCode,200,url+' '+ok.body);assert.deepEqual(ok.rawPayload,pdf);
   assert.equal((await logs(version,'download')).n,1,url+' download rows');
   assert.equal((await logs(version,'denied')).n,1,url+' download must not add a denial');
  }
  const before=(await pool.query("SELECT count(*)::int n FROM document_access_logs WHERE action='denied'")).rows[0].n;
  for(const url of ['/api/v1/staff/manual-topups/'+unknown+'/proof','/api/v1/staff/bank-accounts/'+unknown+'/proof','/api/v1/staff/withdrawals/'+unknown+'/payout/proof']){
   assert.equal((await reviewer('GET',url)).statusCode,403,url);
   assert.equal((await checker('GET',url)).statusCode,404,url);
  }
  assert.equal((await pool.query("SELECT count(*)::int n FROM document_access_logs WHERE action='denied'")).rows[0].n,before,'unknown ids wrote a denial');
 }finally{await enable(false);await app.close();if(runtime!==pool)await runtime.end();await pool.end();await rm(root,{recursive:true,force:true})}
});
