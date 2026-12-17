# Investor release acceptance (INV-18)

Audit date: 12 December 2026. Audited main: `ab0c1e1dac05f14e84365b8d284edb6b4ee465ca`. The source includes merged PRs #90 (Backend 139–142), #89 (Investor 143) and #87 (Admin 144–145). PR #91 adds the Deal Broker foundation. The other two changes since Issue #93's baseline concern Admin. Release decision: **blocked**.

## Batch 01 engineering baseline

PR #96 head `729714683b506c8c16a9befe620468f7976023a8` is the verified Batch 01 engineering baseline. This reconciliation is based on main `a9b768bd3acb35f2553dc9e1a5be38d0cefd53eb`.

| Check | Exact run and result |
|---|---|
| Production investor validation | [49003632968](https://github.com/shabibmr/shehnat/actions/runs/49003632968) passed on that head. |
| Investor native build smoke | [49003632975](https://github.com/shabibmr/shehnat/actions/runs/49003632975) passed on that head. |

This pull request's own head, filled after the exact-head CI check:

| Head SHA | Production investor validation | Investor native build smoke |
|---|---|---|
| `770033e810d0e725aee83510c96d83b9864e68fa` | [49403468157](https://github.com/shabibmr/shehnat/actions/runs/49403468157) passed. Web gate job 152061597748 printed `Final platform acceptance gate PASSED`. | [49403468269](https://github.com/shabibmr/shehnat/actions/runs/49403468269) passed Android job 152059537562, iOS job 152059537695, and native gate job 152069281499. |

Staging UAT: pending. Production release: pending. Release decision remains **blocked**.

## Verified engineering baseline

PR #89 head `e60ade6dee1f21947652a942f2cbde14b0352764` merged at `71efd6e99492855f26648d8bc7c1a7a22af00911`. All 11 pull request workflows passed:

| Area | Exact run and result |
|---|---|
| Investor Flutter | [48987453576](https://github.com/shabibmr/shehnat/actions/runs/48987453576), job 150674107600 passed. |
| Native | [48987453569](https://github.com/shabibmr/shehnat/actions/runs/48987453569), Android 150674107027 and iOS 150674107307 passed. |
| Database | [48987453635](https://github.com/shabibmr/shehnat/actions/runs/48987453635) passed 15/15 jobs, including migration 143 upgrade job 150674107597 (PG17) and 150674107570 (PG18). |
| Backend and adapters | [48987453605](https://github.com/shabibmr/shehnat/actions/runs/48987453605), [48987453669](https://github.com/shabibmr/shehnat/actions/runs/48987453669) passed. |
| API, Admin and restricted PG18 | [48987453674](https://github.com/shabibmr/shehnat/actions/runs/48987453674), [48987453718](https://github.com/shabibmr/shehnat/actions/runs/48987453718), [48987453561](https://github.com/shabibmr/shehnat/actions/runs/48987453561) passed. The latter deferred all browser jobs. |
| Dependencies, security and financial calculator | [48987453634](https://github.com/shabibmr/shehnat/actions/runs/48987453634), [48987453609](https://github.com/shabibmr/shehnat/actions/runs/48987453609), [48987453616](https://github.com/shabibmr/shehnat/actions/runs/48987453616) passed. |

Main `ab0c1e1d…` triggered [Deal Broker 48998982081](https://github.com/shabibmr/shehnat/actions/runs/48998982081) and [integration 48998982147](https://github.com/shabibmr/shehnat/actions/runs/48998982147). The Batch 01 candidate needs its own Flutter, native and staging safety results. The [findings register](FINDINGS_REGISTER.md) and [roadmap](../TASKS.md) identify issue-specific work and its engineering state.

## Browser acceptance

The consolidated run [49044719160](https://github.com/shabibmr/shehnat/actions/runs/49044719160) passed on main `2bd7e04da817edeb3803fb15ecd8c5c21f1268ca` (#119). Real stack 150859260448 passed 17 tests, Investor Chrome 150859260499 passed 11 and Admin 150859260520 passed 8. Browser policy job 151153462079 confirmed 3/10 after #120, #123 and #127. Subsequent skipped browser jobs provide no new acceptance.

PR #127 merged at `90b5357a1272b88e9b37cc010bc6bf8fb3560c75`. Main Web 49137157261 / 151153507680 passed 234 tests. Native 49137157225 passed Android 151153535561 and iOS 151153535608. PG18 49137157243 / 151153462428 passed 240 tests. Deal Broker 49137157260 was inapplicable, with gate 151153602696 passing.

The ten-merge policy is an engineering scheduling rule. The manual staging workflow requires all three actual browser jobs to pass on the exact main SHA, with the required steps completed. Retain the Chrome command-lock regression cases below. There is no exact-revision browser pass for the audited main in this snapshot.

## Required staging and release evidence

Record the exact revision, environment, reviewer, workflow/scenario and result. Keep credentials, private documents, tokens and personal data outside the record.

| Scope | Outstanding evidence |
|---|---|
| Integrated source and browser | All applicable CI; consolidated real local stack, Admin Playwright and Investor Chrome on the exact release SHA. |
| Database, restore and runtime | Operator-applied identities and checksums compared with the [manifest](MIGRATION_MANIFEST.md); rehearsal, restore, restricted runtime/worker identity. |
| Firebase, KYC and access | Configured synthetic accounts, provider, scanner/encryption, maker-checker, revocation and cross-account isolation. |
| Financial journeys | Approved sandbox providers, exact ledger, concurrency, uncertain-outcome recovery and beneficiary reconciliation. Funding, deposits, settlement and payout each retain their own controls. |
| Onboarding, equity and notifications | Approved policies and legal documents; verified bank lifecycle, eligible equity disclosures and approved notification catalogue/delivery. |
| Demo, accessibility and devices | Hosted isolation, responsive and assistive-device coverage, approved signed artifact identities and physical-device authentication. |
| Operational release and approvals | Deployment authorization, applicable UAT-01–25, monitoring, security and dependency review, approved launch scope and financial authorization or enforced exclusions. |

**Deployed revision:** unverified. **Staging UAT:** pending. **Release reviewer and approved exclusions:** pending. See the [runbook](PRODUCTION_RUNBOOK.md) and [staging security acceptance](../../staging/SECURITY_ACCEPTANCE.md).

## Historical browser policy and failure evidence (PR #70)

Owner-authorized engineering merge exception only: all applicable non-browser checks (including restricted HTTP, PostgreSQL 17/18 and migration upgrades, generated API drift, financial/security tests, Flutter analysis and unit/widget, web compilation, Admin build and Android/iOS native smoke) remain mandatory. Admin Playwright, the Admin real local-stack browser job and Investor Chrome tests are deferred on automatic runs; manual workflow_dispatch retains the original full suites. Restore automatic browser execution with BROWSER_ACCEPTANCE_MODE=per_pr. No release exception: run and pass all outstanding suites against the integrated main revision after each ten merged PRs (or earlier before any release). Record exact SHA, run/job IDs, results and remaining deferred PRs. Do not count already completed pre-policy merges; #70 is the first candidate and counts only upon merge. Prior browser results remain historical evidence, not consolidated acceptance. Other PR branches and staging deployment workflow are untouched. Release, staging UAT, signed-device acceptance, financial reconciliation and approvals remain blocked until their existing criteria are met.

Prior in-flight Chrome job 150499791682 at 9d066e12 finished with 3 passed and 5 failed; Flutter analysis and all VM unit/widget tests passed before that step. The callback reported OutsideTestException, other cases did not dispatch or timed out. Removed zone-dependent test matchers from Web Locks/mock callbacks while retaining matching-intent and exclusive-lock assertions. This is an unverified test-harness correction, not proof that browser behavior is correct; the failure and corrected cases must be revalidated in the consolidated browser cycle. No production command or lock implementation changed.

## PR #70 synchronized browser deferral and engineering evidence — 12 December 2026

PR #70 at 0f732c1ca27a8ed6e06db0a13b4489c55ea96580 passed all ten non-browser workflows (API 48933629659, database 48933629712 including migration 070 job 150501630147, restricted backend 48933629713, PG18 job 150501637798, Investor analysis/unit/widget/web job 150501650253, Admin job 150501630323, Android 150501708307, iOS 150501708646, security 48933629671, financial calculator 48933629677, adapters 48933629666). All three browser paths were skipped. Prior Chrome failure and unverified harness correction remain recorded for consolidated acceptance. Main advanced to 66019de9b8f9a484c2564142313990fe86a94c2b via #58: preserve its automated merged-PR counter, fail-closed browser policy, exact-revision staging gate, BE-20-R1–R5 and all existing release safeguards. The consolidated integration workflow now includes Admin Playwright and Investor Chrome as separate jobs under the same browser-policy decision; exact revision release evidence requires all three successful actual browser jobs. Standalone Admin and Investor workflows retain manual dispatch, and automatic browser execution is deferred. The main policy counts distinct merges since the last accepted checkpoint; #70 counts once merged, not while open. Fresh combined non-browser CI and exact generated schema drift required before merge. Staging UAT, bank onboarding, external payout, financial reconciliation and policy approvals remain outstanding. No other PR changes, live migrations, deployments or gate activation.

## CI Policy V2 — native acceptance

See [repository-wide CI Policy V2](../../../docs/development/CI_POLICY_V2.md). The historical per-PR requirement above is superseded only after policy activation: exactly one platform per ordinary draft iteration, all three on exact synchronized final batch HEAD. Required aggregate gates must be enforced. Exact-main native smoke, signed artifact/device acceptance, browser acceptance, staging UAT and financial authorization remain mandatory. Deferred native jobs are not passes.


## PR #115 final engineering acceptance — 13 December 2026

Merged at `17cae58b20253b10eaba3f4e90ce0c01356dfeab` from exact head `fb7635a83458be3a2b7d71c388b6917c76b033fc`. Web [49033587955](https://github.com/shabibmr/shehnat/actions/runs/49033587955) job 150823125085 passed strict analyzer, enforced lockfile, 219/219 Flutter tests and Web smoke; aggregate 150823953157 passed. Native [49033587977](https://github.com/shabibmr/shehnat/actions/runs/49033587977) Android 150823379342, iOS 150823379505 and aggregate 150826062639 passed. Deal Broker aggregate 150823172871 passed with build inapplicable. Evidence comment 7661188825. Previous draft Android HTTP 429 resolved on mandatory final run, no source changes or manual rerun. Main post-merge and staging/browser acceptance separate.


## PR #116 engineering acceptance — 13 December 2026

Merged `fdfc152e13b8d0d49804e5a0153db3dbd6353bf7` from exact synchronized HEAD `0a874cbc10f07ccabd936c9a5ff9334fdbe170e3`. Web 49036509537/job 150832577510: 225/225 tests, strict analysis, exact lockfile and Web release; aggregate 150833415682. Native 49036509493: Android 150832767752 (debug, signing enforcement, disposable-key release), iOS 150832767754, aggregate 150834972719 passed. Deal Broker 49036509500 gate 150832611572 passed unaffected. Evidence 7661667204. No release/browser/staging approval inferred.

### PR #128 · listing lifecycle and continuation recovery

Merged 5dbe0e576e2b4209a04f6b5b988e04e7eeb452eb from d1efc842d71a4c7248cefd36c19022323485ddaa. Final Web 49140194412 / 151163135771 passed 237 tests and build, gate 151164251832. Native 49140194404 passed Android 151163206174 and iOS 151163206126, gate 151165989256. Deal Broker 49140194402 / 151163196484 passed as inapplicable. No release authorization.

### PR #140 — A04-01 draft evidence

HEAD `f6e08bceed3a047b3d958e76c62b3a6213c307a9`: Investor validation 49188022363/job 151316331184 passed exact lockfile and strict analysis, then 257 passed / 1 failed Flutter tests (existing 18-screen mobile journey tapped an offscreen holding button). Web compile skipped after failure. Native 49188022361/gate 151316309439 explicitly DEFERRED; Android/iOS skipped, not accepted. Deal Broker 49188022354/gate 151316396817 passed inapplicable. Candidate corrects the actual tap failure and adds route/repository regressions; exact final HEAD acceptance required. No release or staging acceptance.


### PR #138 — B05 final-scope candidate

Prior exact HEAD `9bd2d4e8b4ea922efd09782e626b4d1e24524608`: PG17 151337008392 and PG18 151337009100 both 249/249, API 49194451990 and database 49194451992 passed. Native gate 151337351985 intentionally deferred. New funding UI, linked receipt and operator report candidate await fresh CI. A02 bank/withdrawal overlap reconciliation and exact synchronized final all-platform acceptance remain. No release or staging approval.


### PR #141 — A05 scoped pre-final evidence
HEAD a141191789c556bc0394cb026cf473608b480122: Investor job 151338316510 strict analysis and Flutter tests passed; Web skipped, Android 151338197252 cancelled, iOS skipped. HEAD fd3ea78f57eed1acca05c6f5787c0c8ad2e499e7: Investor 49195371514/job 151340023241 strict analysis passed, tests running at inspection; native 49195371518/iOS 151340154643 running, Android 151340156325 skipped; Deal Broker 49195371574/gate 151340118570 passed inapplicable. Main e46a855b1f5a92c2bf78a7412cae1ef38c038568 at inspection. Final exact-head three-platform acceptance still required after tracker commit. All IBD-14–21, browser acceptance and staging UAT retained; no deployment or financial activation.
