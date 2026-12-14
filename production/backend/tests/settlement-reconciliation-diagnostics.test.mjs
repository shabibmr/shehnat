import {test} from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {readSettlementReconciliationDiagnostics} from '../dist/settlement-reconciliation-diagnostics.js';

const id=n=>'00000000-0000-7000-8000-'+String(n).padStart(12,'0');

test('settlement diagnostics keep bounded tuple pagination and never certify posting',async()=>{
 const calls=[];
 const rows=[{settlement_id:id(1),settlement_version_id:id(2),status:'posted',reason:'posted_distribution_journal_mismatch'},
 {settlement_id:id(1),settlement_version_id:id(2),status:'posted',reason:'posting_requires_separate_acceptance'}];
 const client={async query(sql,args){calls.push({sql,args});return {rows:args.length===1?rows:rows.slice(1)}}};
 const first=await readSettlementReconciliationDiagnostics(client,1);
 assert.equal(first.truncated,true);
 assert.equal(first.postingCertified,false);
 assert.deepEqual(first.exceptions,[rows[0]]);
 const second=await readSettlementReconciliationDiagnostics(client,1,rows[0]);
 assert.deepEqual(second.exceptions,[rows[1]]);
 assert.equal(second.truncated,false);
 assert.deepEqual(calls[1].args,[2,id(1),id(2),rows[0].reason]);
 await assert.rejects(readSettlementReconciliationDiagnostics(client,201),/invalid limit/);
});

// Synthetic isolated relation fixtures execute the actual diagnostic SQL on PostgreSQL.
// Production settlement guards, grants, tables and financial settings are untouched.
// This is structural query coverage, NOT a real settlement execution fixture.
test('PostgreSQL: missing draft allocation and equal-total wrong-destination journal are diagnosed',{skip:!process.env.DATABASE_URL},async()=>{
 const pool=new Pool({connectionString:process.env.DATABASE_URL});
 const c=await pool.connect();
 try{
  await c.query('BEGIN');
  await c.query(`
   CREATE TEMP TABLE settlements(id uuid,listing_id uuid,status text,current_revision int,approved_version_id uuid,ledger_transaction_id uuid,listing_version_id uuid,posted_at timestamptz);
   CREATE TEMP TABLE settlement_versions(id uuid,settlement_id uuid,revision int,escrow_balance_cents bigint,listing_id uuid);
   CREATE TEMP TABLE settlement_validation(settlement_version_id uuid,allocation_totals_match bool,distribution_total_matches bool,category_totals_match bool);
   CREATE TEMP TABLE contributions(id uuid,listing_id uuid,amount_cents bigint);
   CREATE TEMP TABLE contribution_refunds(contribution_id uuid);
   CREATE TEMP TABLE settlement_allocations(settlement_version_id uuid,contribution_id uuid,capital_cents bigint,profit_loss_cents bigint,payout_cents bigint);
   CREATE TEMP TABLE settlement_distributions(settlement_version_id uuid,destination_account_id uuid,amount_cents bigint);
   CREATE TEMP TABLE ledger_accounts(id uuid,listing_id uuid,kind text);
   CREATE TEMP TABLE ledger_entries(transaction_id uuid,account_id uuid,amount_cents bigint);
   CREATE TEMP TABLE ledger_transactions(id uuid,status text,reverses_transaction_id uuid,kind text);
   CREATE TEMP TABLE settlement_v11_execution_receipts(diagnostic_id uuid,listing_id uuid,settlement_id uuid,settlement_version_id uuid,candidate_hash text,plan_hash text,journal_id uuid,zero_distribution bool,executed_at timestamptz);
   CREATE TEMP TABLE settlement_v11_financial_decisions(diagnostic_id uuid,listing_id uuid,listing_version_id uuid,candidate_hash text,plan_hash text,decision text,plan jsonb);
  `);
  await c.query("INSERT INTO pg_temp.settlements VALUES($1,$2,'draft',1,NULL,NULL),($3,$4,'posted',1,$5,$6)",[id(1),id(2),id(3),id(4),id(5),id(6)]);
  await c.query("INSERT INTO pg_temp.settlement_versions VALUES($1,$2,1,100),($3,$4,1,9007199254740993)",[id(7),id(1),id(5),id(3)]);
  await c.query("INSERT INTO pg_temp.settlement_validation VALUES($1,true,true,true),($2,true,true,true)",[id(7),id(5)]);
  await c.query("INSERT INTO pg_temp.contributions VALUES($1,$2,100)",[id(8),id(2)]);
  await c.query("INSERT INTO pg_temp.ledger_accounts VALUES($1,$2,'escrow'),($3,NULL,'wallet'),($4,NULL,'wallet')",[id(9),id(4),id(10),id(11)]);
  await c.query("INSERT INTO pg_temp.settlement_distributions VALUES($1,$2,9007199254740993)",[id(5),id(10)]);
  await c.query("INSERT INTO pg_temp.ledger_transactions VALUES($1,'posted',NULL)",[id(6)]);
  await c.query("INSERT INTO pg_temp.ledger_entries VALUES($1,$2,-9007199254740993),($1,$3,9007199254740993)",[id(6),id(9),id(11)]);
  // Rebind only fixed schema names in the diagnostic SELECT to isolated fixture relations.
  const fixture={query:(sql,args)=>c.query(sql.replaceAll('public.','pg_temp.'),args)};
  const r=await readSettlementReconciliationDiagnostics(fixture,20);
  assert.deepEqual(r.exceptions.map(x=>x.reason),['draft_missing_contribution_allocation','posted_distribution_journal_mismatch','posting_requires_separate_acceptance']);
  assert.equal(r.postingCertified,false);
  const page=await readSettlementReconciliationDiagnostics(fixture,1);
  assert.equal(page.truncated,true);
  const next=await readSettlementReconciliationDiagnostics(fixture,1,page.exceptions[0]);
  assert.equal(next.exceptions[0].reason,'posted_distribution_journal_mismatch');
  await c.query("UPDATE pg_temp.ledger_entries SET account_id=$1 WHERE account_id=$2",[id(10),id(11)]);
  await c.query("INSERT INTO pg_temp.settlement_allocations VALUES($1,$2,100)",[id(7),id(8)]);
  const matched=await readSettlementReconciliationDiagnostics(fixture,20);
  assert.deepEqual(matched.exceptions.map(x=>x.reason),['posting_requires_separate_acceptance']);
  await c.query("INSERT INTO pg_temp.contribution_refunds VALUES($1)",[id(8)]);
  await c.query("INSERT INTO pg_temp.ledger_transactions VALUES($1,'posted',$2)",[id(12),id(6)]);
  const changed=await readSettlementReconciliationDiagnostics(fixture,20);
  assert.deepEqual(changed.exceptions.map(x=>x.reason),['draft_allocation_source_mismatch','posted_journal_reversed','posting_requires_separate_acceptance']);
  // Isolated query fixture only: genuine execution is tested separately.
  const postedAt='2026-12-14T00:00:00Z',candidate='a'.repeat(64),plan='b'.repeat(64);
  await c.query("INSERT INTO pg_temp.settlements VALUES($1,$2,'posted',1,$3,NULL,$4,$5)",[id(20),id(21),id(22),id(23),postedAt]);
  await c.query("INSERT INTO pg_temp.settlement_versions VALUES($1,$2,1,0,$3)",[id(22),id(20),id(21)]);
  await c.query("INSERT INTO pg_temp.settlement_validation VALUES($1,true,true,true)",[id(22)]);
  await c.query("INSERT INTO pg_temp.ledger_accounts VALUES($1,$2,'escrow')",[id(25),id(21)]);
  await c.query("INSERT INTO pg_temp.settlement_allocations VALUES($1,$2,100,-100,0)",[id(22),id(26)]);
  await c.query("INSERT INTO pg_temp.settlement_v11_execution_receipts VALUES($1,$2,$3,$4,$5,$6,NULL,true,$7)",[id(24),id(21),id(20),id(22),candidate,plan,postedAt]);
  await c.query("INSERT INTO pg_temp.settlement_v11_financial_decisions VALUES($1,$2,$3,$4,$5,'approve_settlement',$6::jsonb)",[id(24),id(21),id(23),candidate,plan,JSON.stringify({financialApproval:true,zeroDistribution:true})]);
  const reasons=async()=>(await readSettlementReconciliationDiagnostics(fixture,100)).exceptions.filter(x=>x.settlement_id===id(20)).map(x=>x.reason);
  assert.deepEqual(await reasons(),['posting_requires_separate_acceptance']);
  await c.query("UPDATE pg_temp.settlement_v11_execution_receipts SET plan_hash=$1 WHERE diagnostic_id=$2",['c'.repeat(64),id(24)]);
  assert.deepEqual(await reasons(),['posted_journal_state_mismatch','posted_receipt_identity_mismatch','posting_requires_separate_acceptance']);
  await c.query("UPDATE pg_temp.settlement_v11_execution_receipts SET plan_hash=$1 WHERE diagnostic_id=$2",[plan,id(24)]);
  await c.query("UPDATE pg_temp.settlement_allocations SET payout_cents=1 WHERE settlement_version_id=$1",[id(22)]);
  assert.deepEqual(await reasons(),['posted_journal_state_mismatch','posted_receipt_identity_mismatch','posting_requires_separate_acceptance']);
  await c.query("UPDATE pg_temp.settlement_allocations SET payout_cents=0 WHERE settlement_version_id=$1",[id(22)]);
  await c.query("DELETE FROM pg_temp.settlement_v11_execution_receipts WHERE diagnostic_id=$1",[id(24)]);
  assert.deepEqual(await reasons(),['posted_journal_state_mismatch','posted_receipt_identity_mismatch','posting_requires_separate_acceptance']);
  // A v1.1 monetary journal without its immutable receipt is also incomplete.
  await c.query("UPDATE pg_temp.ledger_transactions SET kind='settlement_v11_distribution' WHERE id=$1",[id(6)]);
  const monetary=(await readSettlementReconciliationDiagnostics(fixture,100)).exceptions.filter(x=>x.settlement_id===id(3)).map(x=>x.reason);
  assert.ok(monetary.includes('posted_receipt_identity_mismatch'));

 }finally{try{await c.query('ROLLBACK')}finally{c.release();await pool.end()}}
});
