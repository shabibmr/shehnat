import test from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';
import {mkdtemp,writeFile,chmod,rm} from 'node:fs/promises';import {tmpdir} from 'node:os';import {join} from 'node:path';
import {buildApp} from '../dist/app.js';import {validIban} from '../dist/bank-accounts.js';
import {assertRestrictedRuntime} from '../dist/db.js';

test('IBAN checksum',()=>{
 assert.equal(validIban('AE070331234567890123456'),true);
 assert.equal(validIban('GB82WEST12345698765432'),true);
 assert.equal(validIban('AE080331234567890123456'),false);
 assert.equal(validIban('AE07 0331'),false);
 assert.equal(validIban('DE89370400440532013000'),true);
 assert.equal(validIban('SA0380000000608010167519'),true);
 // A checksum-valid but nationally malformed IBAN must not pass.
 const bban='123456789012345678';
 const check=(98n-BigInt(bban+'101400')%97n).toString().padStart(2,'0');
 assert.equal(validIban('AE'+check+bban),false);
});

test('party submits an account, finance verifies it, numbers stay private',{skip:!process.env.DATABASE_URL},async()=>{
 const root=await mkdtemp(join(tmpdir(),'bank-')),scanner=join(root,'scan');
 await writeFile(scanner,'#!/bin/sh\ncat >/dev/null\nexit 0\n');await chmod(scanner,0o700);
 Object.assign(process.env,{KYC_STORAGE_DIR:root,KYC_ENCRYPTION_KEY_HEX:'cd'.repeat(32),KYC_ENCRYPTION_KEY_ID:'bank-test',KYC_CLAMSCAN_PATH:scanner});
 const pool=new Pool({connectionString:process.env.DATABASE_URL});
 const runtime=process.env.RESTRICTED_ONBOARDING_DATABASE_URL?new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL}):pool;
 const run=crypto.randomUUID(),issuer='https://bank-ci.invalid/';
 const cfg={databaseUrl:process.env.DATABASE_URL,issuer,audience:'ci',jwksUrl:issuer+'jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,runtime,async token=>({issuer,subject:token+run,email:token+run+'@example.invalid',emailVerified:true}));
 // Distinct synthetic clients exercise the real per-IP limiter without sharing one request budget.
 const testIps={party:'192.0.2.10',other:'192.0.2.11',finance:'192.0.2.12',reviewer:'192.0.2.13'};
 const as=who=>(method,url,payload)=>app.inject({method,url,remoteAddress:testIps[who],headers:{authorization:'Bearer '+who},...(payload?{payload}:{})});
 const party=as('party'),other=as('other'),finance=as('finance'),reviewer=as('reviewer');
 try{
  if(runtime!==pool)await assertRestrictedRuntime(runtime);
  const country=(await pool.query("SELECT id FROM countries WHERE iso2='AE'")).rows[0].id;
  for(const call of [party,other]){
   const r=await call('POST','/api/v1/auth/register',{firstName:'Synthetic',displayName:'Bank'});assert.equal(r.statusCode,201,r.body);
   await pool.query("UPDATE parties SET kyc_status='approved',kyc_verified_at=now(),date_of_birth='1990-01-01',nationality_id=$1,residence_country_id=$1 WHERE id=$2",[country,r.json().partyId]);
  }
  for(const role of ['finance','reviewer']){
   const id=(await pool.query("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'test','staff','active',$2,$3) RETURNING id",[role+run+'@example.invalid',issuer,role+run])).rows[0].id;
   await pool.query('INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code=$2',[id,role]);
  }
  const pdf=Buffer.from('%PDF-1.7 synthetic statement');
  const upload=await party('POST','/api/v1/me/documents',{documentType:'bank_proof',mimeType:'application/pdf',filename:'statement.pdf',base64:pdf.toString('base64')});
  assert.equal(upload.statusCode,201,upload.body);
  const account={bankCountryId:country,bankName:'Synthetic Bank',accountHolderName:'Synthetic Bank',bankBranch:'Synthetic Main Branch',iban:'AE07 0331 2345 6789 0123 456',swiftCode:'ABCDAEAA',proofDocumentVersionId:upload.json().documentVersionId};

  const bad=await party('POST','/api/v1/me/bank-accounts',{...account,iban:'AE080331234567890123456'});
  assert.equal(bad.json().code,'invalid_iban',bad.body);
  const mismatch=await party('POST','/api/v1/me/bank-accounts',{...account,iban:'GB82WEST12345698765432'});
  assert.equal(mismatch.statusCode,422,mismatch.body);
  assert.equal(mismatch.json().code,'iban_country_mismatch');
  const foreign=await other('POST','/api/v1/me/bank-accounts',account);
  assert.equal(foreign.json().code,'invalid_bank_proof',foreign.body);
  const added=await party('POST','/api/v1/me/bank-accounts',account);assert.equal(added.statusCode,201,added.body);
  const {id}=added.json();
  assert.equal((await party('POST','/api/v1/me/bank-accounts',account)).statusCode,200);
  const branchChange=await party('POST','/api/v1/me/bank-accounts',{...account,bankBranch:'Different Branch'});
  assert.equal(branchChange.json().code,'bank_account_exists',branchChange.body);
  const duplicate=await party('POST','/api/v1/me/bank-accounts',{...account,bankName:'Changed'});
  assert.equal(duplicate.json().code,'bank_account_exists',duplicate.body);

  const own=await party('GET','/api/v1/me/bank-accounts');assert.equal(own.statusCode,200,own.body);
  assert.equal(own.headers['cache-control'],'no-store');
  assert.equal(own.json().items[0].lastFour,'3456');
  assert.equal(own.json().items[0].bankBranch,'Synthetic Main Branch');
  assert.deepEqual(own.json().items[0].verificationHistory.map(e=>[e.event,e.version]),[['bank_account.add',1]]);
  assert.equal(own.json().items[0].verificationHistoryHasMore,false);
  assert.doesNotMatch(own.body,/0331234567890123/);
  assert.deepEqual((await other('GET','/api/v1/me/bank-accounts')).json().items,[]);

  for(const url of ['/api/v1/staff/bank-accounts','/api/v1/staff/bank-accounts/'+id,'/api/v1/staff/bank-accounts/'+id+'/proof']){
   assert.equal((await reviewer('GET',url)).statusCode,403,url);
   assert.equal((await party('GET',url)).statusCode,403,url);
  }
  const queue=await finance('GET','/api/v1/staff/bank-accounts');assert.equal(queue.statusCode,200,queue.body);
  assert.ok(queue.json().items.some(x=>x.id===id));assert.doesNotMatch(queue.body,/0331234567890123/);
  const detail=await finance('GET','/api/v1/staff/bank-accounts/'+id);assert.equal(detail.statusCode,200,detail.body);
  assert.equal(detail.json().iban,'AE070331234567890123456');assert.equal(detail.json().accountNumber,null);assert.equal(detail.json().bankBranch,'Synthetic Main Branch');
  const proof=await finance('GET','/api/v1/staff/bank-accounts/'+id+'/proof');
  assert.equal(proof.statusCode,200,proof.body);assert.deepEqual(proof.rawPayload,pdf);

  const decide=body=>finance('POST','/api/v1/staff/bank-accounts/'+id+'/decision',body);
  assert.equal((await decide({version:9,action:'verify',reason:'stale'})).json().code,'stale_bank_account');
  const verified=await decide({version:1,action:'verify',reason:'Matches statement'});
  assert.equal(verified.json().status,'verified',verified.body);
  assert.equal((await party('GET','/api/v1/me/withdrawals/options')).json().banks.length,1);
  const preference='/api/v1/me/bank-accounts/'+id+'/default';
  assert.equal((await other('POST',preference,{version:2})).statusCode,404);
  assert.equal((await finance('POST',preference,{version:2})).statusCode,403);
  assert.equal((await party('POST',preference,{version:1})).json().code,'stale_bank_account');
  const selected=await party('POST',preference,{version:2});
  assert.equal(selected.statusCode,200,selected.body);
  assert.equal(selected.headers['cache-control'],'no-store');
  assert.deepEqual(selected.json(),{id,version:2,isDefault:true,replayed:false});
  assert.equal((await party('POST',preference,{version:2})).json().replayed,true);
  assert.equal((await party('GET','/api/v1/me/bank-accounts')).json().items[0].isDefault,true);
  const options=(await party('GET','/api/v1/me/withdrawals/options')).json().banks;
  assert.equal(options[0].is_default,true);
  assert.equal(options[0].version,2);
  assert.equal((await pool.query("SELECT count(*)::int n FROM audit_logs WHERE entity_id=$1 AND action='bank_account.set_default'",[id])).rows[0].n,1);

  assert.equal((await other('POST','/api/v1/me/bank-accounts/'+id+'/remove',{version:2})).statusCode,404);
  const removed=await party('POST','/api/v1/me/bank-accounts/'+id+'/remove',{version:2});
  assert.equal(removed.statusCode,200,removed.body);
  assert.deepEqual((await party('GET','/api/v1/me/bank-accounts')).json().items,[]);
  const archiveUrl='/api/v1/me/bank-accounts/history';
  const archive=await party('GET',archiveUrl);
  assert.equal(archive.statusCode,200,archive.body);
  assert.equal(archive.headers['cache-control'],'no-store');
  const archived=archive.json().items;
  assert.deepEqual(archived.map(e=>e.event),['bank_account.remove','bank_account.verify','bank_account.add']);
  assert.ok(archived.every(e=>e.accountId===id&&!e.currentlyActive));
  assert.deepEqual(Object.keys(archived[0]).sort(),['accountId','currentBankName','currentLastFour','currentlyActive','event','id','recordedAt','version']);
  assert.equal((await other('GET',archiveUrl+'?before='+archived[0].id)).statusCode,404);
  assert.deepEqual((await other('GET',archiveUrl)).json().items,[]);
  assert.equal((await finance('GET',archiveUrl)).statusCode,403);
  assert.equal((await party('GET',archiveUrl+'?before=invalid')).statusCode,400);
  const again=await party('POST','/api/v1/me/bank-accounts',account);
  assert.equal(again.json().status,'pending',again.body);assert.equal(again.json().id,id);
  const rejected=await decide({version:again.json().version,action:'reject',reason:'Synthetic mismatch'});
  assert.equal(rejected.json().status,'rejected',rejected.body);
  assert.equal((await party('GET','/api/v1/me/withdrawals/options')).json().banks.length,0);
  assert.equal((await party('POST','/api/v1/me/bank-accounts',account)).json().code,'fresh_bank_proof_required');
  const fresh=await party('POST','/api/v1/me/documents',{documentType:'bank_proof',mimeType:'application/pdf',filename:'corrected.pdf',base64:pdf.toString('base64')});
  assert.equal(fresh.statusCode,201,fresh.body);
  const resubmitted=await party('POST','/api/v1/me/bank-accounts',{...account,bankBranch:'Corrected Branch',proofDocumentVersionId:fresh.json().documentVersionId});
  assert.equal(resubmitted.json().status,'pending',resubmitted.body);
  const current=await party('GET','/api/v1/me/bank-accounts');
  assert.equal(current.statusCode,200,current.body);
  const events=current.json().items[0].verificationHistory;
  assert.deepEqual(events.map(e=>e.event),['bank_account.resubmit','bank_account.reject','bank_account.resubmit','bank_account.remove','bank_account.verify','bank_account.add']);
  assert.deepEqual(events.map(e=>e.version),[6,5,4,3,2,1]);
  for(const e of events)assert.deepEqual(Object.keys(e).sort(),['event','recordedAt','version']);
  assert.ok(!JSON.stringify(events).includes('Synthetic mismatch'));
  assert.equal(current.json().items[0].decisionReason,null);
  assert.equal(current.json().items[0].bankBranch,'Corrected Branch');
  assert.equal(current.json().items[0].verificationHistoryHasMore,false);
  assert.equal(current.json().items[0].isDefault,false);
  assert.equal((await party('POST',preference,{version:6})).json().code,'stale_bank_account');
  const verifiedAgain=await decide({version:6,action:'verify',reason:'Corrected synthetic statement'});
  assert.equal(verifiedAgain.statusCode,200,verifiedAgain.body);
  const firstDefault=await party('POST',preference,{version:7});
  assert.equal(firstDefault.statusCode,200,firstDefault.body);
  const next=await party('POST','/api/v1/me/bank-accounts',{...account,iban:undefined,accountNumber:'TEST9876'});
  assert.equal(next.statusCode,201,next.body);
  const nextId=next.json().id;
  assert.equal((await finance('POST','/api/v1/staff/bank-accounts/'+nextId+'/decision',{version:1,action:'verify',reason:'Second synthetic account'})).statusCode,200);
  const nextPreference='/api/v1/me/bank-accounts/'+nextId+'/default';
  const both=await Promise.all([party('POST',preference,{version:7}),party('POST',nextPreference,{version:2})]);
  assert.deepEqual(both.map(x=>x.statusCode),[200,200],both.map(x=>x.body).join());
  assert.equal((await party('POST',nextPreference,{version:2})).statusCode,200);
  const defaults=(await party('GET','/api/v1/me/bank-accounts')).json().items;
  assert.deepEqual(defaults.filter(x=>x.isDefault).map(x=>x.id),[nextId]);
  assert.equal(defaults.find(x=>x.id===id).version,7);
  assert.equal(defaults.find(x=>x.id===nextId).version,2);
  // Synthetic archive-only fixtures in this isolated test party; no financial postings.
  await pool.query(`WITH added AS (
   INSERT INTO party_bank_accounts(party_id,bank_country_id,bank_name,account_holder_name,account_number_encrypted,iban_encrypted,account_fingerprint,account_last_four,encryption_key_id,verification_status,is_active)
   SELECT b.party_id,b.bank_country_id,'Archive fixture','Synthetic',b.account_number_encrypted,b.iban_encrypted,md5(b.id::text||s::text),'9876',b.encryption_key_id,'pending',false
   FROM party_bank_accounts b CROSS JOIN generate_series(1,51) s WHERE b.id=$1 RETURNING id
  )
  INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  SELECT p.user_id,'user','bank_account.add','party_bank_account',a.id,jsonb_build_object('version',1)
  FROM added a JOIN party_bank_accounts b ON b.id=$1 JOIN parties p ON p.id=b.party_id`,[id]);
  const page1=(await party('GET',archiveUrl)).json();
  assert.equal(page1.items.length,50);
  assert.equal(page1.nextCursor,page1.items[49].id);
  const page2=(await party('GET',archiveUrl+'?before='+page1.nextCursor)).json();
  assert.ok(page2.items.length>0&&page2.items.length<50);
  assert.equal(page2.nextCursor,null);
  assert.equal(new Set([...page1.items,...page2.items].map(e=>e.id)).size,page1.items.length+page2.items.length);
  assert.ok([...page1.items,...page2.items].some(e=>e.event==='bank_account.remove'));
  assert.ok(![...page1.items,...page2.items].some(e=>e.event==='bank_account.set_default'));
  assert.deepEqual((await other('GET','/api/v1/me/bank-accounts')).json().items,[]);
  const uploadOther=()=>other('POST','/api/v1/me/documents',{documentType:'bank_proof',mimeType:'application/pdf',filename:'return.pdf',base64:pdf.toString('base64')});
  const proof1=await uploadOther();assert.equal(proof1.statusCode,201,proof1.body);
  const ownOther={...account,proofDocumentVersionId:proof1.json().documentVersionId};
  const original=await other('POST','/api/v1/me/bank-accounts',ownOther);assert.equal(original.statusCode,201,original.body);
  const otherId=original.json().id,decision='/api/v1/staff/bank-accounts/'+otherId+'/decision';
  assert.equal((await other('POST',decision,{version:1,action:'return',reason:'self'})).statusCode,403);
  const returned=await finance('POST',decision,{version:1,action:'return',reason:'Provide updated proof'});
  assert.equal(returned.statusCode,200,returned.body);
  assert.equal(returned.json().status,'returned');
  assert.equal((await finance('POST',decision,{version:1,action:'verify',reason:'stale'})).statusCode,409);
  assert.equal((await other('GET','/api/v1/me/withdrawals/options')).json().banks.length,0);
  assert.ok((await finance('GET','/api/v1/staff/bank-accounts?status=returned')).json().items.some(x=>x.id===otherId));
  assert.equal((await other('POST','/api/v1/me/bank-accounts',ownOther)).json().code,'fresh_bank_proof_required');
  const proof2=await uploadOther();assert.equal(proof2.statusCode,201,proof2.body);
  const corrected=await other('POST','/api/v1/me/bank-accounts',{...ownOther,proofDocumentVersionId:proof2.json().documentVersionId});
  assert.deepEqual(corrected.json(),{id:otherId,status:'pending',version:3,replayed:false});
  assert.deepEqual((await other('GET',archiveUrl)).json().items.map(e=>e.event),['bank_account.resubmit','bank_account.return','bank_account.add']);
  assert.equal((await other('GET','/api/v1/me/withdrawals/options')).json().banks.length,0);
  assert.equal((await finance('POST',decision,{version:3,action:'verify',reason:'Corrected proof'})).statusCode,200);
  assert.equal((await other('GET','/api/v1/me/withdrawals/options')).json().banks.length,1);
 }finally{await app.close();if(runtime!==pool)await runtime.end();await pool.end();await rm(root,{recursive:true,force:true})}
});
