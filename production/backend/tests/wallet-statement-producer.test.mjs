import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import test from 'node:test';
import {Pool} from 'pg';
import {assertRestrictedRuntime, tx} from '../dist/db.js';
import {readWalletStatementPages} from '../dist/wallet-period.js';

const databaseUrl = process.env.DATABASE_URL;
const runtimeUrl = process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const issuer = 'https://wallet-statement-ci.invalid/';
const verify = async subject => ({issuer, subject, emailVerified: true});
const request = (subject, extra = {}) => ({headers: {authorization: 'Bearer ' + subject}, ...extra});
const denied = (action, code) => assert.rejects(action, {code});

test('wallet statement validates authentication and calendar dates before opening a database snapshot', async () => {
  await denied(readWalletStatementPages({headers: {}}, null, verify, '2026-03-01', '2026-03-01'), 'authentication_required');
  for (const [from, through] of [
    ['2026-02-29', '2026-03-01'], ['0000-01-01', '2026-03-01'],
    ['2026-03-02', '2026-03-01'], ['2026-03-01', undefined], [['2026-03-01'], '2026-03-01'],
  ]) {
    await denied(readWalletStatementPages(request('synthetic'), null, verify, from, through), 'invalid_request');
  }
});

test('restricted wallet statement uses a complete authorized snapshot and rejects excess output', {skip: !databaseUrl || !runtimeUrl}, async () => {
  const owner = new Pool({connectionString: databaseUrl});
  const runtime = new Pool({connectionString: runtimeUrl});
  try {
    await assertRestrictedRuntime(runtime);
    const staff = await makeUser(owner, 'staff');
    const alice = await makeCustomer(owner, staff.id);
    const bob = await makeCustomer(owner, staff.id);
    const unprovisioned = await makeCustomer(owner);
    const clearing = (await owner.query("SELECT id FROM ledger_accounts WHERE code='external:clearing'")).rows[0].id;
    const day = '2026-01-02';
    const read = (actor, pool = runtime, extra = {}) =>
      readWalletStatementPages(request(actor.subject, extra), pool, verify, day, day);
    await denied(read(staff), 'customer_required');
    await denied(read(unprovisioned), 'wallet_not_provisioned');

    const holdAccounts = (await owner.query(`
      INSERT INTO ledger_accounts(code,kind,party_id)
      SELECT kind||':'||$1::uuid,kind,$1 FROM unnest(ARRAY['withdrawal_hold','compliance_hold']) kind
      RETURNING id,kind`, [alice.party])).rows;
    const withdrawal = holdAccounts.find(row => row.kind === 'withdrawal_hold').id;
    const compliance = holdAccounts.find(row => row.kind === 'compliance_hold').id;

    const opening = await postAt(owner, clearing, alice.wallet, '9007199254740993', '2026-01-01T23:59:59.999999Z');
    const first = await postAt(owner, clearing, alice.wallet, '51', '2026-01-02T00:00:00.000000Z');
    const withdrawalJournal = await postAt(owner, alice.wallet, withdrawal, '13', '2026-01-02T12:00:00Z');
    const complianceJournal = await postAt(owner, alice.wallet, compliance, '19', '2026-01-02T23:59:59.999999Z');
    const excluded = await postAt(owner, clearing, alice.wallet, '97', '2026-01-03T00:00:00Z');
    const foreign = await postAt(owner, clearing, bob.wallet, '101', '2026-01-02T11:00:00Z');

    const pages = await read(alice, runtime, {body: {partyId: bob.party, actorId: bob.id}});
    const {items, summary} = pages[0];
    assert.equal(pages.length, 1);
    assert.equal(pages[0].nextCursor, null);
    assert.deepEqual(new Set(items.map(row => row.id)), new Set([first, withdrawalJournal, complianceJournal]));
    assert.ok(items.every(row => ![opening, excluded, foreign].includes(row.id)));
    assert.deepEqual(items.find(row => row.id === complianceJournal), {
      id: complianceJournal, kind: 'synthetic_wallet_statement', posted_at: '2026-01-02T23:59:59.999999Z',
      amount_cents: '-19', account_kind: 'wallet',
    });
    assert.deepEqual(summary, {
      from: day, through: day, currency: 'USD', openingCents: '9007199254740993',
      creditsCents: '51', debitsCents: '32', closingCents: '9007199254741012',
      withdrawalHoldCents: '13', complianceHoldCents: '19', journalCount: '3',
      asOf: summary.asOf, snapshot: summary.snapshot,
    });
    assert.match(summary.asOf, /^\d{4}-\d{2}-\d{2}T.*Z$/);
    assert.match(summary.snapshot, /^[0-9a-f]{64}$/);
    assert.deepEqual((await read(bob))[0].items.map(row => row.id), [foreign]);
    const empty = (await readWalletStatementPages(request(bob.subject), runtime, verify, '2026-01-03', '2026-01-03'))[0];
    assert.deepEqual(empty.items, []);
    assert.equal(empty.nextCursor, null);
    assert.equal(empty.summary.openingCents, '101');
    assert.equal(empty.summary.closingCents, '101');

    // Alter only the returned row projection in this test adapter. The actual
    // posted journal is immutable and the database retains its original row.
    const changedProjection = wrapRuntime(runtime, async (sql, result) => {
      if (sql.includes('FROM totals t')) result.rows[0].items[0].kind += '_changed';
    });
    const [changed] = await read(alice, changedProjection);
    assert.deepEqual({...changed.summary, snapshot: summary.snapshot, asOf: summary.asOf}, summary);
    assert.notEqual(changed.summary.snapshot, summary.snapshot);
    const incompleteProjection = wrapRuntime(runtime, async (sql, result) => {
      if (sql.includes('FROM totals t')) result.rows[0].items.pop();
    });
    await denied(read(alice, incompleteProjection), 'wallet_statement_inconsistent');

    let concurrentJournal;
    const concurrent = wrapRuntime(runtime, async (sql, result, client) => {
      if (!sql.includes('u.oidc_subject=$2')) return;
      assert.equal(result.rowCount, 1);
      assert.equal((await client.query('SHOW transaction_read_only')).rows[0].transaction_read_only, 'on');
      assert.equal((await client.query('SHOW transaction_isolation')).rows[0].transaction_isolation, 'repeatable read');
      await client.query("SET LOCAL TIME ZONE 'Pacific/Auckland'");
      concurrentJournal = await postAt(owner, clearing, alice.wallet, '7', '2026-01-02T14:00:00Z');
    });
    const [beforeCommit] = await read(alice, concurrent);
    assert.ok(concurrentJournal);
    assert.deepEqual(beforeCommit.items, items);
    assert.equal(beforeCommit.summary.snapshot, summary.snapshot);
    const [afterCommit] = await read(alice);
    assert.ok(afterCommit.items.some(row => row.id === concurrentJournal));
    assert.equal(afterCommit.summary.creditsCents, '58');
    assert.notEqual(afterCommit.summary.snapshot, summary.snapshot);

    await owner.query("UPDATE users SET status='suspended' WHERE id=$1", [alice.id]);
    await denied(read(alice), 'customer_required');
    await owner.query("UPDATE users SET status='active' WHERE id=$1", [alice.id]);
    await owner.query("UPDATE parties SET status='suspended' WHERE id=$1", [alice.party]);
    await denied(read(alice), 'customer_required');
    await owner.query("UPDATE parties SET status='active' WHERE id=$1", [alice.party]);

    await postAt(owner, clearing, alice.wallet, '1', '2026-01-02T18:00:00Z', 996);
    const complete = await read(alice);
    const rows = complete.flatMap(page => page.items);
    assert.equal(rows.length, 1000);
    assert.equal(complete.length, 10);
    assert.equal(complete[0].summary.journalCount, '1000');
    assert.equal(complete[0].summary.closingCents, '9007199254742015');
    for (const [index, page] of complete.entries()) {
      assert.equal(page.items.length, 100);
      assert.deepEqual(page.summary, complete[0].summary);
      assert.equal(page.nextCursor, index < 9 ? page.items.at(-1).id : null);
    }
    assert.ok(rows.every((row, i) => i === 0 || rows[i - 1].id > row.id));
    await postAt(owner, clearing, alice.wallet, '1', '2026-01-02T18:00:00Z');
    await denied(read(alice), 'wallet_statement_limit_exceeded');

    await postAt(owner, clearing, bob.wallet, '1', '2026-01-02T15:00:00Z', 1, 'é'.repeat(129));
    await denied(read(bob), 'wallet_statement_limit_exceeded');
    assert.deepEqual((await owner.query(`SELECT key,value FROM system_settings
      WHERE key IN ('finance.withdrawal_requests_enabled','finance.internal_funding_enabled')
      ORDER BY key`)).rows.map(row => row.value), [false, false]);
  } finally {
    await runtime.end();
    await owner.end();
  }
});

async function makeUser(pool, accountType) {
  const subject = randomUUID();
  const {rows: [{id}]} = await pool.query(`
    INSERT INTO users(email,password_hash,oidc_issuer,oidc_subject,account_type,status)
    VALUES($1,'synthetic',$2,$3,$4,'active') RETURNING id`,
  [subject + '@example.invalid', issuer, subject, accountType]);
  return {id, subject};
}

async function makeCustomer(pool, staffId) {
  const user = await makeUser(pool, 'customer');
  const {rows: [{id: party}]} = await pool.query(`
    INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status,
      date_of_birth,nationality_id,residence_country_id,kyc_verified_at)
    SELECT $1,$2,'Synthetic','Wallet statement','active','approved','1990-01-01',id,id,now()
    FROM countries WHERE iso2='IN' RETURNING id`, [user.id, user.subject.slice(0, 30)]);
  if (!staffId) return {...user, party};
  await pool.query(`INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at)
    VALUES($1,'investor','active',$2,now())`, [party, staffId]);
  const {rows: [{id: wallet}]} = await pool.query("SELECT id FROM ledger_accounts WHERE party_id=$1 AND kind='wallet'", [party]);
  return {...user, party, wallet};
}

// Fixture journals follow the actual building-to-posted lifecycle so the
// deferred balanced-journal checks run, with controlled boundary timestamps.
async function postAt(pool, debitAccount, creditAccount, cents, postedAt, count = 1, kind = 'synthetic_wallet_statement') {
  return tx(pool, async client => {
    const {rows} = await client.query(`INSERT INTO ledger_transactions(kind,idempotency_key,request_payload)
      SELECT $1,'wallet-statement-ci:'||uuidv7(),'{}' FROM generate_series(1,$2) RETURNING id`, [kind, count]);
    const ids = rows.map(row => row.id);
    await client.query(`INSERT INTO ledger_entries(transaction_id,account_id,amount_cents)
      SELECT id,$2::uuid,-($4::bigint) FROM unnest($1::uuid[]) id
      UNION ALL SELECT id,$3::uuid,$4::bigint FROM unnest($1::uuid[]) id`, [ids, debitAccount, creditAccount, cents]);
    await client.query(`UPDATE ledger_transactions SET status='posted',posted_at=$2 WHERE id=ANY($1::uuid[])`, [ids, postedAt]);
    return ids[0];
  });
}

function wrapRuntime(runtime, afterQuery) {
  return {
    async connect() {
      const client = await runtime.connect();
      return {
        async query(sql, args) {
          const result = await client.query(sql, args);
          await afterQuery(sql, result, client);
          return result;
        },
        release: client.release.bind(client),
      };
    },
  };
}
