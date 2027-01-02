import {randomUUID} from 'node:crypto';
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {test} from 'node:test';
import {Pool} from 'pg';
import {
  capturePreparationEvidence,
  reviewPreparationEvidence,
  captureV11AllocationCandidate,
  reviewV11AllocationCandidate,
} from '../dist/settlement-preparation-evidence.js';

const databaseUrl = process.env.DATABASE_URL;
const restrictedUrl = process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const fundingGates = [
  'finance.shareholder_funding_enabled',
  'finance.internal_funding_enabled',
  'finance.treasury_funding_enabled',
];

function disposablePool(connectionString) {
  const address = new URL(connectionString);
  assert.ok(['localhost', '127.0.0.1', '[::1]'].includes(address.hostname));
  assert.ok(['/shehnat_ci', '/adm006_validation'].includes(address.pathname));
  return new Pool({connectionString});
}

async function setGates(client, keys, value) {
  const result = await client.query(
    'UPDATE public.system_settings SET value=$2::jsonb WHERE key=ANY($1::text[])',
    [keys, JSON.stringify(value)],
  );
  assert.equal(result.rowCount, keys.length);
}

async function row(client, sql, params) {
  const result = await client.query(sql, params);
  assert.equal(result.rowCount, 1);
  return result.rows[0];
}

async function command(client, sql, params) {
  return (await row(client, sql, params)).result;
}

async function openFundedListing(client, table, gates) {
  const template = await readFile(new URL('./fixtures/restricted-waiver.sql', import.meta.url), 'utf8');
  const body = template.match(/^BEGIN;\n([\s\S]*)\nCOMMIT;\s*$/)?.[1];
  assert.ok(body, 'waiver fixture must have a single transaction frame');
  const rule = '{"shareholderShareBps":7500,"waiverStandInBps":2000}';
  assert.equal(body.split(rule).length, 2);
  await client.query('BEGIN');
  await client.query(body.replaceAll('restricted_waiver_fixture', table)
    .replace(rule, '{"shareholderShareBps":7500,"waiverStandInBps":2000,"policy":"SHEHNAT-FBR-001-v1.1"}'));
  const fixture = await row(client, 'SELECT * FROM public.' + table);
  await setGates(client, gates, true);
  const approval = await command(client, "SELECT public.listing_decide_review($1,$2,2,'approve',NULL) result",
    [fixture.checker_id, fixture.request_id]);
  assert.equal(approval.listingStatus, 'live');

  const {wallet, external} = await row(client,
    "SELECT (SELECT a.id FROM public.ledger_accounts a JOIN public.parties p ON p.id=a.party_id WHERE p.user_id=$1 AND a.kind='wallet') wallet, (SELECT id FROM public.ledger_accounts WHERE code='external:clearing') external",
    [fixture.investor_user]);
  await client.query("SELECT public.ledger_post('synthetic_test_credit',$1,$2::jsonb)",
    ['b01-shareholder-wallet:' + randomUUID(), JSON.stringify([
      {account_id: external, amount_cents: '-80000'},
      {account_id: wallet, amount_cents: '80000'},
    ])]);
  await client.query("SELECT public.fund_listing($1,$2,'investor',80000,$3)",
    [fixture.listing_id, fixture.investor_user, 'b01-shareholder-invest:' + randomUUID()]);
  return {...fixture, external};
}

test('B01 shareholder source binds a funded and paid Treasury overrun', {
  skip: !databaseUrl || !restrictedUrl,
}, async () => {
  const owner = disposablePool(databaseUrl);
  const runtime = disposablePool(restrictedUrl);
  const client = await owner.connect();
  const gates = [...fundingGates, 'finance.treasury_overrun_enabled', 'finance.expense_payments_enabled',
    'trade.shipment_execution_enabled', 'finance.sale_receipts_enabled'];
  try {
    const fixture = await openFundedListing(client, 'ci_b01_shareholder_overrun', gates);
    const {id: shipment} = await row(client, 'SELECT id FROM public.shipments WHERE listing_version_id=$1', [fixture.version_id]);
    const runStep = (actor, step, version, action) => command(client,
      "SELECT public.shipment_execute($1,$2,$3,$4,$5,'[]') result", [actor, shipment, step, version, action]);
    let progress = {version: 1}; // The last funding opened the shipment (migration 256).
    const {rows: steps} = await client.query(
      'SELECT id,verification_required FROM public.shipment_steps WHERE shipment_id=$1 ORDER BY sequence_no', [shipment]);
    assert.equal(steps.length, 5);
    const completeStep = async (step) => {
      progress = await runStep(fixture.manager_user, step.id, progress.version, 'start');
      progress = await runStep(fixture.manager_user, step.id, progress.version, 'complete');
      if (step.verification_required) progress = await runStep(fixture.checker_id, step.id, progress.version, 'verify');
    };
    await completeStep(steps[0]);

    const upload = async (purpose, filename) => (await command(client,
      "SELECT public.sale_evidence_upload($1,$2,$3,$4,'application/pdf',10,$5,$6,'test') result",
      [fixture.manager_user, shipment, purpose, filename, 'a'.repeat(64),
        randomUUID().replaceAll('-', '') + randomUUID().replaceAll('-', '')])).documentVersionId;
    const {id: expenseDocument} = await row(client,
      "INSERT INTO public.documents(owner_party_id,document_type,created_by) VALUES($1,'expense_evidence',$2) RETURNING id",
      [fixture.manager_party, fixture.manager_user]);
    const {id: expenseEvidence} = await row(client,
      "INSERT INTO public.document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by) VALUES($1,1,'b01-goods.pdf','application/pdf',10,repeat('e',64),$2,'test','clean',$3) RETURNING id",
      [expenseDocument, randomUUID(), fixture.manager_user]);
    const {id: category} = await row(client,
      'SELECT id FROM public.expense_categories WHERE is_active ORDER BY id LIMIT 1');
    const expense = await command(client,
      "SELECT public.expense_propose($1,$2,NULL,$3,'goods','Disposable shareholder goods cost',101000,$4,$5) result",
      [fixture.manager_user, shipment, category, expenseEvidence, 'b01-shareholder-goods:' + randomUUID()]);
    const proceedsEvidence = await upload('proceeds_evidence', 'b01-overrun.pdf');
    const request = await command(client,
      "SELECT public.overrun_propose($1,$2,$3,'Verified goods cost overrun',$4,$5) result",
      [fixture.maker_id, expense.id, expense.version, proceedsEvidence, 'b01-shareholder-overrun:' + randomUUID()]);
    assert.equal(request.shortfallCents, '1000');
    const decide = (version, action, reason) => command(client,
      'SELECT public.overrun_decide($1,$2,$3,$4,$5) result', [fixture.checker_id, request.id, version, action, reason]);
    const approval = await decide(request.version, 'approve', 'Independent overrun approval');
    await client.query("SELECT public.ledger_post('synthetic_test_credit',$1,$2::jsonb)",
      ['b01-overrun-treasury:' + randomUUID(), JSON.stringify([
        {account_id: fixture.external, amount_cents: '-1000'},
        {account_id: fixture.treasury_id, amount_cents: '1000'},
      ])]);
    const executed = await decide(approval.version, 'execute', 'Post exact Treasury shortfall');
    assert.equal(executed.status, 'executed');
    assert.equal(executed.replayed, false);
    assert.deepEqual(await decide(approval.version, 'execute', 'Post exact Treasury shortfall'), {...executed, replayed: true});
    const {id: funding} = await row(client, 'SELECT id FROM public.funding_requests WHERE overrun_request_id=$1', [request.id]);
    const paid = await command(client, "SELECT public.expense_decide($1,$2,2,'pay','Pay approved goods cost',$3) result",
      [fixture.checker_id, expense.id, 'b01-shareholder-paid:' + randomUUID()]);
    assert.equal(paid.status, 'closed');

    const receivingAccount = 'b01-shareholder:' + fixture.listing_id;
    await client.query('INSERT INTO public.sale_receiving_accounts VALUES($1,true)', [receivingAccount]);
    const invoice = await upload('sale_invoice', 'b01-invoice.pdf');
    const proof = await upload('sale_receipt', 'b01-receipt.pdf');
    const sale = await command(client, 'SELECT public.sale_propose($1,$2,$3,current_date,130000,$4) result',
      [fixture.manager_user, shipment, 'b01-shareholder-invoice:' + randomUUID(), invoice]);
    await client.query("SELECT public.sale_confirm($1,$2,1,'Independent invoice approval')", [fixture.checker_id, sale.id]);
    const payment = await command(client,
      "SELECT public.sale_receipt_submit($1,$2,130000,now(),$3,$4,'Disposable buyer',$5,$4) result",
      [fixture.manager_user, sale.id, receivingAccount, 'b01-shareholder-payment:' + randomUUID(), proof]);
    await client.query("SELECT public.sale_receipt_decide($1,$2,1,'confirm','Verified buyer receipt')",
      [fixture.checker_id, payment.id]);
    for (const step of steps.slice(1)) await completeStep(step);
    await setGates(client, gates, false);
    await client.query('COMMIT');

    const preparation = await capturePreparationEvidence(owner, fixture.maker_id, fixture.listing_id, 0);
    await reviewPreparationEvidence(owner, fixture.checker_id, preparation.diagnosticId,
      preparation.evidenceHash, 'examined', 'Independent overrun source review');
    const candidate = await captureV11AllocationCandidate(owner, fixture.maker_id, preparation.diagnosticId,
      preparation.evidenceHash, preparation.liabilityHash);
    await reviewV11AllocationCandidate(owner, fixture.checker_id, preparation.diagnosticId,
      candidate.candidateHash, 'calculation_checked', 'Independent overrun calculation review');

    const read = (connection) => command(connection,
      'SELECT public.v11_shareholder_settlement_source($1) result', [preparation.diagnosticId]);
    const evidence = await read(owner);
    assert.equal(evidence.capitalCents, '101000');
    assert.equal(evidence.treasuryCapitalCents, '21000');
    assert.deepEqual(evidence.fundingSources.find(entry => entry.type === 'overrun_fill'), {
      requestId: funding, type: 'overrun_fill', contributionId: executed.contributionId,
      journalId: executed.journalId, amountCents: '1000', actorId: fixture.checker_id,
    });
    assert.equal(candidate.candidate.calculation.allocations.find(entry => entry.id === executed.contributionId).capital, '1000');
    assert.equal(evidence.executionEnabled, false);
    assert.equal(evidence.eligibleForApproval, false);
    assert.ok(evidence.blockers.includes('related_party_and_sharia_documentary_verification_pending'));
    assert.deepEqual(await read(owner), evidence);
    await assert.rejects(read(runtime), error => error.code === '42501');
    assert.equal((await row(owner, "SELECT count(*)::int count FROM public.system_settings WHERE key=ANY($1::text[]) AND value='true'::jsonb",
      [gates])).count, 0);
  } finally {
    await client.query('ROLLBACK').catch(() => {});
    client.release();
    await runtime.end();
    await owner.end();
  }
});

test('B01 shareholder cancellation refunds original contributors and blocks settlement preparation', {
  skip: !databaseUrl,
}, async () => {
  const owner = disposablePool(databaseUrl);
  const client = await owner.connect();
  const gates = [...fundingGates, 'finance.cancellation_refunds_enabled'];
  try {
    const fixture = await openFundedListing(client, 'ci_b01_shareholder_refund', gates);
    const {version} = await row(client, 'SELECT version FROM public.listings WHERE id=$1', [fixture.listing_id]);
    const cancel = (actor, request, revision, action, reason) => command(client,
      'SELECT public.cancellation_command($1,$2,$3,$4,$5,$6) result',
      [actor, fixture.listing_id, request, revision, action, reason]);
    const proposed = await cancel(fixture.maker_id, null, version, 'propose', 'Cancel before shipment activity');
    const approved = await cancel(fixture.checker_id, proposed.id, proposed.version, 'approve', 'Independent original-source refund approval');
    const executed = await cancel(fixture.checker_id, approved.id, approved.version, 'execute', 'Refund original source accounts');
    assert.equal(executed.status, 'executed');
    const {rows: refunds} = await client.query([
      'SELECT c.source, c.amount_cents::text amount, r.amount_cents::text refunded,',
      'j.kind, j.status, j.reverses_transaction_id=c.ledger_transaction_id original_journal,',
      'EXISTS (SELECT 1 FROM public.ledger_entries e WHERE e.transaction_id=j.id AND e.account_id=c.source_account_id AND e.amount_cents=c.amount_cents) original_credit,',
      'EXISTS (SELECT 1 FROM public.ledger_entries e WHERE e.transaction_id=j.id AND e.account_id=esc.id AND e.amount_cents=-c.amount_cents) escrow_debit,',
      '(SELECT count(*)::int FROM public.ledger_entries e WHERE e.transaction_id=j.id) leg_count',
      'FROM public.contributions c JOIN public.contribution_refunds r ON r.contribution_id=c.id',
      'JOIN public.ledger_transactions j ON j.id=r.ledger_transaction_id',
      "JOIN public.ledger_accounts esc ON esc.listing_id=c.listing_id AND esc.kind='escrow'",
      'WHERE c.listing_id=$1 ORDER BY c.source',
    ].join(' '), [fixture.listing_id]);
    assert.deepEqual(refunds.map(({source, amount}) => [source, amount]), [['investor', '80000'], ['treasury', '20000']]);
    for (const refund of refunds) {
      assert.equal(refund.refunded, refund.amount);
      assert.equal(refund.kind, 'listing_contribution_refund');
      assert.equal(refund.status, 'posted');
      assert.equal(refund.leg_count, 2);
      assert.equal(refund.original_journal && refund.original_credit && refund.escrow_debit, true);
    }
    assert.deepEqual(await cancel(fixture.checker_id, approved.id, approved.version, 'execute', 'Refund original source accounts'),
      {...executed, replayed: true});
    assert.equal((await row(client, [
      'SELECT b.balance_cents::text cash FROM public.ledger_balances b',
      'JOIN public.ledger_accounts a ON a.id=b.account_id',
      "WHERE a.listing_id=$1 AND a.kind='escrow'",
    ].join(' '), [fixture.listing_id])).cash, '0');
    await setGates(client, gates, false);
    await client.query('COMMIT');
    await client.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
    const preparation = await command(client, 'SELECT public.staff_settlement_preparation_check($1,$2) result',
      [fixture.maker_id, fixture.listing_id]);
    assert.ok(preparation.blockers.includes('refund_policy_required'));
    assert.equal(preparation.eligibleForApproval, false);
    assert.equal(preparation.executionEnabled, false);
    assert.equal((await row(client, 'SELECT count(*)::int count FROM public.settlements WHERE listing_id=$1', [fixture.listing_id])).count, 0);
    await client.query('COMMIT');
    assert.equal((await row(owner, "SELECT count(*)::int count FROM public.system_settings WHERE key=ANY($1::text[]) AND value='true'::jsonb",
      [gates])).count, 0);
  } finally {
    await client.query('ROLLBACK').catch(() => {});
    client.release();
    await owner.end();
  }
});
