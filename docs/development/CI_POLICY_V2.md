# SHEHNAT CI Policy V2 — native acceptance

Owner-authorized 13 December 2026. Applies to the Investor and Deal Broker
Flutter mobile applications. The isolated Investor demo is web-only today;
its existing isolation/browser checks remain unchanged. A future mobile app
must be registered in the central policy before native deferral is allowed.

## Rules

- Keep applicable analysis, unit/widget tests, web builds, backend, API drift,
  database, dependency, security and financial checks. No [skip ci].
- Ordinary shared Dart changes can defer Android/iOS compilation. Dependency,
  SDK, build configuration, native directories, authentication/session/security,
  platform-dependent code and unknown changes require immediate affected builds.
  Native-only directory changes trigger the corresponding platform. Shared
  packages are classified for every consuming mobile app.
- Android: five relevant merged PRs; iOS: ten. Count relevant first-parent
  integration revisions from the last actual successful main platform build.
  Merge and squash PRs count once; rebase merges and direct pushes may count
  multiple revisions (conservative earlier builds). Test-only, docs-only,
  web-only and known unrelated backend changes do not increase the native count.
- Daily UTC scheduled sweep (00:23 Investor, 00:37 Deal Broker) runs due
  native builds only when relevant outstanding changes exist, or when evidence
  is missing/failed. Main pushes also enforce the 24-hour outstanding-change
  deadline. GitHub scheduled execution is best effort, not a hard SLA.
- Manual main dispatch runs both native platforms by default; Deal Broker
  retains explicit web-only selection. PRs with affected native inputs cannot
  defer when a required main build failed, is cancelled or is overdue: require
  successful repair-candidate builds before integration, then verify main.
- The policy job reports REQUIRED, DEFERRED or NOT APPLICABLE, last actual
  platform checkpoint SHA/run/job and outstanding count. A successful aggregate
  gate means the policy was satisfied, not that deferred native builds passed.
  Unknown evidence/API failures fail closed; skipped jobs never establish a
  checkpoint. Exact main checkpoints require actual successful named compile
  steps. Native policy revisions themselves trigger both platforms.
- The existing ten-merged-PR consolidated browser policy is unchanged.
- Before staging or production release, require exact-main successful native
  smoke on both supported apps and both platforms, full browser acceptance,
  applicable engineering checks, signed release artifacts and device/UAT
  evidence as required. CI smoke (including unsigned/simulator/disposable key
  artifacts) is NOT distribution signing or physical-device acceptance.
  Staging deployment now checks native smoke evidence as well as browser
  evidence; no deployment or financial activation is authorized by this policy.

## Integration and operation

Preserve existing named native jobs and pin action/SDK versions. Require the two uniquely named aggregate checks in branch protection:
`Investor native acceptance policy gate` and
`Deal Broker native acceptance policy gate`. Verify the repository rule before
relying on deferral. At policy preparation the main branch API reported
`protected: false`, and the detailed protection endpoint returned 403; the
connector cannot configure protection. This is an explicit activation blocker. GitHub skipped native jobs alone are not proof of acceptance.
Do not relax other required checks. All PRs target main and run the inexpensive
policy planner so GitHub path-filter truncation cannot bypass classification.
Existing PRs must synchronize with the accepted policy revision before using
deferral. Main schedules run on the default branch only; do not use self-hosted
runners for untrusted PR code. The manually dispatched trusted Mac mini workflow
remains unchanged.

If scheduled acceptance fails, inspect the exact job/step and repair or revert
the affected input; no fabricated passes, unnecessary reruns or weakening
assertions. If scheduling or history access is unavailable, manually dispatch
the affected workflow on main; release checks fail closed until actual evidence
exists. No changes to migration identities, residuals, financial gates or UAT.
