# Investor supplemental Mac mini evidence — PR #212

Owner authorized supplemental validation on `shehnat-mac-mini` on 23 December 2026. This workflow does not amend CI Policy V2 or substitute for any required check. It is independently reviewed, manually dispatched, and non-deploying.

## Dispatch and trust boundary

After separate approval and merge of the workflow to `main`, the repository owner (`shabibmr`) reviews the exact candidate HEAD, selects **Investor supplemental Mac mini evidence** in Actions, chooses the workflow ref `main`, selects the candidate branch and enters its complete 40-character SHA. A GitHub-hosted gate checks repository, event, workflow ref, original/triggering actor, branch allowlist and current HEAD equality. Only then does the self-hosted job become eligible. A rerun is evidence for the originally approved immutable SHA, not current branch HEAD. Never dispatch unreviewed code: a persistent self-hosted runner is not a sandbox. Do not use fork or arbitrary branches; do not expand the allowlist without review.

The runner selector uses the same `shehnat-mac-mini` label as Investor native smoke, serializes with Deal Broker/native work, and fails before checkout on any other runner name. The Mac must have Chrome, Python 3 and the configured runner label. Checkout uses an isolated subdirectory, clean state, exact SHA and no persistent Git credentials. No staging or production environment, configuration, secrets, database operations, deployment or financial activation are requested. Testing Web build uses synthetic disconnected settings. Dependencies may require network access; the workflow is not network isolation.

## Evidence and limitations

- Flutter 3.50.2, exact lockfile, Riverpod-free checks, Python configuration/tool tests, strict analysis, unit/widget tests, Chrome contribution-origin test and disconnected Web release smoke.
- Fixture-generated screenshots use the candidate-only visual test, remove stale candidates before capture, and upload only on successful capture. They are candidate review artifacts, not approved goldens or proof of live integration.
- Artifacts identify exact SHA and retain for seven days; job summary identifies branch, commit and runner. Failures remain failures. No `continue-on-error` or CI bypass.
- This is a supplementary Web iteration/evidence path, not Android/iOS acceptance, browser-batch acceptance, staging UAT, or authorization for rollout. PR #212 remains draft; C1/C2 and subsequent checkpoints must be individually evidenced and the user must approve screens before broader rollout.
- Workflow availability, runner label scheduling and full hosted execution must be verified after separately authorized merge. Do not infer successful execution from the workflow definition alone.
