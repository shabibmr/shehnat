import test from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';
import {mkdtemp,writeFile,chmod,rm} from 'node:fs/promises';import {tmpdir} from 'node:os';import {join} from 'node:path';
import {buildApp} from '../dist/app.js';
import {reconcileFinancialLifecycle} from '../dist/financial-lifecycle-reconciliation.js';

test('a recorded bank transfer credits the Wallet only after a second person approves it',{skip:!process.env.DATABASE_URL},async()=>{
 const root=await mkdtemp(join(tmpdir(),'topup-')),scanner=join(root,'scan');
 await writeFile(scanner,'#!/bin/sh\ncat >/dev/null\nexit 0\n');await chmod(scanner,0o700);
 Object.assign(process.env,{KYC_STORAGE_DIR:root,KYC_ENCRYPTION_KEY_HEX:'ef'.repeat(32),KYC_ENCRYPTION_KEY_ID:'topup-test',KYC_CLAMSCAN_PATH:scanner});
 const pool=new Pool({connectionString:process.env.DATABASE_URL});
 const runtime=process.env.RESTRICTED_ONBOARDING_DATABASE_URL?new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL}):pool;
 const run=crypto.randomUUID(),issuer='https://topup-ci.invalid/';
 const cfg={databaseUrl:process.env.DATABASE_URL,issuer,audience:'ci',jwksUrl:issuer+'jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,runtime,async token=>({issuer,subject:token+run,email:token+run+'@example.invalid',emailVerified:true}));
 const as=who=>(method,url,payload,headers={})=>app.inject({method,url,headers:{authorization:'Bearer '+who,...headers},...(payload?{payload}:{})});
 const party=as('party'),maker=as('maker'),checker=as('checker'),owner=as('owner'),reviewer=as('reviewer');
 const base='/api/v1/staff/manual-topups',account='TOPUP-'+run;
 const enable=on=>pool.query("UPDATE system_settings SET value=$1 WHERE key='finance.manual_bank_enabled'",[JSON.stringify(on)]);
 try{
  const country=(await pool.query("SELECT id FROM countries WHERE iso2='AE'")).rows[0].id;
  const registered=await party('POST','/api/v1/auth/register',{firstName:'Synthetic',displayName:'Topup '+run});
  assert.equal(registered.statusCode,201,registered.body);const {partyId}=registered.json();
  await pool.query("UPDATE parties SET kyc_status='approved',kyc_verified_at=now(),date_of_birth='1990-01-01',nationality_id=$1,residence_country_id=$1 WHERE id=$2",[country,partyId]);
  const staffIds={};
  for(const [who,role] of [['maker','finance'],['checker','finance'],['owner','owner'],['reviewer','reviewer']]){
   staffIds[who]=(await pool.query("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'test','staff','active',$2,$3) RETURNING id",[who+run+'@example.invalid',issuer,who+run])).rows[0].id;
   await pool.query('INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code=$2',[staffIds[who],role]);
  }
  await pool.query("INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES($1,'investor','active',$2,now())",[partyId,staffIds.owner]);
  await pool.query('INSERT INTO sale_receiving_accounts(account_ref) VALUES($1)',[account]);

  assert.equal((await reviewer('GET',base)).statusCode,403);
  assert.equal((await party('GET',base+'/options')).statusCode,403);
  const pdf=Buffer.from('%PDF-1.7 synthetic transfer advice');
  const upload={partyId,filename:'advice.pdf',mimeType:'application/pdf',base64:pdf.toString('base64')};
  assert.equal((await maker('POST',base+'/proof',upload)).json().code,'financial_execution_disabled');
  await enable(true);
  assert.equal((await maker('GET',base+'/options')).json().enabled,true);
  const found=await maker('GET',base+'/parties?q='+encodeURIComponent('topup '+run));
  assert.deepEqual(found.json().items.map(x=>[x.id,x.blockedReason]),[[partyId,null]],found.body);

  const proof=await maker('POST',base+'/proof',upload);assert.equal(proof.statusCode,201,proof.body);
  const entry={partyId,amountCents:'2500000',receivingAccountRef:account,bankReference:'TRX-1',payerName:'Synthetic',receivedOn:'2026-12-01',proofDocumentVersionId:proof.json().documentVersionId};
  assert.equal((await maker('POST',base,entry)).json().code,'idempotency_key_required');
  const key={'idempotency-key':'key-'+run};
  const recorded=await maker('POST',base,entry,key);assert.equal(recorded.statusCode,201,recorded.body);
  const {id}=recorded.json();
  assert.equal((await maker('POST',base,entry,key)).statusCode,200);
  assert.equal((await maker('POST',base,{...entry,amountCents:'1'},key)).json().code,'stale_topup');

  const list=await checker('GET',base);assert.ok(list.json().items.some(x=>x.id===id&&x.amountCents==='2500000'),list.body);
  const detail=await checker('GET',base+'/'+id);assert.equal(detail.statusCode,200,detail.body);
  assert.equal(detail.json().ownerApprovalRequired,true);assert.equal(detail.json().canApprove,false);
  assert.equal((await maker('GET',base+'/'+id)).json().recordedByYou,true);
  assert.deepEqual((await checker('GET',base+'/'+id+'/proof')).rawPayload,pdf);
  const balance=async()=>(await party('GET','/api/v1/me/wallet')).json().walletBalanceCents;
  assert.equal(await balance(),'0');
  // A pending staff record is not a posted payment request; do not expose proof or infer receipt.
  const pendingHistory=await party('GET','/api/v1/me/wallet/top-ups');
  assert.equal(pendingHistory.statusCode,200,pendingHistory.body);
  assert.deepEqual(pendingHistory.json().items,[]);
  assert.equal(pendingHistory.json().initiationEnabled,false);

  const decide=(who,body)=>who('POST',base+'/'+id+'/decision',body.action==='approve'?{payerNameConfirmed:true,...body}:body);
  assert.equal((await owner('POST',base+'/'+id+'/decision',{version:1,action:'approve'})).json().code,'payer_confirmation_required');
  assert.equal((await decide(maker,{version:1,action:'approve'})).json().code,'independent_approval_required');
  assert.equal((await decide(checker,{version:1,action:'approve'})).json().code,'owner_approval_required');
  assert.equal((await decide(owner,{version:1,action:'reject'})).json().code,'invalid_request');
  await enable(false);
  assert.equal((await decide(owner,{version:1,action:'approve'})).json().code,'financial_execution_disabled');
  assert.equal(await balance(),'0');
  await enable(true);
  // Two approvals at once post once.
  const both=await Promise.all([decide(owner,{version:1,action:'approve'}),decide(owner,{version:1,action:'approve'})]);
  assert.deepEqual(both.map(r=>r.statusCode),[200,200],both.map(r=>r.body).join());
  assert.deepEqual(both.map(r=>r.json().replayed).sort(),[false,true]);
  assert.equal(await balance(),'2500000');

  // Recover a committed outcome using the existing authorized detail read, even
  // after financial execution is disabled. Do not replay a write to discover it.
  await enable(false);
  const recovered=await owner('GET',base+'/'+id);
  assert.equal(recovered.statusCode,200,recovered.body);
  assert.equal(recovered.headers['cache-control'],'no-store');
  assert.equal(recovered.json().id,id);
  assert.equal(recovered.json().status,'approved');
  assert.equal(recovered.json().canApprove,false);
  assert.equal(await balance(),'2500000');
  await enable(true);

  const history=await party('GET','/api/v1/me/wallet/top-ups');
  assert.equal(history.statusCode,200,history.body);
  assert.equal(history.headers['cache-control'],'no-store');
  assert.deepEqual(history.json().items.map(x=>[x.amount_cents,x.status]),[['2500000','credited']],history.body);
  const posted=(await pool.query('SELECT ledger_transaction_id FROM manual_topups WHERE id=$1',[id])).rows[0].ledger_transaction_id;
  const creditRow=history.json().items[0];
  assert.equal(creditRow.credit_journal_id,posted);
  assert.equal(creditRow.reversal_journal_id,null);
  assert.deepEqual(Object.keys(creditRow).sort(),['amount_cents','created_at','credit_journal_id','currency_code','expires_at','id','reversal_journal_id','status']);
  const statement=await party('GET','/api/v1/me/wallet/transactions');
  assert.ok(statement.json().items.some(x=>x.id===posted&&x.amount_cents==='2500000'),statement.body);
  // A07 own statement download reconciles the real posted credit in one snapshot.
  const today=new Date().toISOString().slice(0,10);
  const period=await party('GET','/api/v1/me/wallet/transactions?from='+today+'&through='+today);
  assert.equal(period.statusCode,200,period.body);
  const statementCsv=await party('GET','/api/v1/me/wallet/statement?from='+today+'&through='+today+'&format=csv');
  assert.equal(statementCsv.statusCode,200,statementCsv.body);assert.equal(statementCsv.headers['cache-control'],'no-store');
  assert.ok(statementCsv.body.includes('"'+posted+'",'),statementCsv.body);
  assert.ok(statementCsv.body.includes('"closing_cents",'+period.json().summary.closingCents),statementCsv.body);
  assert.ok(statementCsv.body.includes('"snapshot","'+period.json().summary.snapshot+'"'),statementCsv.body);
  const statementPdf=await party('GET','/api/v1/me/wallet/statement?from='+today+'&through='+today+'&format=pdf');
  assert.equal(statementPdf.statusCode,200,statementPdf.body);assert.equal(statementPdf.headers['content-type'],'application/pdf');
  assert.ok(statementPdf.rawPayload.toString('latin1').includes('Journal: '+posted));
  assert.equal((await maker('GET','/api/v1/me/wallet/statement?from='+today+'&through='+today+'&format=csv')).statusCode,403);
  const staffHistory=await maker('GET','/api/v1/me/wallet/top-ups');
  assert.equal(staffHistory.statusCode,403);
  assert.equal(staffHistory.headers['cache-control'],'no-store');
  const anonymousHistory=await app.inject({method:'GET',url:'/api/v1/me/wallet/top-ups'});
  assert.equal(anonymousHistory.statusCode,401);
  assert.equal(anonymousHistory.headers['cache-control'],'no-store');
  const other=as('other');
  assert.equal((await other('POST','/api/v1/auth/register',{firstName:'Other',displayName:'Other topup '+run})).statusCode,201);
  assert.deepEqual((await other('GET','/api/v1/me/wallet/top-ups')).json().items,[]);
  const foreignCursor=await other('GET','/api/v1/me/wallet/top-ups?before='+creditRow.id);
  assert.equal(foreignCursor.statusCode,404);
  assert.equal(foreignCursor.headers['cache-control'],'no-store');
  // The worker delivers the notice from the outbox.
  for(;;){
   const claim=(await pool.query('SELECT * FROM outbox_claim_domain_notice(60)')).rows[0];
   if(!claim)break;
   await pool.query('SELECT outbox_dispatch_domain_notice($1,$2)',[claim.id,claim.lease_token]);
  }
  const inbox=await party('GET','/api/v1/me/notifications');
  assert.equal(inbox.json().items.length,1,inbox.body);
  const again=await maker('POST',base+'/proof',upload);
  const duplicate=await maker('POST',base,{...entry,bankReference:' trx-1 ',proofDocumentVersionId:again.json().documentVersionId},{'idempotency-key':'other-'+run});
  assert.equal(duplicate.json().code,'duplicate_bank_reference',duplicate.body);

  // Reversal: a second person approves, and the same transfer may then be recorded again.
  const asked=await maker('POST',base+'/'+id+'/reversal',{reason:'Synthetic wrong entry'});
  assert.equal(asked.statusCode,200,asked.body);
  const reversal=asked.json().id;
  assert.deepEqual((await checker('GET',base+'/reversals')).json().items.filter(x=>x.topupId===id).map(x=>[x.id,x.requestedByYou]),[[reversal,false]]);
  assert.equal((await checker('GET',base+'/'+id+'/reversal')).json().canApprove,false);
  const approve=who=>who('POST',base+'/reversals/'+reversal+'/decision',{version:1,action:'approve'});
  assert.equal((await approve(maker)).json().code,'independent_approval_required');
  assert.equal((await approve(checker)).json().code,'owner_approval_required');
  const reversed=await approve(owner);assert.equal(reversed.json().status,'approved',reversed.body);
  assert.equal(await balance(),'0');
  assert.equal((await maker('GET',base+'?status=approved')).json().items.find(x=>x.id===id).reversed,true);
  const reversedHistory=(await party('GET','/api/v1/me/wallet/top-ups')).json().items;
  assert.deepEqual(reversedHistory.map(x=>x.status),['reversed']);
  const reversalJournal=(await pool.query('SELECT ledger_transaction_id FROM manual_topup_reversals WHERE id=$1',[reversal])).rows[0].ledger_transaction_id;
  assert.equal(reversedHistory[0].credit_journal_id,posted);
  assert.equal(reversedHistory[0].reversal_journal_id,reversalJournal);
  const reversedStatement=await party('GET','/api/v1/me/wallet/transactions');
  assert.ok(reversedStatement.json().items.some(x=>x.id===reversalJournal&&x.amount_cents==='-2500000'),reversedStatement.body);
  assert.equal((await maker('POST',base+'/'+id+'/reversal',{reason:'Again'})).json().code,'topup_not_reversible');
  const redo=await maker('POST',base,{...entry,proofDocumentVersionId:again.json().documentVersionId},{'idempotency-key':'redo-'+run});
  assert.equal(redo.statusCode,201,redo.body);
  assert.equal((await owner('POST',base+'/'+redo.json().id+'/decision',{version:1,action:'approve',payerNameConfirmed:true})).statusCode,200);
  assert.equal(await balance(),'2500000');
  const redoJournal=(await pool.query('SELECT ledger_transaction_id FROM manual_topups WHERE id=$1',[redo.json().id])).rows[0].ledger_transaction_id;
  const finalHistory=(await party('GET','/api/v1/me/wallet/top-ups')).json().items;
  assert.equal(finalHistory.length,2);
  const originalRow=finalHistory.find(row=>row.id===creditRow.id);
  const redoRow=finalHistory.find(row=>row.id!==creditRow.id);
  assert.deepEqual([originalRow.status,originalRow.credit_journal_id,originalRow.reversal_journal_id],['reversed',posted,reversalJournal]);
  assert.deepEqual([redoRow.status,redoRow.credit_journal_id,redoRow.reversal_journal_id],['credited',redoJournal,null]);
  assert.notEqual(redoJournal,posted);
  assert.notEqual(redoJournal,reversalJournal);
  // Neither the reversed credit nor the live one is reported as an illegal adapter post.
  const {exceptions}=await reconcileFinancialLifecycle(pool,200);
  const mine=(await pool.query(`SELECT r.id request,p.id payment FROM payment_requests r JOIN payment_transactions p ON p.payment_request_id=r.id WHERE r.party_id=$1`,[partyId])).rows.flatMap(x=>[x.request,x.payment]);
  assert.equal(mine.length,4);
  assert.deepEqual(exceptions.filter(x=>mine.includes(x.entity_id)||[id,redo.json().id].includes(x.entity_id)),[]);

  // Audit the exact approved owner boundary, not only an obviously large top-up.
  // Reuse the existing proof and command workflow with distinct synthetic references.
  const initialBalance=BigInt(await balance());
  for(const [amount,ownerRequired] of [['999999',false],['1000000',true]]){
   const boundaryProof=await maker('POST',base+'/proof',upload);
   assert.equal(boundaryProof.statusCode,201,boundaryProof.body);
   const created=await maker('POST',base,{...entry,amountCents:amount,bankReference:'BOUNDARY-'+amount,proofDocumentVersionId:boundaryProof.json().documentVersionId},{'idempotency-key':'boundary-'+amount+'-'+run});
   assert.equal(created.statusCode,201,created.body);
   const boundaryId=created.json().id;
   const read=await checker('GET',base+'/'+boundaryId);
   assert.equal(read.json().ownerApprovalRequired,ownerRequired);
   assert.equal(read.json().canApprove,!ownerRequired);
   assert.equal(await balance(),initialBalance.toString());
   const decision={version:1,action:'approve',payerNameConfirmed:true};
   assert.equal((await maker('POST',base+'/'+boundaryId+'/decision',decision)).json().code,'independent_approval_required');
   if(ownerRequired){
    assert.equal((await checker('POST',base+'/'+boundaryId+'/decision',decision)).json().code,'owner_approval_required');
    assert.equal(await balance(),initialBalance.toString());
   }
   const approver=ownerRequired?owner:checker;
   const approverId=ownerRequired?staffIds.owner:staffIds.checker;
   const accepted=await approver('POST',base+'/'+boundaryId+'/decision',decision);
   assert.equal(accepted.statusCode,200,accepted.body);
   assert.equal(await balance(),(initialBalance+BigInt(amount)).toString());
   const stored=(await pool.query('SELECT recorded_by,decided_by,payer_name_confirmed,status FROM manual_topups WHERE id=$1',[boundaryId])).rows[0];
   assert.deepEqual(stored,{recorded_by:staffIds.maker,decided_by:approverId,payer_name_confirmed:true,status:'approved'});
   const actions=(await pool.query("SELECT actor_id,action FROM audit_logs WHERE entity_type='manual_topup' AND entity_id=$1 AND action IN ('manual_topup.record','manual_topup.approve') ORDER BY action",[boundaryId])).rows;
   assert.deepEqual(actions,[{actor_id:approverId,action:'manual_topup.approve'},{actor_id:staffIds.maker,action:'manual_topup.record'}]);
   const correction=await maker('POST',base+'/'+boundaryId+'/reversal',{reason:'Synthetic threshold acceptance'});
   assert.equal(correction.statusCode,200,correction.body);
   const correctionId=correction.json().id;
   if(ownerRequired){
    assert.equal((await checker('POST',base+'/reversals/'+correctionId+'/decision',{version:1,action:'approve'})).json().code,'owner_approval_required');
    assert.equal(await balance(),(initialBalance+BigInt(amount)).toString());
   }
   const corrected=await approver('POST',base+'/reversals/'+correctionId+'/decision',{version:1,action:'approve'});
   assert.equal(corrected.statusCode,200,corrected.body);
   assert.equal(await balance(),initialBalance.toString());
  }
 }finally{await enable(false);await app.close();if(runtime!==pool)await runtime.end();await pool.end();await rm(root,{recursive:true,force:true})}
});

test('an investor proof does not credit the wallet until a different person approves it',{skip:!process.env.DATABASE_URL},async()=>{
 const root=await mkdtemp(join(tmpdir(),'fund-')),scanner=join(root,'scan');
 await writeFile(scanner,'#!/bin/sh\ncat >/dev/null\nexit 0\n');await chmod(scanner,0o700);
 Object.assign(process.env,{KYC_STORAGE_DIR:root,KYC_ENCRYPTION_KEY_HEX:'ef'.repeat(32),KYC_ENCRYPTION_KEY_ID:'fund-test',KYC_CLAMSCAN_PATH:scanner});
 const pool=new Pool({connectionString:process.env.DATABASE_URL});
 const runtime=process.env.RESTRICTED_ONBOARDING_DATABASE_URL?new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL}):pool;
 const run=crypto.randomUUID(),issuer='https://fund-ci.invalid/';
 const cfg={databaseUrl:process.env.DATABASE_URL,issuer,audience:'ci',jwksUrl:issuer+'jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,runtime,async token=>({issuer,subject:token+run,email:token+run+'@example.invalid',emailVerified:true}));
 const as=who=>(method,url,payload,headers={})=>app.inject({method,url,headers:{authorization:'Bearer '+who,...headers},...(payload?{payload}:{})});
 const party=as('party'),maker=as('maker'),checker=as('checker'),owner=as('owner');
 const base='/api/v1/staff/manual-topups',account='FUND-'+run,customerKey='fund-'+run;
 const enable=on=>pool.query("UPDATE system_settings SET value=$1 WHERE key='finance.manual_bank_enabled'",[JSON.stringify(on)]);
 const unpublish=()=>pool.query('UPDATE sale_receiving_accounts SET customer_funding=false WHERE account_ref=$1',[account]);
 try{
  const already=await pool.query('SELECT account_ref FROM sale_receiving_accounts WHERE customer_funding AND is_active');
  assert.equal(already.rows.length,0,'a customer funding account is already published');
  const country=(await pool.query("SELECT id FROM countries WHERE iso2='AE'")).rows[0].id;
  const registered=await party('POST','/api/v1/auth/register',{firstName:'Synthetic',displayName:'Fund '+run});
  assert.equal(registered.statusCode,201,registered.body);const {partyId}=registered.json();
  await pool.query("UPDATE parties SET kyc_status='approved',kyc_verified_at=now(),date_of_birth='1990-01-01',nationality_id=$1,residence_country_id=$1 WHERE id=$2",[country,partyId]);
  const staffIds={};
  for(const [who,role] of [['maker','finance'],['checker','finance'],['owner','owner']]){
   staffIds[who]=(await pool.query("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'test','staff','active',$2,$3) RETURNING id",[who+run+'@example.invalid',issuer,who+run])).rows[0].id;
   await pool.query('INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code=$2',[staffIds[who],role]);
  }
  await pool.query("INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES($1,'investor','active',$2,now())",[partyId,staffIds.owner]);
  await pool.query('INSERT INTO sale_receiving_accounts(account_ref) VALUES($1)',[account]);
  const balance=async()=>(await party('GET','/api/v1/me/wallet')).json().walletBalanceCents;
  const requests=async()=>(await pool.query('SELECT count(*)::int AS n FROM investor_funding_requests WHERE party_id=$1',[partyId])).rows[0].n;
  const credits=async()=>(await pool.query("SELECT count(*)::int AS n FROM payment_requests WHERE party_id=$1 AND status='credited'",[partyId])).rows[0].n;
  const pdf=Buffer.from('%PDF-1.7 synthetic transfer advice');
  assert.equal(await balance(),'0');
  await enable(false);
  assert.equal((await party('POST','/api/v1/me/wallet/top-ups',{amountCents:'2500'},{'idempotency-key':customerKey})).json().code,'financial_execution_disabled');
  assert.equal(await requests(),0);
  await enable(true);
  const hidden=await party('GET','/api/v1/me/wallet/top-ups');
  assert.equal(hidden.json().initiationEnabled,false,hidden.body);
  assert.deepEqual(hidden.json().items,[]);
  assert.equal((await party('POST','/api/v1/me/wallet/top-ups',{amountCents:'2500'},{'idempotency-key':customerKey})).json().code,'instructions_unavailable');
  assert.equal(await requests(),0);
  assert.equal(await credits(),0);
  await pool.query("SELECT public.operator_publish_customer_funding($1,$2,'Synthetic Beneficiary','Example Bank','000123456789',NULL,'synthetic publish')",[staffIds.owner,account]);
  const open=await party('GET','/api/v1/me/wallet/top-ups');
  assert.equal(open.json().initiationEnabled,true,open.body);
  assert.equal(open.json().unavailableReason,'manual_bank_awaiting_staff_verification');
  assert.equal(open.json().instructions.accountNumber,'000123456789');
  assert.equal(open.json().instructions.accountRef,undefined);
  assert.equal((await party('POST','/api/v1/me/wallet/top-ups',{amountCents:'2500'})).json().code,'idempotency_key_required');
  const created=await party('POST','/api/v1/me/wallet/top-ups',{amountCents:'2500'},{'idempotency-key':customerKey});
  assert.equal(created.statusCode,201,created.body);
  const reference=created.json().paymentReference;
  assert.match(reference,/^SN[0-9A-F]{16}$/);
  assert.equal(created.json().status,'awaiting_proof');
  assert.equal(created.json().instructions.beneficiaryName,'Synthetic Beneficiary');
  assert.equal(created.json().instructions.accountRef,undefined);
  assert.equal(await balance(),'0');
  assert.equal(await credits(),0);
  await enable(false);
  const replay=await party('POST','/api/v1/me/wallet/top-ups',{amountCents:'2500'},{'idempotency-key':customerKey});
  assert.equal(replay.statusCode,200,replay.body);
  assert.equal(replay.json().replayed,true);
  assert.equal(replay.json().id,created.json().id);
  await enable(true);
  assert.equal((await party('POST','/api/v1/me/wallet/top-ups',{amountCents:'2600'},{'idempotency-key':customerKey})).json().code,'stale_funding_request');
  const proof=await party('POST','/api/v1/me/wallet/top-ups/'+created.json().id+'/proof',{filename:'advice.pdf',mimeType:'application/pdf',base64:pdf.toString('base64')});
  assert.equal(proof.statusCode,201,proof.body);
  assert.deepEqual(proof.json(),{id:created.json().id,status:'awaiting_review',replayed:false});
  assert.equal((await party('POST','/api/v1/me/wallet/top-ups/'+created.json().id+'/proof',{filename:'advice.pdf',mimeType:'application/pdf',base64:pdf.toString('base64')})).json().code,'proof_already_uploaded');
  assert.equal(await balance(),'0');
  assert.equal(await credits(),0);
  const waiting=(await party('GET','/api/v1/me/wallet/top-ups')).json();
  assert.equal(waiting.items.length,1);
  assert.equal(waiting.items[0].status,'review');
  assert.equal(waiting.items[0].payment_reference,reference);
  assert.equal(waiting.items[0].credit_journal_id,null);
  const queue=await maker('GET',base+'/funding-requests');
  const item=queue.json().items.find(row=>row.id===created.json().id);
  assert.ok(item,queue.body);
  assert.equal(item.amountCents,'2500');
  assert.equal(item.paymentReference,reference);
  assert.equal(item.receivingAccountRef,account);
  assert.equal(item.proofMimeType,'application/pdf');
  assert.deepEqual((await maker('GET',base+'/funding-requests/'+item.id+'/proof')).rawPayload,pdf);
  const entry={partyId,amountCents:'2499',receivingAccountRef:account,bankReference:reference,payerName:'Synthetic',receivedOn:'2026-12-01',proofDocumentVersionId:item.proofDocumentVersionId};
  assert.equal((await maker('POST',base,entry,{'idempotency-key':'short-'+run})).json().code,'invalid_topup_proof');
  const recorded=await maker('POST',base,{...entry,amountCents:'2500'},{'idempotency-key':'record-'+run});
  assert.equal(recorded.statusCode,201,recorded.body);
  assert.equal(await balance(),'0');
  assert.equal(await credits(),0);
  const gone=await maker('GET',base+'/funding-requests');
  assert.equal(gone.json().items.some(row=>row.id===created.json().id),false);
  const topupId=recorded.json().id;
  const decision={version:1,action:'approve',payerNameConfirmed:true};
  assert.equal((await maker('POST',base+'/'+topupId+'/decision',decision)).json().code,'independent_approval_required');
  const accepted=await checker('POST',base+'/'+topupId+'/decision',decision);
  assert.equal(accepted.statusCode,200,accepted.body);
  assert.equal(await balance(),'2500');
  assert.equal((await checker('POST',base+'/'+topupId+'/decision',decision)).json().replayed,true);
  assert.equal(await balance(),'2500');
  assert.equal(await credits(),1);
  const journals=(await pool.query('SELECT ledger_transaction_id,bank_ledger_transaction_id FROM manual_topups WHERE id=$1',[topupId])).rows[0];
  assert.notEqual(journals.ledger_transaction_id,journals.bank_ledger_transaction_id);
  const pair=(await pool.query('SELECT coalesce(sum(amount_cents),0)::bigint::text AS s FROM ledger_entries WHERE transaction_id=ANY($1::uuid[])',[[journals.ledger_transaction_id,journals.bank_ledger_transaction_id]])).rows[0].s;
  assert.equal(pair,'0');
  const bank=(await pool.query("SELECT coalesce(sum(b.balance_cents),0)::bigint::text AS s FROM ledger_balances b JOIN ledger_accounts a ON a.id=b.account_id WHERE a.code=$1 AND a.kind='bank'",['bank:'+account])).rows[0].s;
  assert.equal(bank,'0');
  const external=(await pool.query("SELECT coalesce(sum(e.amount_cents),0)::bigint::text AS s FROM ledger_entries e JOIN ledger_accounts a ON a.id=e.account_id WHERE e.transaction_id=$1 AND a.code='external:clearing'",[journals.bank_ledger_transaction_id])).rows[0].s;
  assert.equal(external,'-2500');
  const done=(await party('GET','/api/v1/me/wallet/top-ups')).json();
  assert.equal(done.items.length,1);
  assert.deepEqual(Object.keys(done.items[0]).sort(),['amount_cents','created_at','credit_journal_id','currency_code','expires_at','id','reversal_journal_id','status']);
  assert.equal(done.items[0].status,'credited');
  assert.equal(done.items[0].credit_journal_id,journals.ledger_transaction_id);
  assert.equal(done.items[0].reversal_journal_id,null);
  const {exceptions}=await reconcileFinancialLifecycle(pool,200);
  const mine=(await pool.query('SELECT r.id request,p.id payment FROM payment_requests r JOIN payment_transactions p ON p.payment_request_id=r.id WHERE r.party_id=$1',[partyId])).rows.flatMap(x=>[x.request,x.payment]);
  assert.deepEqual(exceptions.filter(x=>mine.includes(x.entity_id)||x.entity_id===topupId),[]);
 }finally{await unpublish();await enable(false);await app.close();if(runtime!==pool)await runtime.end();await pool.end();await rm(root,{recursive:true,force:true})}
});
