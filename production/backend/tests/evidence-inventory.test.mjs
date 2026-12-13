import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { mkdtemp, writeFile, utimes, symlink, rm, readdir } from 'node:fs/promises';
import { join } from 'node:path';
import { tmpdir } from 'node:os';
import { inventoryEvidence, selectPriorReview, readPriorReview } from '../scripts/evidence-inventory.mjs';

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

const priorBytes = (candidates, overrides = {}) => Buffer.from(JSON.stringify({
  readOnly: true, minAgeHours: 24, regularEvidenceFiles: candidates.length,
  unmatchedCandidateFingerprints: candidates,
  disposition: 'review-only; not proof of orphanhood or authorization to delete',
  ...overrides
}));
test('binds a selected prior candidate review to exact report bytes without asserting source or scope approval', () => {
  const candidates = [fingerprint(key('a')), fingerprint(key('b'))];
  const bytes = priorBytes(candidates);
  assert.deepEqual(selectPriorReview(bytes).reviewFingerprints, candidates);
  const selected = selectPriorReview(bytes, [candidates[1]]);
  assert.deepEqual(selected, { reviewFingerprints: [candidates[1]], priorReport: {
    sha256: fingerprint(bytes), candidateCount: 2, selectedCount: 1, unreviewedCount: 1,
    sourceAuthenticated: false, scopeVerified: false
  } });
  assert.notEqual(selectPriorReview(Buffer.concat([bytes, Buffer.from('\n')])).priorReport.sha256, selected.priorReport.sha256);
  assert.throws(() => selectPriorReview(bytes, [fingerprint(key('c'))]), /not in prior/);
});
test('rejects malformed reports, contradictory counts, duplicates and unbounded implicit review', () => {
  const a = fingerprint(key('a'));
  for (const bytes of [Buffer.from('{'), Buffer.from([255]), priorBytes([a], { readOnly: false }),
    priorBytes([a], { disposition: 'approved' }), priorBytes([a], { minAgeHours: 0 }),
    priorBytes([a], { regularEvidenceFiles: 0 }), priorBytes([a, a]), priorBytes(['bad'])]) {
    assert.throws(() => selectPriorReview(bytes), /Invalid prior/);
  }
  assert.throws(() => selectPriorReview(priorBytes([])), /bounded prior/);
  const large = Array.from({ length: 1001 }, (_, i) => fingerprint(String(i)));
  assert.throws(() => selectPriorReview(priorBytes(large)), /bounded prior/);
  assert.equal(selectPriorReview(priorBytes(large), [large[1000]]).priorReport.unreviewedCount, 1000);
});
test('reads a bounded regular report without following symlinks or modifying the input', async () => {
  const root = await mkdtemp(join(tmpdir(), 'prior-evidence-report-'));
  try {
    const path = join(root, 'prior.json'), linked = join(root, 'linked.json');
    const bytes = priorBytes([fingerprint(key('a'))]);
    await writeFile(path, bytes);
    await symlink(path, linked);
    assert.deepEqual(await readPriorReview(path), selectPriorReview(bytes));
    await assert.rejects(readPriorReview(linked));
    await assert.rejects(readPriorReview(root));
    await assert.rejects(readPriorReview('prior.json'), /absolute/);
    assert.deepEqual(await readPriorReview(path), selectPriorReview(bytes));
    assert.deepEqual((await readdir(root)).sort(), ['linked.json', 'prior.json']);
  } finally { await rm(root, { recursive: true, force: true }); }
});
