import test from 'node:test';
import assert from 'node:assert/strict';
import { findAcceptedRun, countMergedPulls, planBrowser, requireExactAcceptance, requestsBrowserAcceptance } from './browser-acceptance.mjs';

const sha = 'a'.repeat(40), other = 'b'.repeat(40);
const accepted = { sha, runId: 1, jobId: 2 };
const run = { id: 1, head_branch: 'main', head_sha: sha, event: 'push', conclusion: 'success' };
const job = { id: 2, name: 'browser', head_sha: sha, status: 'completed', conclusion: 'success',
  steps: [{ name: 'Start real local stack and run browser tests', status: 'completed', conclusion: 'success' }] };
const pr = n => ({ number: n, merged_at: '2026-12-12T00:00:00Z', base: { ref: 'main' }, merge_commit_sha: 'merge' + n });
const plan = (n, overrides = {}) => planBrowser({ event: 'push', isMain: true,
  checkpoint: async () => accepted, pulls: () => Array.from({ length: n }, (_, i) => pr(i)),
  commitsSince: () => new Set(Array.from({ length: n }, (_, i) => 'merge' + i)), ...overrides });

test('PRs defer without API lookup; manual dispatch always runs', async () => {
  const unexpected = () => { throw new Error('unexpected API call'); };
  assert.equal((await planBrowser({ event: 'pull_request', checkpoint: unexpected })).run, false);
  assert.equal((await planBrowser({ event: 'workflow_dispatch', checkpoint: unexpected })).run, true);
});
test('main runs at ten merged PRs and above, not at nine', async () => {
  for (const n of [0, 9, 10, 11]) {
    const value = await plan(n);
    assert.equal(value.count, n);
    assert.equal(value.run, n >= 10);
  }
});
test('no checkpoint establishes baseline; lookup error fails closed', async () => {
  assert.equal((await plan(0, { checkpoint: async () => null })).run, true);
  await assert.rejects(plan(0, { checkpoint: async () => { throw new Error('403'); } }), /403/);
  await assert.rejects(plan(0, { isMain: false }), /Unsupported/);
});
test('count only merged main PRs in candidate ancestry, deduplicated', async () => {
  assert.equal(await countMergedPulls([pr(1), pr(1), pr(2), { ...pr(3), merged_at: null },
    { ...pr(4), base: { ref: 'feature' } }], new Set(['merge1', 'merge3', 'merge4'])), 1);
});
test('checkpoint ignores skipped, failed, non-main and unexecuted browser evidence', async () => {
  const invalid = [
    { ...job, conclusion: 'skipped' }, { ...job, conclusion: 'failure' },
    { ...job, head_sha: other }, { ...job, steps: [] },
    { ...job, steps: [{ ...job.steps[0], conclusion: 'skipped' }] }
  ];
  for (const value of invalid) assert.equal(await findAcceptedRun({ runs: [run], jobs: async () => [value], acceptSha: () => true }), null);
  for (const value of [{ ...run, head_branch: 'topic' }, { ...run, event: 'pull_request' }, { ...run, conclusion: 'failure' }]) {
    assert.equal(await findAcceptedRun({ runs: [value], jobs: async () => [job], acceptSha: () => true }), null);
  }
  assert.deepEqual(await findAcceptedRun({ runs: [run], jobs: async () => [job], acceptSha: () => true }), accepted);
});
test('release accepts exact SHA only with all three executed browser suites', async () => {
  const admin = { ...job, id: 3, name: 'admin-browser',
    steps: [{ ...job.steps[0], name: 'Run Admin Playwright acceptance' }] };
  const investor = { ...job, id: 4, name: 'investor-browser',
    steps: [{ ...job.steps[0], name: 'Browser-origin contribution locking' }] };
  const all = [job, admin, investor];
  assert.deepEqual(await requireExactAcceptance({ sha, runs: [run], jobs: async () => all }), accepted);
  await assert.rejects(requireExactAcceptance({ sha: other, runs: [run], jobs: async () => all }), /No successful/);
  for (const required of all) {
    await assert.rejects(requireExactAcceptance({ sha, runs: [run], jobs: async () => all.filter(j => j !== required) }), /No successful/);
    await assert.rejects(requireExactAcceptance({ sha, runs: [run], jobs: async () => all.map(j => j === required ? { ...j, conclusion: 'skipped' } : j) }), /No successful/);
  }
});


test('explicit main integration request runs acceptance while retaining normal batching', async () => {
  assert.equal(requestsBrowserAcceptance('Merge Group 01\n\nBrowser-Acceptance: required\n'), true);
  assert.equal(requestsBrowserAcceptance('Browser-Acceptance: optional'), false);
  assert.equal(requestsBrowserAcceptance('ordinary merge'), false);
  const unexpected=()=>{throw Error('unexpected API lookup')};
  assert.deepEqual(await plan(0,{explicitlyRequested:true,checkpoint:unexpected}),{run:true,reason:'explicit main integration acceptance'});
  assert.equal((await planBrowser({event:'pull_request',explicitlyRequested:true,checkpoint:unexpected})).run,false);
  await assert.rejects(plan(0,{isMain:false,explicitlyRequested:true}),/Unsupported/);
});
