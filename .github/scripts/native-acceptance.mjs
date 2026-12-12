import { execFileSync, spawnSync } from 'node:child_process';
import { appendFileSync, readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

export const PLATFORMS = ['android', 'ios'];
export const LIMIT = { android: 5, ios: 10 };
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

export function decide({ event, manual, candidate, pending, checkpoint, failed, now }) {
  if (event === 'workflow_dispatch') return { run: manual, state: manual ? 'REQUIRED' : 'NOT APPLICABLE', reason: 'manual selection' };
  if (event === 'pull_request' && !candidate.relevant) return { run: false, state: 'NOT APPLICABLE', reason: 'no native input changes' };
  if (event === 'push' && !candidate.relevant && pending.count === 0 && checkpoint && !failed)
    return { run: false, state: 'NOT APPLICABLE', reason: 'no outstanding native inputs' };
  if (event === 'schedule' && checkpoint && !failed && pending.count === 0)
    return { run: false, state: 'NOT APPLICABLE', reason: 'no outstanding native inputs' };
  const reason = failed ? 'unresolved main native failure; repair verification required' :
    !checkpoint ? 'no verified main checkpoint; establish baseline' :
    candidate.immediate || pending.immediate ? 'significant native-sensitive change' :
    pending.count >= pending.limit ? 'integration threshold reached' :
    event === 'schedule' && pending.count > 0 ? 'daily outstanding-change sweep' :
    pending.oldest !== null && now - pending.oldest >= 24 * 60 * 60 * 1000 ? '24-hour verification deadline' : null;
  return reason ? { run: true, state: 'REQUIRED', reason } :
    { run: false, state: pending.count || candidate.relevant ? 'DEFERRED' : 'NOT APPLICABLE', reason: 'below threshold; no immediate trigger' };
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
function pending(app, platform, checkpoint, target) {
  const result = { count:0, immediate:false, oldest:null, limit:LIMIT[platform] };
  if (!checkpoint) return result;
  // Count relevant first-parent integration revisions. Merge/squash PRs count
  // once; rebase/direct pushes can count earlier, never extend the interval.
  for (const sha of git(['rev-list','--first-parent',checkpoint.sha+'..'+target]).split(/\s+/).filter(Boolean)) {
    const parent = git(['rev-parse',sha+'^1']);
    const c = classify(app, changes(parent, sha));
    if (!c.relevant[platform]) continue;
    result.count++;
    result.immediate ||= c.immediate[platform];
    const time = Number(git(['show','-s','--format=%ct',sha]))*1000;
    if (!Number.isFinite(time)) throw Error('Invalid integration timestamp');
    result.oldest = result.oldest === null ? time : Math.min(result.oldest,time);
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
async function main() {
  const [mode,app] = process.argv.slice(2);
  const env = process.env;
  if (mode === 'gate') {
    if (env.POLICY_RESULT !== 'success') throw Error('Native planning did not succeed');
    const expected = {};
    for (const p of PLATFORMS) {
      const value = env['RUN_'+p.toUpperCase()];
      if (!['true','false'].includes(value)) throw Error('Invalid native plan output');
      expected[p] = value === 'true';
    }
    if (env.RUN_VALIDATION !== undefined) {
      if (!['true','false'].includes(env.RUN_VALIDATION)) throw Error('Invalid validation plan output');
      expected.validation = env.RUN_VALIDATION === 'true';
    }
    requireResults(expected,{android:env.ANDROID_RESULT,ios:env.IOS_RESULT,validation:env.VALIDATION_RESULT});
    summary('Native policy gate PASSED; deferred/not-applicable builds are not native passes.');
    return;
  }
  const {GITHUB_SHA:sha,GITHUB_REF:ref,GITHUB_EVENT_NAME:event} = env;
  if (!isSha(sha) || git(['rev-parse','HEAD']) !== sha) throw Error('Exact checkout required');
  const api = client(env);
  if (mode === 'release') {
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
  if (!['pull_request','push','schedule','workflow_dispatch'].includes(event) ||
    (event !== 'pull_request' && ref !== 'refs/heads/main')) throw Error('Unsupported native trigger/ref');
  const payload = JSON.parse(readFileSync(env.GITHUB_EVENT_PATH,'utf8'));
  const target = event === 'pull_request' ? payload.pull_request?.base?.sha : sha;
  if (!ancestor(target,sha)) throw Error('Cannot verify main base');
  let current = classify(app,[]);
  if (event === 'pull_request') current = classify(app,changes(target,sha));
  if (event === 'push') {
    if (ancestor(payload.before,sha)) current = classify(app,changes(payload.before,sha));
    else current = {validate:true,relevant:{android:true,ios:true},immediate:{android:true,ios:true}};
  }
  const history = event === 'workflow_dispatch' || (event === 'pull_request' && !PLATFORMS.some(p=>current.relevant[p])) ?
    Object.fromEntries(PLATFORMS.map(p=>[p,{checkpoint:null,failed:false}])) :
    await evidence(app,api.runs(app),api.jobs,s=>ancestor(s,target));
  let validate = current.validate || event === 'workflow_dispatch';
  for (const p of PLATFORMS) {
    const {checkpoint,failed} = history[p];
    const outstanding = pending(app,p,checkpoint,target);
    const decision = decide({event,manual:env.MANUAL_NATIVE !== 'false',
      candidate:{relevant:current.relevant[p],immediate:current.immediate[p]},
      pending:outstanding,checkpoint,failed,now:Date.now()});
    validate ||= decision.run;
    output('run_'+p,decision.run);
    summary(app+'/'+p+': '+decision.state+' — '+decision.reason+
      '; outstanding relevant integration revisions '+outstanding.count+'/'+LIMIT[p]+
      '; last verified main '+(checkpoint ? checkpoint.sha+' (run '+checkpoint.runId+', job '+checkpoint.jobId+')' : 'none')+
      '; candidate '+sha+'. Deferred is not a build pass or release approval.');
  }
  output('run_validation',validate);
}
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href)
  main().catch(e=>{console.error(e.message);process.exitCode=1;});
