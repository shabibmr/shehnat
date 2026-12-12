import { execFileSync, spawnSync } from 'node:child_process';
import { appendFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

export const BATCH_SIZE = 10;
// Explicit opt-in to run acceptance on a main integration revision.
export const requestsBrowserAcceptance = message => message.split('\n').some(line => line.trim() === 'Browser-Acceptance: required');

// Only an actual successful main browser job is acceptance evidence. A skipped
// job or a successful workflow containing a skipped browser is never evidence.
export async function findAcceptedRun({ runs, jobs, acceptSha, requireAll = false }) {
  for await (const run of runs) {
    if (run.head_branch !== 'main' || !['push', 'workflow_dispatch'].includes(run.event)
        || run.conclusion !== 'success' || !acceptSha(run.head_sha)) continue;
    const actualJobs = await jobs(run.id);
    const browser = actualJobs.find(job => job.name === 'browser'
      && job.status === 'completed' && job.conclusion === 'success'
      && job.head_sha === run.head_sha
      && job.steps?.some(step => step.name === 'Start real local stack and run browser tests'
        && step.status === 'completed' && step.conclusion === 'success'));
    const acceptedStep = (name, stepName) => actualJobs.some(job => job.name === name
      && job.status === 'completed' && job.conclusion === 'success'
      && job.head_sha === run.head_sha
      && job.steps?.some(step => step.name === stepName
        && step.status === 'completed' && step.conclusion === 'success'));
    if (browser && (!requireAll || (
      acceptedStep('admin-browser', 'Run Admin Playwright acceptance')
      && acceptedStep('investor-browser', 'Browser-origin contribution locking')
    ))) return { sha: run.head_sha, runId: run.id, jobId: browser.id };
  }
  return null;
}

export async function countMergedPulls(pulls, commits) {
  const numbers = new Set();
  for await (const pr of pulls) {
    if (pr.merged_at && pr.base?.ref === 'main' && commits.has(pr.merge_commit_sha)) {
      numbers.add(pr.number);
    }
  }
  return numbers.size;
}

export async function planBrowser({ event, isMain, checkpoint, commitsSince, pulls, explicitlyRequested = false }) {
  if (event === 'pull_request') return { run: false, reason: 'PR browser acceptance deferred to main batch' };
  if (event === 'workflow_dispatch') return { run: true, reason: 'manual browser acceptance' };
  if (event !== 'push' || !isMain) throw new Error('Unsupported browser acceptance trigger');
  if (explicitlyRequested) return { run: true, reason: 'explicit main integration acceptance' };
  const previous = await checkpoint();
  if (!previous) return { run: true, reason: 'no verified main browser checkpoint; establish baseline' };
  const count = await countMergedPulls(pulls(), commitsSince(previous.sha));
  return { run: count >= BATCH_SIZE, count, checkpoint: previous,
    reason: count >= BATCH_SIZE ? 'main batch threshold reached' : 'main batch below threshold' };
}

export async function requireExactAcceptance({ sha, runs, jobs }) {
  const accepted = await findAcceptedRun({ runs, jobs, acceptSha: value => value === sha, requireAll: true });
  if (!accepted) throw new Error('No successful real browser acceptance for exact main revision ' + sha);
  return accepted;
}

function githubClient({ repository, token, api }) {
  if (!repository || !token || !api) throw new Error('Missing GitHub read-only API settings');
  const origin = new URL(api).origin;
  async function* pages(path, field) {
    let url = new URL(api + '/repos/' + repository + '/' + path);
    while (url) {
      if (url.origin !== origin) throw new Error('Unexpected GitHub pagination origin');
      const response = await fetch(url, {
        headers: { Authorization: 'Bearer ' + token, Accept: 'application/vnd.github+json',
          'X-GitHub-Api-Version': '2022-11-28' }
      });
      if (!response.ok) throw new Error('GitHub acceptance evidence API failed: HTTP ' + response.status);
      const data = await response.json();
      const items = field ? data[field] : data;
      if (!Array.isArray(items)) throw new Error('Invalid GitHub acceptance evidence response');
      yield* items;
      const next = (response.headers.get('link') || '').match(/<([^>]+)>;\s*rel="next"/);
      url = next ? new URL(next[1], url) : null;
    }
  }
  return {
    runs: sha => pages('actions/workflows/production-admin-integration.yml/runs?branch=main&status=success&per_page=100'
      + (sha ? '&head_sha=' + encodeURIComponent(sha) : ''), 'workflow_runs'),
    jobs: async id => {
      const result = [];
      for await (const job of pages('actions/runs/' + id + '/jobs?filter=latest&per_page=100', 'jobs')) result.push(job);
      return result;
    },
    pulls: () => pages('pulls?state=closed&base=main&per_page=100')
  };
}

function git(args) {
  return execFileSync('git', args, { encoding: 'utf8', maxBuffer: 64 * 1024 * 1024 }).trim();
}
function ancestor(candidate, target) {
  if (!/^[0-9a-f]{40}$/.test(candidate || '')) return false;
  const exists = spawnSync('git', ['cat-file', '-e', candidate + '^{commit}']);
  if (exists.error) throw exists.error;
  if (exists.status !== 0) return false; // Cannot be reachable from a full checkout.
  const check = spawnSync('git', ['merge-base', '--is-ancestor', candidate, target]);
  if (check.error) throw check.error;
  if (check.status !== 0 && check.status !== 1) throw new Error('Cannot determine checkpoint ancestry');
  return check.status === 0;
}
function summary(message) {
  console.log(message);
  if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, message + '\n');
}

async function main() {
  const mode = process.argv[2];
  const { GITHUB_SHA: sha, GITHUB_REF: ref, GITHUB_EVENT_NAME: event,
    GITHUB_REPOSITORY: repository, GITHUB_TOKEN: token, GITHUB_API_URL: api } = process.env;
  if (!/^[0-9a-f]{40}$/.test(sha || '') || git(['rev-parse', 'HEAD']) !== sha) {
    throw new Error('Acceptance must use exact checked-out workflow SHA');
  }
  const isMain = ref === 'refs/heads/main';
  if (mode === 'release') {
    if (!isMain) throw new Error('Release acceptance must be checked on main');
    const client = githubClient({ repository, token, api });
    const accepted = await requireExactAcceptance({ sha, runs: client.runs(sha), jobs: client.jobs });
    summary('Real browser release gate PASSED: ' + sha + ', run ' + accepted.runId + ', job ' + accepted.jobId);
    return;
  }
  if (mode !== 'plan') throw new Error('Expected plan or release');
  const client = event === 'push' ? githubClient({ repository, token, api }) : null;
  const result = await planBrowser({ event, isMain,
    explicitlyRequested: event === 'push' && isMain && requestsBrowserAcceptance(git(['show','-s','--format=%B',sha])),
    checkpoint: () => findAcceptedRun({ runs: client.runs(), jobs: client.jobs,
      acceptSha: candidate => ancestor(candidate, sha) }),
    commitsSince: previous => new Set(git(['rev-list', sha, '--not', previous]).split(/\s+/).filter(Boolean)),
    pulls: () => client.pulls()
  });
  summary('Real browser acceptance: ' + (result.run ? 'REQUIRED' : 'DEFERRED') + ' — ' + result.reason
    + (result.count === undefined ? '' : '; merged PRs since accepted checkpoint: ' + result.count + '/' + BATCH_SIZE)
    + (result.checkpoint ? '; last accepted SHA: ' + result.checkpoint.sha + ' (run ' + result.checkpoint.runId + ')' : '')
    + '. Candidate SHA: ' + sha + '. Deferred is NOT a browser pass or release approval.');
  if (!process.env.GITHUB_OUTPUT) throw new Error('Missing workflow output file');
  appendFileSync(process.env.GITHUB_OUTPUT, 'run_browser=' + result.run + '\n');
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  main().catch(error => { console.error(error.message); process.exitCode = 1; });
}
