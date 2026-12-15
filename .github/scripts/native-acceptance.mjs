import { execFileSync, spawnSync } from 'node:child_process';
import { appendFileSync, readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

export const PLATFORMS = ['android', 'ios'];
export const APPS = {
  investor: { root: 'production/investor/', workflow: 'investor-native-smoke.yml', gate: 'Investor native acceptance policy gate',
    steps: { android: 'Compile release with disposable CI-only key (no publishing)', ios: 'Compile unsigned iOS release with synthetic public options' } },
  deal_broker: { root: 'production/deal_broker/', workflow: 'production-deal-broker.yml', gate: 'Deal Broker native acceptance policy gate',
    steps: { android: 'Compile Deal Broker Android debug', ios: 'Compile Deal Broker iOS simulator' } }
};
const shared = 'production/packages/shehnat_ui/';
const policyPath = p => p.startsWith('.github/scripts/native-acceptance') ||
  p === '.github/workflows/investor-native-smoke.yml' ||
  p === '.github/workflows/production-deal-broker.yml';
const sensitive = /(^|\/)access\/|auth|session|firebase|token|secure.storage|security|biometric|permission|platform|network|http.client|api.client|deep.link|notification|file.selector|file.picker|camera|upload|download|payment.sdk|webview|url.launch|app.lifecycle|connectivity|certificate|keychain|(^|\/)main\.dart$/i;
const sensitiveCode = /dart:io|dart:ffi|dart:html|dart:js|dart:ui|dart\.library\.|package:(firebase_|flutter_secure_storage|file_selector|file_picker|camera|local_auth|permission_handler|webview_flutter|url_launcher|connectivity_plus|path_provider|shared_preferences)|MethodChannel|EventChannel|BasicMessageChannel|Platform\.|TargetPlatform|defaultTargetPlatform|kIsWeb|WidgetsBindingObserver|AppLifecycleState|HttpClient|SecurityContext|Socket|onTokenRefresh|signInWith|launchUrl|XFile|Authorization|Bearer |accessToken|refreshToken/i;

// Changes outside known non-mobile areas are conservatively significant.
export function classify(app, changes) {
  const config = APPS[app];
  if (!config) throw Error('Unknown mobile application');
  let validate = false;
  const relevant = { android: false, ios: false }, immediate = { android: false, ios: false };
  const mark = (targets, significant) => {
    validate = true;
    for (const p of targets) { relevant[p] = true; immediate[p] ||= significant; }
  };
  for (const { path, patch = '' } of changes) {
    if (policyPath(path)) { mark(PLATFORMS, true); continue; }
    if (/\.md$/i.test(path)) continue;
    const prefix = path.startsWith(config.root) ? config.root : path.startsWith(shared) ? shared : null;
    if (!prefix) {
      if (/^(production\/(backend|admin|deal_broker|investor|investor_demo|deal-broker|financial-rules|local|staging)\/|database\/|docs\/|business-req\/|Demo\/|MockUI\/|\.agents\/|\.claude\/)/.test(path)) continue;
      if (path.startsWith('.github/workflows/') && !/flutter|native|mobile|investor|deal-broker/i.test(path)) continue;
      mark(PLATFORMS, true); continue;
    }
    const local = path.slice(prefix.length);
    if (/^(docs\/|README|TASKS)/i.test(local)) continue;
    validate = true;
    if (/^(test\/|integration_test\/|web\/|analysis_options\.yaml$)/.test(local)) {
      // Native-specific integration tests still demand native compilation.
      if (local.startsWith('integration_test/')) mark(PLATFORMS, true);
      continue;
    }
    if (local.startsWith('android/')) { mark(['android'], true); continue; }
    if (local.startsWith('ios/')) { mark(['ios'], true); continue; }
    if (/^lib\/.*\.dart$/.test(local)) {
      mark(PLATFORMS, sensitive.test(local) || sensitiveCode.test(patch) || patch.includes('Binary files'));
      continue;
    }
    // Dependencies, assets, SDK configuration, generated/native tooling and
    // unknown app/shared-package files are significant by default.
    mark(PLATFORMS, true);
  }
  return { validate, relevant, immediate };
}

export function successfulJob(job, step, sha) {
  return job?.head_sha === sha && job.status === 'completed' && job.conclusion === 'success' &&
    job.steps?.some(s => s.name === step && s.status === 'completed' && s.conclusion === 'success');
}

function git(args, trim = true) {
  const result = execFileSync('git', args, { encoding: 'utf8', maxBuffer: 64 * 1024 * 1024 });
  return trim ? result.trim() : result;
}
function isSha(value) { return /^[0-9a-f]{40}$/.test(value || ''); }
function ancestor(from, to) {
  if (!isSha(from) || !isSha(to)) return false;
  const exists = spawnSync('git', ['cat-file', '-e', from + '^{commit}']);
  if (exists.error) throw exists.error;
  if (exists.status !== 0) return false;
  const check = spawnSync('git', ['merge-base', '--is-ancestor', from, to]);
  if (check.error) throw check.error;
  if (![0,1].includes(check.status)) throw Error('Cannot determine checkpoint ancestry');
  return check.status === 0;
}
function changes(from, to) {
  if (!ancestor(from, to)) throw Error('Native policy cannot verify diff ancestry');
  return git(['diff','--no-renames','--name-only','-z',from,to], false).split('\0').filter(Boolean).map(path => ({
    path, patch: path.endsWith('.dart') ? git(['--literal-pathspecs','diff','--no-renames','--no-ext-diff','--unified=0',from,to,'--',path], false)
      .split('\n').filter(line => /^[+-]/.test(line) && !/^(\+\+\+|---)/.test(line)).join('\n') : ''
  }));
}
function client(env) {
  const {GITHUB_REPOSITORY: repo, GITHUB_TOKEN: token, GITHUB_API_URL: api} = env;
  if (!repo || !token || !api) throw Error('Missing read-only GitHub evidence configuration');
  const origin = new URL(api).origin;
  async function* pages(path, field) {
    let url = new URL(api + '/repos/' + repo + '/' + path);
    while (url) {
      if (url.origin !== origin) throw Error('Unexpected evidence pagination origin');
      const response = await fetch(url, {redirect:'error', headers:{Authorization:'Bearer '+token, Accept:'application/vnd.github+json','X-GitHub-Api-Version':'2022-11-28'}});
      if (!response.ok) throw Error('Native evidence API HTTP '+response.status);
      const data = await response.json(), items = field ? data[field] : data;
      if (!Array.isArray(items)) throw Error('Invalid evidence response');
      yield* items;
      const next = (response.headers.get('link') || '').match(/<([^>]+)>;\s*rel="next"/);
      url = next ? new URL(next[1], url) : null;
    }
  }
  return {
    runs: (app, sha) => pages('actions/workflows/'+APPS[app].workflow+'/runs?branch=main&status=completed&per_page=100'+(sha?'&head_sha='+sha:''),'workflow_runs'),
    jobs: async id => { const jobs=[]; for await (const j of pages('actions/runs/'+id+'/jobs?filter=latest&per_page=100','jobs')) jobs.push(j); return jobs; }
  };
}
// Platform checkpoints are independent. A skipped job is never a pass.
// Failed/cancelled required jobs newer than a checkpoint force repair builds.
export async function evidence(app, runs, jobs, acceptSha) {
  const result = Object.fromEntries(PLATFORMS.map(p => [p,{ checkpoint:null, failed:false }]));
  for await (const run of runs) {
    if (run.head_branch !== 'main' || !['push','schedule','workflow_dispatch'].includes(run.event) ||
      run.status !== 'completed' || !acceptSha(run.head_sha)) continue;
    const actual = await jobs(run.id);
    for (const p of PLATFORMS) {
      if (result[p].checkpoint) continue;
      const job = actual.find(j => j.name === p);
      if (successfulJob(job, APPS[app].steps[p], run.head_sha)) {
        result[p].checkpoint = { sha:run.head_sha, runId:run.id, jobId:job.id };
      } else if ((job && !['skipped','success'].includes(job.conclusion)) ||
        actual.some(j => ['native-policy', APPS[app].gate].includes(j.name) && j.conclusion !== 'success') ||
        (job?.conclusion === 'success' && actual.some(j => j.name === 'native-policy')))
        result[p].failed = true;
    }
    if (PLATFORMS.every(p => result[p].checkpoint)) break;
  }
  return result;
}
function summary(message) {
  console.log(message);
  if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY,message+'\n');
}
function output(key,value) {
  if (!process.env.GITHUB_OUTPUT) throw Error('Missing workflow output');
  appendFileSync(process.env.GITHUB_OUTPUT,key+'='+value+'\n');
}
export function requireResults(expected, actual) {
  for (const [name, run] of Object.entries(expected)) {
    if (typeof run !== 'boolean' || actual[name] !== (run ? 'success' : 'skipped'))
      throw Error('Native acceptance mismatch: '+name+' expected '+(run?'success':'skipped')+', got '+actual[name]);
  }
}

// The current owner policy supersedes the former 5/10-merge scheduling rule.
// The old evidence reader is retained for exact-main staging release checks.
export const BUILD_PLATFORMS = ['web', 'android', 'ios'];
export function iterationPlan({ app, event, draft, cumulative, iteration, ordinal, synchronized, prNumber, headRef }) {
  if (!APPS[app] || !['pull_request','push','workflow_dispatch'].includes(event)) throw Error('Invalid platform planning context');
  if (!Array.isArray(cumulative) || !Array.isArray(iteration)) throw Error('Missing change evidence');
  if (event === 'pull_request' && typeof draft !== 'boolean') throw Error('Missing PR draft state');
  const root = APPS[app].root;
  const policy = p => policyPath(p) || p === '.github/workflows/production-investor.yml';
  const applicableChange = p => policy(p) || p.startsWith(root) || p.startsWith(shared)
    || (app === 'investor' && /^(production\/backend\/|database\/)/.test(p));
  const applicable = event === 'workflow_dispatch' || cumulative.some(c => applicableChange(c.path))
    || classify(app,cumulative).validate;
  if (!applicable) return { mode:'not_applicable', selected:[], deferred:[], validate:false };
  const final = event !== 'pull_request' || !draft;
  if (final && event === 'pull_request' && !synchronized) throw Error('Final acceptance requires a synchronized PR HEAD');
  if (final) return { mode:'final', selected:[...BUILD_PLATFORMS], deferred:[], validate:true };
  // Owner-directed temporary draft exception for backend Batch 4 PR #131.
  // Never suppress final/ready, main, manual, or unrelated PR acceptance.
  if (prNumber === 131 && headRef === 'feat/backend-batch4-financial-completion')
    return { mode:'iteration', selected:['web'], deferred:['android','ios'], validate:true };
  if (!Number.isSafeInteger(ordinal) || ordinal < 1) throw Error('Invalid first-parent iteration ordinal');
  // Owner-authorized, PR-scoped acceleration. Never applies to ready PRs,
  // main pushes, manual dispatch or other PRs. Final gates remain fail-closed.
  if (event === 'pull_request' && draft === true && prNumber === 139)
    return { mode:'iteration', selected:['web'], deferred:['android','ios'], validate:true };
  const affected = BUILD_PLATFORMS.filter(p => iteration.some(c => c.path.startsWith(root+p+'/')));
  const ordinary = iteration.filter(c => !BUILD_PLATFORMS.some(p => c.path.startsWith(root+p+'/')));
  const risk = classify(app,ordinary);
  const cross = iteration.some(c => policy(c.path)) || PLATFORMS.every(p => risk.immediate[p]) || affected.length > 1;
  const selected = cross ? [...BUILD_PLATFORMS] : [affected[0] || BUILD_PLATFORMS[(ordinal-1)%3]];
  return { mode:cross?'sensitive':'iteration', selected, deferred:BUILD_PLATFORMS.filter(p => !selected.includes(p)), validate:true };
}
export function requirePlatformGate({ mode, validate, expected, actual, finalHeadSynchronized }) {
  if (!['not_applicable','iteration','sensitive','final'].includes(mode)) throw Error('Invalid platform policy mode');
  if (typeof validate !== 'boolean' || validate !== (mode !== 'not_applicable')) throw Error('Invalid validation selection');
  const count = BUILD_PLATFORMS.filter(p => expected[p] === true).length;
  if (count !== (mode === 'not_applicable'?0:mode === 'iteration'?1:3) ||
      BUILD_PLATFORMS.some(p=>typeof expected[p] !== 'boolean')) throw Error('Invalid platform count');
  requireResults(actual.validation === undefined ? {} : {validation:validate},{validation:actual.validation});
  for (const p of BUILD_PLATFORMS) {
    if (Object.hasOwn(actual,p)) requireResults({[p]:expected[p]},{[p]:actual[p]});
  }
  // Required merge gate must never pass a partial draft. Sensitive iterations
  // with all platforms remain draft and still need final ready-for-review CI.
  if (mode === 'iteration' || mode === 'sensitive') throw Error('Final acceptance DEFERRED: synchronize and mark ready for review for full exact-HEAD acceptance');
  if (mode === 'final' && !finalHeadSynchronized) throw Error('Final acceptance HEAD not synchronized');
}

async function main() {
  const [mode,app] = process.argv.slice(2);
  const env = process.env;
  if (mode === 'gate') {
    if (env.POLICY_RESULT !== 'success') throw Error('Platform planning did not succeed');
    const bool = key => {
      if (!['true','false'].includes(env[key])) throw Error('Invalid plan output '+key);
      return env[key] === 'true';
    };
    const expected = Object.fromEntries(BUILD_PLATFORMS.map(p=>[p,bool('RUN_'+p.toUpperCase())]));
    const actual = {};
    for (const p of BUILD_PLATFORMS) if (env[p.toUpperCase()+'_RESULT'] !== undefined)
      actual[p] = env[p.toUpperCase()+'_RESULT'];
    if (env.VALIDATION_RESULT !== undefined) actual.validation = env.VALIDATION_RESULT;
    const scope=env.GATE_SCOPE;
    const required=scope==='native'?['android','ios']:scope==='web'?['web','validation']:scope==='all'?['web','android','ios','validation']:[];
    if (!required.length || required.some(key=>!Object.hasOwn(actual,key))) throw Error('Missing gate result');
    requirePlatformGate({mode:env.PLAN_MODE,validate:bool('RUN_VALIDATION'),expected,actual,finalHeadSynchronized:bool('SYNCHRONIZED')});
    summary('Final platform acceptance gate PASSED (or app not applicable).');
    return;
  }
  const {GITHUB_SHA:workflowSha,GITHUB_REF:ref,GITHUB_EVENT_NAME:event} = env;
  const payload = JSON.parse(readFileSync(env.GITHUB_EVENT_PATH,'utf8'));
  const sha = event === 'pull_request' ? payload.pull_request?.head?.sha : workflowSha;
  if (!isSha(sha) || git(['rev-parse','HEAD']) !== sha) throw Error('Exact checkout required');
  if (mode === 'release') {
    const api = client(env);
    if (ref !== 'refs/heads/main') throw Error('Native release evidence requires exact main');
    for (const a of Object.keys(APPS)) {
      const e = await evidence(a,api.runs(a,sha),api.jobs,s => s === sha);
      for (const p of PLATFORMS) {
        const c = e[p].checkpoint;
        if (!c || e[p].failed) throw Error('Missing or superseded native smoke acceptance: '+a+'/'+p+' at '+sha);
        summary('Native smoke PASSED: '+a+'/'+p+' '+sha+' run '+c.runId+' job '+c.jobId);
      }
    }
    return;
  }
  if (mode !== 'plan' || !APPS[app]) throw Error('Expected plan <app> or release');
  if (!['pull_request','push','workflow_dispatch'].includes(event) ||
    (event !== 'pull_request' && ref !== 'refs/heads/main')) throw Error('Unsupported platform trigger/ref');
  let cumulative=[], iteration=[], ordinal=1, synchronized=true;
  if (event === 'pull_request') {
    const base=payload.pull_request?.base?.sha;
    if (!isSha(base)) throw Error('Missing base SHA');
    const fork=git(['merge-base',base,sha]);
    synchronized=fork===base;
    cumulative=changes(fork,sha);
    const before=payload.before;
    iteration=isSha(before)&&ancestor(before,sha)?changes(before,sha):cumulative;
    ordinal=Number(git(['rev-list','--first-parent','--count',fork+'..'+sha]));
  } else if (event === 'push') {
    cumulative=ancestor(payload.before,sha)?changes(payload.before,sha):[{path:'.github/scripts/native-acceptance.mjs'}];
    iteration=cumulative;
  }
  const result=iterationPlan({app,event,draft:payload.pull_request?.draft,cumulative,iteration,ordinal,synchronized,
    prNumber:payload.pull_request?.number,headRef:payload.pull_request?.head?.ref});
  for (const p of BUILD_PLATFORMS) output('run_'+p,result.selected.includes(p));
  output('run_validation',result.validate);
  output('mode',result.mode);
  output('synchronized',synchronized);
  summary(app+' '+sha+' '+result.mode+'; selected: '+(result.selected.join(', ')||'none')+
    '; deferred: '+(result.deferred.join(', ')||'none')+'; iteration ordinal: '+ordinal+
    '. Deferred is not a build pass or release approval.');

}
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href)
  main().catch(e=>{console.error(e.message);process.exitCode=1;});
