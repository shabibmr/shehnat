import {test} from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {Pool} from 'pg';

const db = process.env.DATABASE_URL;

test('owner rules: 75% shareholder floor, treasury excess loss, frozen wallet credit', {skip: !db}, async () => {
  const address = new URL(db);
  assert.ok(['localhost', '127.0.0.1', '[::1]'].includes(address.hostname));
  assert.ok(['/shehnat_ci', '/adm006_validation'].includes(address.pathname));
  const owner = new Pool({connectionString: db});
  const tx = await owner.connect();
  const rejects = async (sql, args, pattern) => {
    await tx.query('SAVEPOINT denied');
    try {
      await assert.rejects(tx.query(sql, args), pattern);
    } finally {
      await tx.query('ROLLBACK TO SAVEPOINT denied');
      await tx.query('RELEASE SAVEPOINT denied');
    }
  };
  try {
    await tx.query('BEGIN');
    const gates = await tx.query(`SELECT key,value,is_editable FROM public.system_settings
      WHERE key IN ('finance.v11_shareholder_settlement_enabled','finance.v11_uncapped_loss_absorption_enabled')
      ORDER BY key`);
    assert.deepEqual(gates.rows, [
      {key: 'finance.v11_shareholder_settlement_enabled', value: false, is_editable: false},
      {key: 'finance.v11_uncapped_loss_absorption_enabled', value: false, is_editable: false},
    ]);
    assert.equal((await tx.query('SELECT public.v11_shareholder_settlement_enabled() enabled')).rows[0].enabled, false);
    assert.equal((await tx.query('SELECT public.v11_uncapped_loss_absorption_enabled() enabled')).rows[0].enabled, false);

    const def = async (signature) => (await tx.query('SELECT pg_get_functiondef($1::regprocedure) src', [signature])).rows[0].src;
    for (const signature of [
      'public.prepare_v11_general_settlement_decision(uuid,uuid,text,text)',
      'public.revalidate_v11_general_settlement_execution(uuid,uuid,text,text)',
    ]) assert.match(await def(signature), /v11_shareholder_case_admitted/);
    const general = await def('public.execute_v11_general_settlement(uuid,uuid,text,text)');
    assert.doesNotMatch(general, /,0,0,snap/);
    assert.match(general, /\(calc->>'shareholder'\)::bigint,\(calc->>'reserve'\)::bigint,snap/);
    assert.match(await def('public.execute_v11_shortfall_settlement(uuid,uuid,text,text)'), /,0,0,snap/);
    assert.match(await def('public.assert_v11_execution_records(public.settlement_v11_execution_receipts)'), /sv\.shareholder_share_cents::text IS DISTINCT FROM calc->>'shareholder'/);
    const guard = await def('public.settlement_guard_distribution()');
    assert.equal(guard.includes('compliance_hold'), false);
    assert.match(guard, /beneficiary wallet required/);

    const email = () => randomUUID() + '@example.invalid';
    const user = async (accountType) => (await tx.query(
      "INSERT INTO public.users(email,password_hash,account_type,status) VALUES($1,'!ci',$2,'active') RETURNING id",
      [email(), accountType],
    )).rows[0].id;
    const finance = await user('staff');
    const ownerUser = await user('staff');
    const granted = await tx.query(`INSERT INTO public.user_roles(user_id,role_id)
      SELECT actor,r.id FROM (VALUES ($1::uuid,'finance'),($2::uuid,'owner')) v(actor,code)
      JOIN public.roles r ON r.code=v.code AND r.is_active RETURNING user_id`, [finance, ownerUser]);
    assert.equal(granted.rowCount, 2);
    await tx.query('SELECT public.treasury_require_permission($1)', [finance]);
    await tx.query('SELECT public.treasury_require_permission($1)', [ownerUser]);
    assert.equal((await tx.query('SELECT public.common_is_owner($1) owner', [ownerUser])).rows[0].owner, true);

    const country = (await tx.query("SELECT id FROM public.countries WHERE iso2='IN'")).rows[0].id;
    const customer = async (role) => {
      const id = await user('customer');
      const party = (await tx.query(`INSERT INTO public.parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at)
        VALUES($1,$2,'Synthetic','Frozen payout','1990-01-01',$3,$3,'active','approved',now()) RETURNING id`,
      [id, randomUUID().slice(0, 30), country])).rows[0].id;
      await tx.query("INSERT INTO public.party_roles(party_id,role_code,status,approved_by,approved_at) VALUES($1,$2,'active',$3,now())", [party, role, finance]);
      const wallet = (await tx.query("SELECT id FROM public.ledger_accounts WHERE party_id=$1 AND kind='wallet'", [party])).rows[0].id;
      return {id, party, wallet};
    };
    const investor = await customer('investor');
    const manager = await customer('manager');
    const listing = (await tx.query('INSERT INTO public.listings(manager_party_id,listing_number,created_by) VALUES($1,$2,$3) RETURNING id',
      [manager.party, 'v11-owner-' + randomUUID().slice(0, 12), manager.id])).rows[0].id;
    const escrow = (await tx.query("INSERT INTO public.ledger_accounts(code,kind,listing_id) VALUES($1,'escrow',$2) RETURNING id",
      ['escrow:v11-owner:' + listing, listing])).rows[0].id;

    await tx.query("UPDATE public.parties SET status='suspended' WHERE id=$1", [investor.party]);
    await tx.query(`INSERT INTO public.party_restrictions(party_id,restriction_type,reason,effective_from,imposed_by)
      VALUES($1,'account_suspension','Synthetic frozen payout',now(),$2)`, [investor.party, finance]);
    assert.equal((await tx.query('SELECT public.v11_settlement_payout_wallet($1) id', [investor.party])).rows[0].id, investor.wallet);
    const beforeWallet = (await tx.query('SELECT balance_cents::text balance FROM public.ledger_balances WHERE account_id=$1', [investor.wallet])).rows[0].balance;
    await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key='finance.withdrawal_requests_enabled'");
    await rejects('SELECT public.withdrawal_request($1,$2,100,$3)', [investor.id, randomUUID(), 'frozen-payout-1'], /withdrawal restricted/);
    assert.equal((await tx.query('SELECT balance_cents::text balance FROM public.ledger_balances WHERE account_id=$1', [investor.wallet])).rows[0].balance, beforeWallet);

    const calc = async (receipts, paid, escrowCents, bps, buyer, managerParty) => (await tx.query(
      'SELECT public.calculate_settlement_v11_reference($1::jsonb,$2,$3,0,$4,500000,$5,$6,$7) result',
      [JSON.stringify([
        {id: randomUUID(), source: 'investor', party_id: investor.party, amount_cents: '100000'},
        {id: randomUUID(), source: 'treasury', party_id: null, amount_cents: '100000'},
      ]), receipts, paid, escrowCents, bps, buyer, managerParty],
    )).rows[0].result;
    const shareholder = await calc('200000', '0', '400000', 7500, investor.party, manager.party);
    const profit = BigInt(shareholder.treasuryProfit);
    const share = BigInt(shareholder.shareholder);
    const reserve = BigInt(shareholder.reserve);
    assert.equal(shareholder.state, 'calculated');
    assert.equal(profit, 49500n);
    assert.equal(share, profit * 7500n / 10000n);
    assert.equal(reserve, profit - share);
    assert.equal(share + reserve, profit);
    const buyerAmount = BigInt(shareholder.shareholderBeneficiaries.find((row) => row.partyId === investor.party).amount);
    const managerAmount = BigInt(shareholder.shareholderBeneficiaries.find((row) => row.partyId === manager.party).amount);
    assert.equal(buyerAmount, share - share / 2n);
    assert.equal(managerAmount, share / 2n);
    assert.equal(buyerAmount, managerAmount + 1n);
    const splitOk = async (value, bps) => (await tx.query('SELECT public.v11_shareholder_split_ok($1::jsonb,$2) ok', [JSON.stringify(value), bps])).rows[0].ok;
    assert.equal(await splitOk(shareholder, 7500), true);
    assert.equal(await splitOk(shareholder, null), true);
    assert.equal(await splitOk({treasuryProfit: '3', shareholder: '2', reserve: '1', shareholderBeneficiaries: [{partyId: investor.party, amount: '2'}]}, 7500), true);
    assert.equal(await splitOk({treasuryProfit: '1', shareholder: '0', reserve: '1', shareholderBeneficiaries: []}, 7500), true);
    assert.equal(await splitOk({treasuryProfit: '1'}, null), false);

    const planOf = async (value) => (await tx.query('SELECT public.v11_general_settlement_distribution_plan($1::jsonb,$2,$3) result',
      [JSON.stringify(value), manager.party, escrow])).rows[0].result;
    const planned = await planOf(shareholder);
    assert.equal(planned.journalLines.reduce((sum, line) => sum + BigInt(line.amount_cents), 0n), 0n);
    assert.equal(planned.distributions.reduce((sum, line) => sum + BigInt(line.amountCents), 0n), BigInt(shareholder.distributable));
    assert.equal(planned.distributions.some((line) => line.kind === 'compliance_hold'), false);
    const credit = (kind, partyId) => planned.distributions.find((line) => line.kind === kind && line.partyId === partyId);
    assert.equal(credit('capital_and_result', investor.party).accountId, investor.wallet);
    assert.equal(credit('shareholder_share', investor.party).accountId, investor.wallet);
    assert.equal(credit('shareholder_share', manager.party).accountId, manager.wallet);
    assert.equal(planned.distributions.filter((line) => line.kind === 'treasury_capital_and_result').reduce((sum, line) => sum + BigInt(line.amountCents), 0n), BigInt(shareholder.treasuryPayout));
    const reserveLine = planned.distributions.find((line) => line.kind === 'reserve_share');
    assert.equal(reserveLine.amountCents, shareholder.reserve);
    assert.equal((await tx.query('SELECT kind FROM public.ledger_accounts WHERE id=$1', [reserveLine.accountId])).rows[0].kind, 'reserve');

    const below = await calc('200000', '0', '400000', 7499, investor.party, manager.party);
    assert.equal(await splitOk(below, 7499), false);
    assert.equal(await splitOk(below, null), false);
    await rejects('SELECT public.v11_general_settlement_distribution_plan($1::jsonb,$2,$3)', [JSON.stringify(below), manager.party, escrow], /unsupported settlement distribution plan/);
    const reduced = {...shareholder, shareholder: String(share - 1n), reserve: String(reserve + 1n)};
    await rejects('SELECT public.v11_general_settlement_distribution_plan($1::jsonb,$2,$3)', [JSON.stringify(reduced), manager.party, escrow], /unsupported settlement distribution plan/);
    await rejects('SELECT public.v11_general_settlement_distribution_plan($1::jsonb,$2,$3)', [JSON.stringify({...shareholder, state: 'exceptional_loss_review_required'}), manager.party, escrow], /unsupported settlement distribution plan/);
    const {shareholder: _share, reserve: _reserve, shareholderBeneficiaries: _beneficiaries, ...missing} = shareholder;
    await rejects('SELECT public.v11_general_settlement_distribution_plan($1::jsonb,$2,$3)', [JSON.stringify(missing), manager.party, escrow], /unsupported settlement distribution plan/);

    const ordinary = await calc('200000', '0', '400000', null, null, null);
    assert.equal(ordinary.shareholder, '0');
    assert.equal(ordinary.reserve, '0');
    assert.equal(BigInt(ordinary.treasuryProfit) > 0n, true);
    const zero = (await tx.query('SELECT public.calculate_settlement_v11_reference($1::jsonb,0,100,0,0,600000,NULL,NULL,NULL) result',
      [JSON.stringify([{id: randomUUID(), source: 'investor', party_id: investor.party, amount_cents: '100'}])])).rows[0].result;
    assert.equal(zero.state, 'zero_distribution_independent_approval_required');
    const zeroPlan = await planOf(zero);
    assert.deepEqual(zeroPlan.distributions, []);
    assert.deepEqual(zeroPlan.journalLines, []);
    const ordinaryPlan = await planOf(ordinary);
    assert.equal(ordinaryPlan.distributions.some((line) => line.kind === 'shareholder_share' || line.kind === 'reserve_share'), false);
    assert.equal(ordinaryPlan.journalLines.reduce((sum, line) => sum + BigInt(line.amount_cents), 0n), 0n);
    const loss = await calc('0', '1000', '199000', 7500, investor.party, manager.party);
    assert.equal(BigInt(loss.treasuryProfit) < 0n, true);
    assert.equal(loss.shareholder, '0');
    assert.equal(loss.reserve, '0');
    const lossPlan = await planOf(loss);
    assert.equal(lossPlan.distributions.some((line) => line.kind === 'shareholder_share' || line.kind === 'reserve_share'), false);
    const walletCredit = (plan) => plan.distributions.find((line) => line.kind === 'capital_and_result' && line.partyId === investor.party);
    assert.equal(walletCredit(ordinaryPlan).accountId, investor.wallet);
    assert.equal(walletCredit(lossPlan).accountId, investor.wallet);

    const evidence = (flag) => ({snapshot: {listing: {shareholder_listing: flag}}});
    const admitted = async (flag, version) => (await tx.query('SELECT public.v11_shareholder_case_admitted($1::jsonb,$2::jsonb,$3) ok',
      [JSON.stringify(evidence(flag)), JSON.stringify(shareholder), version])).rows[0].ok;
    assert.equal(await admitted(false, null), true);
    assert.equal(await admitted(true, listing), false);
    await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key='finance.v11_shareholder_settlement_enabled'");
    assert.equal(await admitted(true, null), false);
    assert.equal(await admitted(false, null), true);
    await tx.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key='finance.v11_shareholder_settlement_enabled'");

    const lines = (await tx.query('SELECT public.v11_uncapped_loss_lines(500) lines')).rows[0].lines;
    assert.equal(lines.reduce((sum, line) => sum + BigInt(line.amount_cents), 0n), 0n);
    const accounts = await tx.query("SELECT id,code,kind FROM public.ledger_accounts WHERE code IN ('platform:treasury','platform:reserve','external:clearing')");
    const byId = Object.fromEntries(accounts.rows.map((row) => [row.id, row]));
    assert.deepEqual(lines.map((line) => ({code: byId[line.account_id].code, kind: byId[line.account_id].kind, amount: line.amount_cents})).sort((a, b) => a.amount.localeCompare(b.amount)), [
      {code: 'platform:treasury', kind: 'treasury', amount: '-500'},
      {code: 'external:clearing', kind: 'external', amount: '500'},
    ]);
    const reserveId = accounts.rows.find((row) => row.code === 'platform:reserve').id;
    assert.equal(lines.some((line) => line.account_id === reserveId), false);
    const balance = async (id) => (await tx.query('SELECT balance_cents::text balance FROM public.ledger_balances WHERE account_id=$1', [id])).rows[0].balance;
    const treasuryId = accounts.rows.find((row) => row.code === 'platform:treasury').id;
    const externalId = accounts.rows.find((row) => row.code === 'external:clearing').id;
    const before = {treasury: await balance(treasuryId), external: await balance(externalId), reserve: await balance(reserveId)};
    const fund = [
      {account_id: externalId, amount_cents: '-500'},
      {account_id: treasuryId, amount_cents: '500'},
    ];
    await tx.query('SELECT public.ledger_post($1,$2,$3::jsonb)', ['test_fund_treasury', 'fund-uncapped-' + randomUUID(), JSON.stringify(fund)]);
    await tx.query('SELECT public.ledger_post($1,$2,$3::jsonb)', ['treasury_uncapped_loss_v11', 'loss-lines-' + randomUUID(), JSON.stringify(lines)]);
    assert.equal(await balance(treasuryId), before.treasury);
    assert.equal(await balance(externalId), before.external);
    assert.equal(await balance(reserveId), before.reserve);

    const reserveBefore = await balance(reserveId);
    const missingDiagnostic = randomUUID();
    await rejects('SELECT public.v11_uncapped_loss_shortfall($1)', [missingDiagnostic], (error) => error.code === 'P0002' && /uncapped loss candidate required/.test(error.message));
    await rejects('SELECT public.propose_v11_uncapped_loss($1,$2,$3)', [finance, missingDiagnostic, 'Treasury pays the excess'], (error) => error.code === 'P0002' && /uncapped loss candidate required/.test(error.message));
    await rejects('SELECT public.approve_execute_v11_uncapped_loss($1,$2,$3,$4)', [ownerUser, missingDiagnostic, 'a'.repeat(64), 'Owner approves the excess'], /uncapped loss absorption disabled/);
    await tx.query("UPDATE public.system_settings SET value='false'::jsonb WHERE key='finance.internal_funding_enabled'");
    await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key='finance.v11_uncapped_loss_absorption_enabled'");
    assert.equal((await tx.query('SELECT public.v11_uncapped_loss_absorption_enabled() enabled')).rows[0].enabled, false);
    await tx.query("UPDATE public.system_settings SET value='true'::jsonb WHERE key='finance.internal_funding_enabled'");
    assert.equal((await tx.query('SELECT public.v11_uncapped_loss_absorption_enabled() enabled')).rows[0].enabled, true);
    await rejects('SELECT public.approve_execute_v11_uncapped_loss($1,$2,$3,$4)', [ownerUser, missingDiagnostic, 'a'.repeat(64), 'Owner approves the excess'], /uncapped loss candidate required|query returned no rows|settlement_v11_uncapped_loss_requests/);
    assert.equal(await balance(reserveId), reserveBefore);
    assert.equal((await tx.query('SELECT count(*)::int n FROM public.settlements WHERE listing_id=$1', [listing])).rows[0].n, 0);
  } finally {
    await tx.query('ROLLBACK');
    tx.release();
    await owner.end();
  }
});
