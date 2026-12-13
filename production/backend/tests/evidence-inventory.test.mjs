import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { mkdtemp, writeFile, utimes, symlink, rm, readdir } from 'node:fs/promises';
import { join } from 'node:path';
import { tmpdir } from 'node:os';
import { inventoryEvidence } from '../scripts/evidence-inventory.mjs';

const key = char => char.repeat(64);
const fingerprint = value => createHash('sha256').update(value).digest('hex');
const now = Date.now();
function connection(snapshots) {
  const calls = [];
  return { calls, async query(sql, args) {
    calls.push(sql);
    if (sql.startsWith('SELECT DISTINCT')) {
      assert.deepEqual(args, [100001]);
      const next = snapshots.shift();
      if (next instanceof Error) throw next;
      return { rows: next.map(storage_key => ({ storage_key })) };
    }
    return { rows: [] };
  } };
}
test('reports old unmatched candidates only, including second-snapshot protection, without raw keys or mutations', async () => {
  const root = await mkdtemp(join(tmpdir(), 'evidence-inventory-'));
  try {
    for (const char of ['a', 'b', 'c', 'd']) await writeFile(join(root, key(char)), 'synthetic');
    for (const char of ['a', 'b', 'c']) await utimes(join(root, key(char)), new Date(now - 2 * 86400000), new Date(now - 2 * 86400000));
    await symlink(join(root, key('a')), join(root, key('f')));
    await writeFile(join(root, 'unrelated'), 'synthetic');
    const before = (await readdir(root)).sort();
    const client = connection([[key('a'), key('e')], [key('a'), key('b'), key('e')]]);
    const report = await inventoryEvidence(client, root, { now });
    assert.deepEqual(report.unmatchedCandidateFingerprints, [fingerprint(key('c'))]);
    assert.equal(report.recentUnmatched, 1);
    assert.equal(report.referencesNotObservedInDirectory, 1);
    assert.equal(report.unexpectedEntries, 2);
    assert.equal(report.readOnly, true);
    assert.ok(!JSON.stringify(report).includes(key('c')));
    assert.equal(client.calls[0], 'BEGIN ISOLATION LEVEL READ COMMITTED READ ONLY');
    assert.ok(client.calls.includes('SET LOCAL row_security = off'));
    assert.equal(client.calls.at(-1), 'ROLLBACK');
    assert.deepEqual((await readdir(root)).sort(), before);
  } finally { await rm(root, { recursive: true, force: true }); }
});
test('fails closed on incomplete reference discovery and unsafe age settings', async () => {
  const root = await mkdtemp(join(tmpdir(), 'evidence-inventory-'));
  try {
    const denied = connection([[key('a')], Error('denied')]);
    await assert.rejects(inventoryEvidence(denied, root), /denied/);
    assert.equal(denied.calls.at(-1), 'ROLLBACK');
    const malformed = connection([['invalid']]);
    await assert.rejects(inventoryEvidence(malformed, root), /incomplete/);
    assert.equal(malformed.calls.at(-1), 'ROLLBACK');
    const notCalled = connection([]);
    await assert.rejects(inventoryEvidence(notCalled, root, { minAgeHours: 0 }), /Invalid/);
    assert.deepEqual(notCalled.calls, []);
  } finally { await rm(root, { recursive: true, force: true }); }
});

test('rechecks prior fingerprints against both reference snapshots and the scoped directory without revealing keys', async () => {
  const root = await mkdtemp(join(tmpdir(), 'evidence-review-'));
  try {
    for (const char of ['a', 'b', 'c', 'd']) await writeFile(join(root, key(char)), 'synthetic');
    for (const char of ['a', 'b', 'c']) await utimes(join(root, key(char)), new Date(now - 2 * 86400000), new Date(now - 2 * 86400000));
    const original = (await readdir(root)).sort();
    const client = connection([[key('a'), key('e')], [key('b'), key('e')]]);
    const fingerprints = ['a', 'b', 'c', 'd', 'e', 'f'].map(char => fingerprint(key(char)));
    const report = await inventoryEvidence(client, root, { now, reviewFingerprints: fingerprints });
    assert.deepEqual(report.reviewedFingerprints, [
      { fingerprint: fingerprints[0], status: 'reference-observed', observedInDirectory: true, referenceObservedBefore: true, referenceObservedAfter: false },
      { fingerprint: fingerprints[1], status: 'reference-observed', observedInDirectory: true, referenceObservedBefore: false, referenceObservedAfter: true },
      { fingerprint: fingerprints[2], status: 'unmatched-candidate', observedInDirectory: true, referenceObservedBefore: false, referenceObservedAfter: false },
      { fingerprint: fingerprints[3], status: 'within-grace-period', observedInDirectory: true, referenceObservedBefore: false, referenceObservedAfter: false },
      { fingerprint: fingerprints[4], status: 'reference-observed', observedInDirectory: false, referenceObservedBefore: true, referenceObservedAfter: true },
      { fingerprint: fingerprints[5], status: 'not-observed-in-scope', observedInDirectory: false, referenceObservedBefore: false, referenceObservedAfter: false },
    ]);
    assert.deepEqual(report.unmatchedCandidateFingerprints, [fingerprints[2]]);
    for (const char of ['a', 'b', 'c', 'd', 'e', 'f']) assert.ok(!JSON.stringify(report).includes(key(char)));
    assert.equal(client.calls.at(-1), 'ROLLBACK');
    assert.deepEqual((await readdir(root)).sort(), original);
  } finally { await rm(root, { recursive: true, force: true }); }
});
test('rejects malformed, duplicate and oversized review requests before database access', async () => {
  const client = connection([]);
  for (const reviewFingerprints of ['not-an-array', [null], ['invalid'], [key('a'), key('a')], Array.from({ length: 1001 }, (_, index) => index.toString(16).padStart(64, '0'))]) {
    await assert.rejects(inventoryEvidence(client, tmpdir(), { reviewFingerprints }), /Invalid review fingerprints/);
  }
  assert.deepEqual(client.calls, []);
});
