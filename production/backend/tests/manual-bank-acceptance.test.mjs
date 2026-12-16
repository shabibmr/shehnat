import test from 'node:test';import assert from 'node:assert/strict';import {Pool} from 'pg';
import {mkdtemp,writeFile,chmod,rm} from 'node:fs/promises';import {tmpdir} from 'node:os';import {join} from 'node:path';
import {buildApp} from '../dist/app.js';

// MB-42 (ADR 0025): simultaneous and repeated commands move money at most once.
test('concurrent manual bank commands post once and never overdraw',{skip:!process.env.DATABASE_URL},async()=>{
 const root=await mkdtemp(join(tmpdir(),'accept-')),scanner=join(root,'scan');
 await writeFile(scanner,'#!/bin/sh\ncat >/dev/null\nexit 0\n');await chmod(scanner,0o700);
 Object.assign(process.env,{KYC_STORAGE_DIR:root,KYC_ENCRYPTION_KEY_HEX:'cd'.repeat(32),KYC_ENCRYPTION_KEY_ID:'accept-test',KYC_CLAMSCAN_PATH:scanner});
 const pool=new Pool({connectionString:process.env.DATABASE_URL});
 const runtime=process.env.RESTRICTED_ONBOARDING_DATABASE_URL?new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL}):pool;
 const run=crypto.randomUUID(),issuer='https://accept-ci.invalid/';
 const cfg={databaseUrl:process.env.DATABASE_URL,issuer,audience:'ci',jwksUrl:issuer+'jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,runtime,async token=>({issuer,subject:token+run,email:token+run+'@example.invalid',emailVerified:true}));
 const as=who=>(method,url,payload,headers={})=>app.inject({method,url,headers:{authorization:'Bearer '+who,...headers},...(payload?{payload}:{})});
 const party=as('party'),maker=as('maker'),checker=as('checker'),other=as('other'),owner=as('owner');
 const enable=on=>pool.query("UPDATE system_settings SET value=$1 WHERE key IN ('finance.manual_bank_enabled','finance.withdrawal_requests_enabled')",[JSON.stringify(on)]);
 // Every reply is a success or a clean refusal; never a server error.
 const together=async(...calls)=>{const out=await Promise.all(calls);for(const r of out)assert.ok(r.statusCode<500,r.body);return out};
 const posted=async(kind,reference)=>(await pool.query('SELECT count(*)::int n FROM ledger_transactions WHERE kind=$1 AND reference=$2',[kind,reference])).rows[0].n;
 const balance=async()=>(await party('GET','/api/v1/me/wallet')).json().walletBalanceCents;
 try{
  const country=(await pool.query("SELECT id FROM countries WHERE iso2='AE'")).rows[0].id;
  const registered=await party('POST','/api/v1/auth/register',{firstName:'Synthetic',displayName:'Accept '+run});
  assert.equal(registered.statusCode,201,registered.body);const {partyId}=registered.json();
  await pool.query("UPDATE parties SET kyc_status='approved',kyc_verified_at=now(),date_of_birth='1990-01-01',nationality_id=$1,residence_country_id=$1 WHERE id=$2",[country,partyId]);
  const staff={};
  for(const [who,role] of [['maker','finance'],['checker','finance'],['other','finance'],['owner','owner']]){
   staff[who]=(await pool.query("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'test','staff','active',$2,$3) RETURNING id",[who+run+'@example.invalid',issuer,who+run])).rows[0].id;
   await pool.query('INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code=$2',[staff[who],role]);
  }
  await pool.query("INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES($1,'investor','active',$2,now())",[partyId,staff.owner]);
  const account='ACCEPT-'+run;
  await pool.query('INSERT INTO sale_receiving_accounts(account_ref) VALUES($1)',[account]);
  const bank=(await pool.query(`INSERT INTO party_bank_accounts(party_id,bank_country_id,bank_name,account_holder_name,account_number_encrypted,account_fingerprint,account_last_four,encryption_key_id,verification_status,verified_by,verified_at)
   VALUES($1,$2,'Synthetic Bank','Synthetic','\\x01',$3,'3456','synthetic','verified',$4,now()) RETURNING id,version`,[partyId,country,run.replaceAll('-','').repeat(2),staff.owner])).rows[0];
  await enable(true);
  const pdf={filename:'proof.pdf',mimeType:'application/pdf',base64:Buffer.from('%PDF-1.7 synthetic').toString('base64')};
  const base='/api/v1/staff/manual-topups';
  const entry=async(who,key,reference)=>{
   const proof=await who('POST',base+'/proof',{partyId,...pdf});assert.equal(proof.statusCode,201,proof.body);
   return {body:{partyId,amountCents:'1000',receivingAccountRef:account,bankReference:reference,payerName:'Synthetic',receivedOn:'2026-12-01',proofDocumentVersionId:proof.json().documentVersionId},headers:{'idempotency-key':key+run}};
  };

  // Two staff record the same bank reference at once, and one replays.
  const a=await entry(maker,'a','SAME-'+run),b=await entry(other,'b','SAME-'+run);
  const recorded=await together(maker('POST',base,a.body,a.headers),other('POST',base,b.body,b.headers),maker('POST',base,a.body,a.headers));
  const ids=new Set(recorded.filter(r=>r.statusCode<300).map(r=>r.json().id));
  assert.equal(ids.size,1,recorded.map(r=>r.body).join());
  const [topup]=ids;

  // Two different approvers at once.
  const approvals=await together(...[checker,owner].map(who=>who('POST',base+'/'+topup+'/decision',{version:1,action:'approve',payerNameConfirmed:true})));
  assert.deepEqual(approvals.map(r=>r.statusCode).sort(),[200,409],approvals.map(r=>r.body).join());
  assert.equal(await posted('wallet_topup',topup),1);
  assert.equal(await balance(),'1000');

  // A second credit, so money is left after the Withdrawals below.
  const c=await entry(maker,'c','NEXT-'+run);
  const second=(await maker('POST',base,c.body,c.headers)).json().id;
  assert.equal((await checker('POST',base+'/'+second+'/decision',{version:1,action:'approve',payerNameConfirmed:true})).statusCode,200);

  const withdrawal=async key=>{
   const res=await party('POST','/api/v1/me/withdrawals/reviewed',{bankAccountId:bank.id,bankVersion:bank.version,amountCents:'600'},{'idempotency-key':key+run});
   assert.equal(res.statusCode,201,res.body);
   const approved=await maker('POST',`/api/v1/staff/withdrawals/${res.json().id}/decision`,{version:1,action:'finance_approve',reason:'Synthetic'});
   assert.equal(approved.statusCode,200,approved.body);
   return res.json().id;
  };

  // A claim races a rejection: exactly one of them wins.
  const raced=await withdrawal('w1');
  const race=await together(
   maker('POST',`/api/v1/staff/withdrawals/${raced}/payout`,{version:2,action:'claim'}),
   owner('POST',`/api/v1/staff/withdrawals/${raced}/decision`,{version:2,action:'reject',reason:'Synthetic'}));
  assert.deepEqual(race.map(r=>r.statusCode).sort(),[200,409],race.map(r=>r.body).join());
  const state=(await pool.query('SELECT w.status,h.status hold FROM withdrawals w JOIN fund_holds h ON h.id=w.fund_hold_id WHERE w.id=$1',[raced])).rows[0];
  assert.ok((state.status==='processing'&&state.hold==='held')||(state.status==='rejected'&&state.hold==='released'),JSON.stringify(state));

  // Two claimants, then two confirmers.
  const paid=await withdrawal('w2'),url=`/api/v1/staff/withdrawals/${paid}/payout`;
  const claims=await together(...[maker,other].map(who=>who('POST',url,{version:2,action:'claim'})));
  assert.deepEqual(claims.map(r=>r.statusCode).sort(),[200,409],claims.map(r=>r.body).join());
  const claimant=claims[0].statusCode===200?maker:other;
  const proof=await claimant('POST',url+'/proof',pdf);assert.equal(proof.statusCode,201,proof.body);
  const sent={version:3,action:'sent',bankReference:'OUT-'+run,sentOn:'2026-12-01',proofDocumentVersionId:proof.json().documentVersionId};
  for(const r of await together(claimant('POST',url,sent),claimant('POST',url,sent)))assert.equal(r.statusCode,200,r.body);
  const confirms=await together(...[checker,owner].map(who=>who('POST',url,{version:4,action:'confirm'})));
  assert.deepEqual(confirms.map(r=>r.statusCode).sort(),[200,409],confirms.map(r=>r.body).join());
  assert.equal(await posted('withdrawal_payout',paid),1);

  // A reversal races a Withdrawal for the same money: the Wallet never goes negative.
  const asked=(await maker('POST',base+'/'+topup+'/reversal',{reason:'Synthetic'})).json().id;
  const before=BigInt(await balance());
  const contest=await together(
   checker('POST',base+'/reversals/'+asked+'/decision',{version:1,action:'approve'}),
   party('POST','/api/v1/me/withdrawals/reviewed',{bankAccountId:bank.id,bankVersion:bank.version,amountCents:String(before)},{'idempotency-key':'all'+run}));
  assert.ok(BigInt(await balance())>=0n);
  assert.equal(contest.filter(r=>r.statusCode<300).length,1,contest.map(r=>r.body).join());
  assert.equal((await pool.query('SELECT coalesce(sum(amount_cents),0)::text n FROM ledger_entries')).rows[0].n,'0');
 }finally{
  await enable(false);
  await app.close();await pool.end();if(runtime!==pool)await runtime.end();await rm(root,{recursive:true,force:true});
 }
});
