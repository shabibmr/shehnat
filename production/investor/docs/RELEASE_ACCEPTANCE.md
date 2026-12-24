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


### A03 draft verification — 14 December 2026

Exact prior HEAD `1fb7bc671cc524d3ccb3b8309d78c858e9d35fd7`: Investor run 49181883401/job 151296547248 passed enforced lockfile, strict analysis, 257/257 tests (all four A03 regressions individually passed) and actual Web compilation. Final Web gate 151297338465 and native gate 151296579200 explicitly DEFERRED; Android 151296580050 and iOS 151296580652 skipped. Deal Broker 49181883482/gate 151296631005 passed as inapplicable. No rerun required.

Iteration 02 candidate: B06-03/GAP-020 legacy empty posted returns no longer display account-wide zero; verified empty snapshots may display zero. B06-20/21/22/GAP-031 new confirmation disabled on refreshed insufficient capacity/balance/eligibility while same-key recovery bypasses new-contribution limits (existing gate and permission checks unchanged). Saved or stale review does not substitute current terms; recovery wording distinguishes requested debit from confirmed posting. Three widget regressions authored; fresh CI pending. No new finance policy, endpoint, migration or activation. A01 #135 ded42856 unchanged; review region matched before editing, dashboard edits must reconcile with A01 navigation. A02 #138 now 4217582d; #131 remains 0e438283. All findings remain classified, logical screen mapping on A01 retained for integration. Final exact-HEAD and staging/browser acceptance remain separate.


### A03 iteration 03 — prior evidence and candidate

Iteration 02 exact `9af0195e3e9afd8a23e0ae5943d85c4d829be38d`: Investor 49182430544/job 151298360092 passed strict analysis, enforced lockfile, 260/260 tests including all seven A03 tests. Web final gate 151299198013 explicitly DEFERRED, Chrome deferred. Deal Broker 49182430545/gate 151298367123 passed unaffected. Native 49182430548 Android 151298302494 release compilation in progress at observation; iOS 151298303740 skipped. Do not count pending or deferred checks as passes.

Iteration 03 candidate: B06-01–04 verifies fingerprinted portfolio prefixes against server count, contribution/refund totals and status counts; terminal aggregate must reconcile exactly. Legacy nonfingerprinted rows remain supported. Malformed continuation invalidates cached financial reads; transient failures remain retryable. B06-11/20/21 validate listing funding target/net raised/remaining against merged investor-read.ts contract (greatest target minus raised, zero). B06-22/25 reject malformed receipt references and retain durable intent if valid response arrives after route/session retirement; same-key recovery remains gated and actor scoped. Six new regression tests authored; not yet executed. A01 #135 ded42856 has adjacent but distinct holding/posted-allocation projection checks; preserve both when integrating. A02 #138 4217582d unchanged; #131 now b1101b129 and remains unmerged. No new command, policy, migration, financial activation or requirement closure. Account activity broader producer coverage, authorized settlement dates, performance metrics, legal disclosures, owner outcome lookup and browser/staging remain outstanding.


### A03 iteration 03 evidence

Iteration 03 exact 2ff600cb704ae96c2c92034948ed28e4be648652: Investor 49183240507/job 151300937578 passed strict analysis, enforced lockfile, 266/266 Flutter tests including six integrity regressions. Web final gate 151301676186 explicitly DEFERRED; Chrome deferred. Deal Broker 49183240441/gate 151300980197 passed inapplicable. Native 49183240454/iOS 151300976306 compiling unsigned release at inspection; Android skipped.

Iteration 04 candidate (not yet tested): B06-06 source filtering over the existing 20-event owner-scoped activity window, explicit displayed count and empty result, read-only wallet/inbox navigation, and mandatory explicit nullable amount field. B06-08 manual dashboard refresh also refreshes instantiated discovery. B06-09/10/12 existing authorized immutable listing_number is displayed, no invented commodity or counterparty detail. B06-16 shared dashboard/discovery page parser validates exact amount bounds, case-insensitive duplicate IDs, names, cycle and pagination shape; A01 #135 filter predicate checks must be preserved alongside shared parser at integration. Four regression cases authored. A02 #138 5f531bcf and backend #131 f4e7c783 read-only; no merged new contract. No new financial rule, endpoint, migration or gate activation. All classifications and browser/staging dependencies retained.


### A03 iteration 07

Iteration 07: exact 10e894966fdbef25b09b79f3bfc2b9823bba114a Investor 49184459442/job 151304838165 passed strict analysis and lockfile; 272/273 tests passed, one confirmed failing activity inbox navigation assertion (expected /profile/notifications, actual /home). Six of seven new regressions passed including all three durable store fault tests. Deal Broker 49184459437/gate 151304872075 passed inapplicable. Android 49184459451/job 151304778467 active at review. Prior 2ff600cb iOS 151300976306 passed actual unsigned Runner.app 24.8MB; native gate 151303682070 explicitly deferred. Candidate correction uses declarative cross-branch go() consistent with wallet navigation and retains exact URI assertion plus visible destination screen and purpose; no weakened test or access change. Candidate verification pending. A01 #135 ded42856, A02 #138 a88e048a and #131 989b6388 preserved. No requirement closed.


### A03 sequential checkpoint

Sequential completion checkpoint, iteration 09. Exact f93f1a3b36de58eebd11e5a4eb7ca939f6a1c69b: Investor 49185226391/job 151307304375 passed 273/273, strict analysis, lockfile, all 20 A03 tests. Corrected inbox URI and destination screen verified; iOS 49185226398/job 151307262852 built Runner.app 24.8MB; native/Web final policy gates 151309885417/151308040195 explicitly deferred. Deal Broker gate 151307346133 passed inapplicable. B06-06 supported four-source activity feed and navigation engineering complete, broader event producers IBD-29 remain blocked; no scope reduction. B06-02 engineering complete: exact gross/refund/net capital and partial-page labeling, account-wide server summary and contradictory snapshot rejection tested. B06-20 engineering complete: changed approved terms, changed funding capacity and original saved revision regression passed; existing pinned server review enforcement retained. Browser/staging/final integrated release checks remain separate. B06-11 only active task: new candidate consumes existing authorized /listings/:id/funding read, exact required deposit/waiver/Treasury stand-in, independent current projection not actual payments or pinned review, validates identity, exact amounts and minimum <= target. Three B06-11 regressions authored, pending CI. Actual per-source paid allocation breakdown is not exposed by current investor contract (staff reconciliation is restricted); retain that dependency if required. Prior unrelated prepared ab6de87fa6cb76c0e54f73602c5b1dfb72ee4836 preserved as commit object, not integrated out of order; selectively reconcile at B06-25/B06-05/B06-15. No new policy, migration, financial command or approval. Other PRs untouched. Next B06-21 after B06-11 disposition.


### A03 iteration 11

Sequential iteration 11. Exact 2cdbaa073fa89e120526f4d22a4f598afd6e1e67 Investor 49186661874/job 151311894337: 276/276 tests, all three B06-11 regressions, strict analysis, lockfile and Web compile passed. B06-11 engineering complete for approved allocation and availability display; actual paid per-source breakdown remains a separate restricted backend dependency. B06-02/20 remain engineering complete. B06-21 only active: fresh authenticated account, party, wallet, listing and durable intent under command lock before creating a new intent; identity, permission, KYC, USD nonnegative exact cents, gate, reviewed terms, live status, minimum and capacity checked. Server transaction retains authority over wallet/party/country restrictions and concurrency (014/066). Withdrawal restriction is not treated as investment restriction; separate holds are not subtracted twice. Same-key recovery preserved. Twelve focused tests authored, unverified. Final exact-head engineering and release acceptance separate. Prior ab6de87fa6cb76c0e54f73602c5b1dfb72ee4836 preserved. No financial policy, gate, API or migration change.


### A03 B06-21 engineering closure

Sequential B06-21 closure: exact implementation HEAD 44302e360639b9c6a029f0ff44d1005f7eb10d35. Investor workflow 49188097374/job 151316565682 passed strict analysis (zero issues), enforced lockfile and 288/288 Flutter tests, including all twelve B06-21 regressions. Native workflow 49188097358/job 151316611453 built unsigned iOS Runner.app 24.8MB at 01:02:20Z; Android skipped by rotation, not an exact-head pass. Draft final gates 151317420456/151319364965 explicitly DEFERRED; Deal Broker gate 151316856762 passed inapplicable. B06-21 engineering complete in original scope: fresh exact balance/minimum/capacity/access/gate and version checks under command lock; server remains authoritative for restrictions and atomic funds, same-key recovery preserved. B06-02/11/20/21 complete (4/25); B06-06 supported scope verified, broader IBD-29 blocked. B06-25 next, not started. All other task dispositions, 134 findings, 18 parents, 71 screens, 25 residuals, final integrated engineering, browser acceptance and staging UAT retained. No financial activation, deployment, merge or live migration. This closure is documentation only; source evidence remains pinned to 44302e36.


### B06-25 sequential implementation

Sequential B06-25 implementation checkpoint. Prior docs-only HEAD 7f44bd5bb7d70117572d811b6aa9846b4aa2c75b Investor 49189440081/job 151320980178 passed strict analysis, 288/288 and actual Web compile. B06-02/11/20/21 remain engineering complete. Only B06-25 active: selectively reused preserved ab6de87f receipt presentation and its focused regression, not its dashboard/operational timeline changes. Receipt displays exact contribution/ledger refs, listing ID and submitted original revision/rule; explicitly distinguishes locally submitted references from separate server legal receipt (B06-18/IBD-28 retained). Recovered request retains its original reviewed version rather than live terms; legacy missing revision clearly shown and portfolio overview opened instead of guessing a holding. Three focused widget tests authored, awaiting CI. Existing immutable server receipt parsing, uncertain outcome, same-key recovery, session fencing and financial gates unchanged. Final integrated/browser/staging acceptance outstanding. No B06-16/22 or other task work.


### A03 B06-25 engineering closure

Sequential B06-25 engineering closure: exact implementation HEAD 6ce96a90dfaf95230c1c78ecbc01d19784f953c5. Investor workflow 49191298164/job 151327007739 passed strict analysis, enforced lockfile, 291/291 Flutter tests and all three receipt regressions. Native 49191298147/job 151327012838 built debug APK and disposable CI-only signed release APK (56.4 MB), including missing signing/config enforcement; iOS skipped by rotation. Draft final gates explicitly DEFERRED (151327780400/151329421660), Deal Broker gate 151327106200 passed inapplicable. B06-02/11/20/21/25 engineering complete (5/25). B06-16 next, not started. B06-18/IBD-28 server-issued legal binding retained; B06-06 broader producers IBD-29 blocked. Owner instruction 14 December: stop Android and iOS builds because of time. Narrow interpretation for PR #139 draft iterations only: continue strict analysis, tests, lockfile and actual Web compilation; native selection deferred until synchronized ready-for-review exact-head final acceptance. No skip CI, no skipped build counted as pass, no changes to other PRs or final/main/release gates. Shared policy modification itself subject to tests and eventual full final acceptance. All findings/residuals/browser/staging/financial safeguards preserved.


### B06-16 sequential implementation

B06-16 sequential checkpoint. Current main 10363c478b0dd785a2b9127741aeb5f219bfac00; A01 PR #135 ded42856c788446510f3ef177a84a0ea74780859 remains independent. Reconciled and selectively reused its exact category/origin/destination predicates and two first/continuation mismatch regressions, preserving A03 shared approved-page parser, amounts/identity/page-size checks and generation/session fences. Existing server search spans listing/category/origin/destination names, fixed live_at DESC,id DESC, bounded offset and limit, no synthetic rows; existing search/combined filters/refresh/stale-response/duplicate continuation coverage retained. Concurrent insertions/removals can still omit rows without a server snapshot or cursor contract: offset plus duplicate detection does not establish snapshot consistency. Retain exact backend dependency; do not invent snapshot or claim complete cross-page consistency. New tests awaiting CI, B06-16 only active. CI policy e31208e7 failed 11/12 tests because added ready-unsynchronized assertion reused an inapplicable Investor-only cumulative path for Deal Broker; corrected test fixture to use applicable cumulative/iteration paths, not gate semantics. Native jobs skipped on failed planner, not accepted as successful Web-only policy. Fresh policy and Web CI required. B06-02/11/20/21/25 complete; B06-22 not started. Preserve all findings, residuals, B06-18/IBD-28, financial gates, browser acceptance and staging UAT.


### A03 B06-16 engineering closure

B06-16 sequential engineering closure for supported discovery scope: exact synchronized implementation HEAD 02ee40d4f38b8e34392694988e7a58864ceda242, main e46a855b1f5a92c2bf78a7412cae1ef38c038568. Investor 49194931767/job 151338587914 passed strict analysis, 300/300 Flutter tests, first-page filter contradiction and continuation refresh regressions, canonical portfolio prefix/terminal snapshot regressions, actual Web build and artifact identity. Draft final Web gate explicitly DEFERRED; native policy passed and Android/iOS skipped per PR #139 draft policy, not accepted native builds. Deal Broker validation job 151338655579 passed; draft native gate deferred. B06-16 verified client/server existing contract scope complete; stable cross-page concurrent listing discovery remains BLOCKED on backend snapshot/cursor contract with change detection and authoritative ordering. Offset pagination cannot guarantee no omissions under concurrent mutations; this dependency remains explicitly open and must be resolved before full discovery acceptance. No new backend semantics, migration, financial approval or release approval. A01 independence, #140 portfolio reconciliation, all findings/residuals/browser/staging safeguards preserved. B06-22 next, not started. Engineering closure of supported scope only, not closure of remaining backend requirement or final integrated acceptance.


### A03 B06-22 engineering closure

B06-22 sequential engineering closure (supported durable recovery scope): exact synchronized implementation HEAD e7be4378eb6524fc781499a964b1593dfb02de49, main e46a855b1f5a92c2bf78a7412cae1ef38c038568. Investor 49195960735/job 151341961890 passed strict analysis (zero issues), 302/302 Flutter tests, both definitive rejection ineffective-delete regressions (retained original and replacement intent), and actual Web compilation. Draft final Web gate 151342995018 explicitly DEFERRED. Native workflow 49195960726 policy passed, Android/iOS skipped, gate 151341928183 explicitly DEFERRED. Deal Broker 49195960712/job 151342043025 passed strict analysis, 161/161 and Web build, native gate 151343010404 explicitly DEFERRED. Supported persistence, read-back, same-key recovery, original review, uncertain outcome, session fences and cleanup reconciliation engineering verified. IBD-22 remains BLOCKED: owner-scoped authoritative contribution outcome discovery, including lost local storage, not exposed by current gated contribution POST replay or staff-only sales/overrun outcome contract. No new endpoint, gate bypass or claim of full outcome recovery. B06-16 stable snapshot dependency remains open. B06-02/11/16/20/21/22/25 supported engineering scopes complete (7/25); final integrated engineering, browser/staging and blocked requirements separately retained. B06-23 next, not started. A01 independence, PR #140, all findings/residuals and financial safeguards preserved; no merge/deployment/live migration/financial activation.


### A03 B06-23 engineering disposition — browser blocked

B06-23 supported engineering disposition: exact synchronized implementation HEAD 98e349f2014b002c655d4d244a900cdd2feada9f, main de7e4a5f5d3b4db04c23413bf33d9fd214f55728. Investor 49197426845/job 151346831277 passed strict analysis (zero issues), 307/307 ordinary Flutter tests and actual Web compilation. Web final gate 151347896358 explicitly DEFERRED. Native policy passed, Android/iOS skipped; gate 151346730063 explicitly DEFERRED. Deal Broker 49197426897/job 151346953382 passed strict analysis, 161/161 and actual Web build. New participation-level Chrome contention/replay regression authored and statically analyzed, but not executed: existing production-investor workflow runs Chrome only on workflow_dispatch or per_pr browser mode; current consolidated deferral applies. No dispatch capability in connected tools. B06-23 test-authoring/static engineering scope closed; actual focused Chrome regression and mandatory consolidated browser acceptance explicitly BLOCKED pending real execution. Keep canonical B06-23 checkbox open, do not count as fully engineering complete or claim browser pass. Seven supported engineering scopes remain complete; B06-23 disposed as blocked, B06-24 next, not started. Retain IBD-22, B06-16 snapshot dependency, DEF-14, DEP-01, all findings, residuals, original branches, equity/portfolio main changes, A01 independence, financial safeguards, final integrated acceptance and staging UAT. No production command changes, deployment, merge, live migration or gate activation.

## Investor redesign browser check, 24 December 2026 (IR-18.03, IR-17.04; partial)

Source: branch `redesign/next-10` on `41872ad5` (app code unchanged by that branch). Release web builds with Flutter 3.50.2 from a temporary entry point, not committed, that runs the app against the in-process demo backend with synthetic data. No real sign-in, server or money. Browser: the desktop app's built-in Chromium on a Mac.

- At 375 × 812, Home, Opportunities, Portfolio, Wallet, Profile and Withdraw rendered with no visible clipping and no console errors. Screenshots were not kept in the repository.
- First frame in a 390 × 700 frame, 10 loads each on localhost: median about 187 ms for the untouched `manual-test` build (`0042b962`) and 189 ms for the redesign. `main.dart.js` is 3,731,224 and 3,778,504 bytes (about 1% larger). No target is set; performance measurement is Phase 2.
- Not covered: Safari, Firefox, real phones, the real sign-in, slow networks in a browser, and scrolling smoothness.

## Investor redesign hand-over, 24 December 2026 (IR-18.06)

State: [PR #212](https://github.com/shabibmr/shehnat/pull/212) is a draft into `manual-test`, not merged. Its head was `992ed122`; `redesign/finish` was five local commits ahead at `41872ad5`, and `redesign/next-10` adds tests and documents on top. None of these newer commits has a hosted run. No task in the [register](redesign/TASK_REGISTER.md) is accepted.

### Open blockers

| Blocker | Who |
|---|---|
| Hosted run on the exact head; the run on `992ed122` had two failing gallery contrast checks | Engineering |
| Component gate (C1B) and page-by-page screen review | Engineering, then owner |
| Enable Email/Password in Firebase and test registration, sign-in and reset | Owner |
| Release the ID expiry date: migration, server ([PR #217](https://github.com/shabibmr/shehnat/pull/217)) and both apps together | Engineering |
| Help wording approval (IR-14.05) and final legal copy from counsel | Owner |
| Late-recovery record not served to investors (GAP-038) | Backend |
| Screen reader checks on real devices; other browsers and phones | Owner or a tester with devices |
| Sync with `main` (stopped by the owner), then full CI on that head (IR-18.02) | Owner decision |
| Sign-off (IR-18.04) and staging acceptance (IR-18.05) | Owner |

### Rollback

1. Before merge there is nothing to roll back: leave PR #212 unmerged.
2. After merge, revert the merge commit on `manual-test` and rebuild web and native from the revert.
3. Web: redeploy the previous web build. Record its commit before deploying the new one.
4. The ID expiry change includes a database migration and a server rule. Roll back server and both apps together; do not edit or remove an applied migration, add a forward one.
5. Staging has been changed by hand, so check what is running there before redeploying or rolling back.
