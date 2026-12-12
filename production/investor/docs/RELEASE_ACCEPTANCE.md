# INV-18 — Investor release acceptance

Audit date: 11 December 2026 (IST). Audited main tree/commit: `396bc0a9644b3d939ee6eec6a937cccd42e824de`. Candidate branches are independent, not merged into one accepted release. **Release decision: BLOCKED.** No deployment, migration application, financial gate activation, signed-device acceptance or stakeholder approval is claimed.

## Candidate CI evidence (point-in-time snapshot)

| Task | PR | Exact head | Passed / observed | Failed | Pending |
|---|---|---|---:|---:|---:|
| INV-10 | [#66](https://github.com/shabibmr/shehnat/pull/66) | `d6b76facc47d3db428a1ab57f2c0e7a8c5e43c8c` | 2/2 | 0 | 0 |
| INV-11 | [#68](https://github.com/shabibmr/shehnat/pull/68) | `2b4f5aeb3a17b1f1d494f510da05df31dd6a8728` | 2/2 | 0 | 0 |
| INV-12 | [#69](https://github.com/shabibmr/shehnat/pull/69) | `08b480bcbc0863fe82c2461b86b043c03bb7c5f9` | 5/5 | 0 | 0 |
| INV-13 | [#70](https://github.com/shabibmr/shehnat/pull/70) | `75128d669a13bdde2395cd85a5ffdc1d69293330` | 1/5 | 0 | 4 |
| INV-14 | [#72](https://github.com/shabibmr/shehnat/pull/72) | `af341ae7232993f94e733080525d5bb87e2ef92b` | 5/5 | 0 | 0 |
| INV-15 | [#73](https://github.com/shabibmr/shehnat/pull/73) | `9b87992588f3e28e3bba4c191a2797e67d6c97f2` | 1/5 | 0 | 4 |
| INV-16 | [#74](https://github.com/shabibmr/shehnat/pull/74) | `e37cd671593592a29d6dcc5a3607ee2ff236cb81` | 0/2 | 0 | 2 |
| INV-17 | [#75](https://github.com/shabibmr/shehnat/pull/75) | `465c72ffee2602c0039f37530e64d38327671561` | 0/2 | 0 | 2 |

- INV-10: [Investor native build smoke](https://github.com/shabibmr/shehnat/actions/runs/48669669311) — success; [Production investor validation](https://github.com/shabibmr/shehnat/actions/runs/48669669087) — success
- INV-11: [Production investor validation](https://github.com/shabibmr/shehnat/actions/runs/48669541108) — success; [Investor native build smoke](https://github.com/shabibmr/shehnat/actions/runs/48669541130) — success
- INV-12: [Backend adapter unit tests](https://github.com/shabibmr/shehnat/actions/runs/48670979299) — success; [Production database validation](https://github.com/shabibmr/shehnat/actions/runs/48670979082) — success; [Production backend build and integration](https://github.com/shabibmr/shehnat/actions/runs/48670979316) — success; [Investor native build smoke](https://github.com/shabibmr/shehnat/actions/runs/48670979062) — success; [Production investor validation](https://github.com/shabibmr/shehnat/actions/runs/48670979008) — success
- INV-13: [Production investor validation](https://github.com/shabibmr/shehnat/actions/runs/48674355266) — queued; [Backend adapter unit tests](https://github.com/shabibmr/shehnat/actions/runs/48674355229) — queued; [Production database validation](https://github.com/shabibmr/shehnat/actions/runs/48674355191) — queued; [Investor native build smoke](https://github.com/shabibmr/shehnat/actions/runs/48674355186) — queued; [Production backend build and integration](https://github.com/shabibmr/shehnat/actions/runs/48674355190) — success
- INV-14: [Production investor validation](https://github.com/shabibmr/shehnat/actions/runs/48672363547) — success; [Investor native build smoke](https://github.com/shabibmr/shehnat/actions/runs/48672363200) — success; [Backend adapter unit tests](https://github.com/shabibmr/shehnat/actions/runs/48672363565) — success; [Production database validation](https://github.com/shabibmr/shehnat/actions/runs/48672363350) — success; [Production backend build and integration](https://github.com/shabibmr/shehnat/actions/runs/48672363284) — success
- INV-15: [Production investor validation](https://github.com/shabibmr/shehnat/actions/runs/48674336072) — queued; [Backend adapter unit tests](https://github.com/shabibmr/shehnat/actions/runs/48674336184) — queued; [Production backend build and integration](https://github.com/shabibmr/shehnat/actions/runs/48674336075) — queued; [Production database validation](https://github.com/shabibmr/shehnat/actions/runs/48674336047) — success; [Investor native build smoke](https://github.com/shabibmr/shehnat/actions/runs/48674335955) — in_progress
- INV-16: [Isolated investor demo validation](https://github.com/shabibmr/shehnat/actions/runs/48674443425) — queued; [Production investor validation](https://github.com/shabibmr/shehnat/actions/runs/48674443357) — in_progress
- INV-17: [Investor native build smoke](https://github.com/shabibmr/shehnat/actions/runs/48674517117) — queued; [Production investor validation](https://github.com/shabibmr/shehnat/actions/runs/48674517137) — queued

Corrections during audit:
- INV-13: initialize mock secure storage in wallet-route tests; rerun required.
- INV-15: replace obsolete debug switch navigation test with explicit server-granted equity fixture; rerun required.
- INV-16: use SDK-compatible material_ui dependency and retain import isolation check; rerun required.
- INV-17: dispose semantics handle before end-of-test verification; rerun required.

## Integration gates

1. Confirm each corrected head has passed every applicable required workflow. Recheck heads and base before merge; do not equate success on an older SHA with current validation.
2. Coordinate independently authored overlapping changes in API client, wallet routes, profile pages, shared financial scope, endpoint inventories, router tests and participation fixtures. Preserve all changes; reconcile endpoint counts, remove obsolete placeholders only where supported. Include the backend portfolio aggregation correction (#65) after its own review. Check migration ordering and collisions across all open backend work (065–072). Do not edit already applied migrations.
3. Validate the integrated revision using disposable PostgreSQL 18: migration history, constrained runtime roles, owner/recipient isolation, ledger reconciliation, race and idempotency tests, disabled-by-default gates. Re-run backend, database, investor web/browser, native and isolated demo checks at the exact integrated revision. A clean branch CI is not combined CI.
4. Verify deployment configuration and backup/restore, separate migration/runtime roles, staging project/issuer and audience, Firebase sign-in and account revocation, KYC document encryption/scanning, signed native build and device tests. Run existing staging security and hosting checks only against authorized staging after approved deployment. Synthetic accounts only; no shared staging money or real documents. Separate demo origin, no production cookies/API proxy, and confirm network isolation.
5. Record evidence and approvals below. Do not approve release while any required row is missing, failed, on another revision, or awaiting an approved policy. Financial execution is independently gated; no gate activation under INV-18.

## Required acceptance evidence

Record each row with exact integrated/deployed SHA, environment, date, tester/reviewer, evidence URL or internal reference and pass/fail. Do not store tokens, private evidence, personal data or connection strings in this file.

| Scope | Required evidence | State |
|---|---|---|
| Source and integrated CI | Merged revision, migration manifest, all applicable successful workflow links | Pending |
| Database & financial integrity | Restricted PostgreSQL integration, reconciliation, consent binding, exact replay, concurrency, unchanged gates | Pending |
| Firebase & sessions | Real configured synthetic login, token refresh, logout, revocation, account switching | Pending |
| Onboarding/KYC | Synthetic application, document scanning, maker-checker approval/rejection/return, cross-party denial | Pending |
| Investor read/write journeys | Listing, participation disabled gate, portfolio, wallet, top-up history, withdrawal restrictions, inbox, shareholder access | Pending |
| Payment and bank policies | Approved providers, bank onboarding, payout/reconciliation, approved legal/fee/risk policies or formal release exclusions | Pending |
| Notification policy | Approved event/recipient/template policy, preference and channel delivery acceptance or formal release exclusions | Pending |
| Equity policy | Approved capital/distribution policy and positive posted distribution reconciliation or formal release exclusion | Pending |
| Demo | Separate-origin artifact, network isolation, no real credentials or data, reset/expiry | Pending |
| Accessibility | Actual mobile/tablet/desktop, keyboard, screen-reader, scaling, language acceptance | Pending |
| Native builds | Approved signing, artifact identity, Android/iOS devices and Firebase callbacks | Pending |
| Security and dependencies | Independent authorization and dependency review, approved deployment and rollback evidence | Pending |
| Stakeholder decision | Authorized scope-specific UAT and release approval, recorded by reviewer | Pending |

Release exclusion requires explicit approved scope and enforcement, not merely absence of implementation. Production payment execution remains independently disabled. See `production/staging/BACKEND_ACCEPTANCE.md` and `production/staging/SECURITY_ACCEPTANCE.md`.

## Final decision record

- Integrated commit: not established
- Deployed revision: not verified
- Release scope/exclusions: not approved
- Reviewer and date: pending
- Decision: blocked

## 12 December 2026 — Temporary browser acceptance batching (PR #70)

Owner-authorized engineering merge exception only: all applicable non-browser checks (including restricted HTTP, PostgreSQL 17/18 and migration upgrades, generated API drift, financial/security tests, Flutter analysis and unit/widget, web compilation, Admin build and Android/iOS native smoke) remain mandatory. Admin Playwright, the Admin real local-stack browser job and Investor Chrome tests are deferred on automatic runs; manual workflow_dispatch retains the original full suites. Restore automatic browser execution with BROWSER_ACCEPTANCE_MODE=per_pr. No release exception: run and pass all outstanding suites against the integrated main revision after each ten merged PRs (or earlier before any release). Record exact SHA, run/job IDs, results and remaining deferred PRs. Do not count already completed pre-policy merges; #70 is the first candidate and counts only upon merge. Prior browser results remain historical evidence, not consolidated acceptance. Other PR branches and staging deployment workflow are untouched. Release, staging UAT, signed-device acceptance, financial reconciliation and approvals remain blocked until their existing criteria are met.

Prior in-flight Chrome job 150499791682 at 9d066e12 finished with 3 passed and 5 failed; Flutter analysis and all VM unit/widget tests passed before that step. The callback reported OutsideTestException, other cases did not dispatch or timed out. Removed zone-dependent test matchers from Web Locks/mock callbacks while retaining matching-intent and exclusive-lock assertions. This is an unverified test-harness correction, not proof that browser behavior is correct; the failure and corrected cases must be revalidated in the consolidated browser cycle. No production command or lock implementation changed.

## PR #70 synchronized browser deferral and engineering evidence — 12 December 2026

PR #70 at 0f732c1ca27a8ed6e06db0a13b4489c55ea96580 passed all ten non-browser workflows (API 48933629659, database 48933629712 including migration 070 job 150501630147, restricted backend 48933629713, PG18 job 150501637798, Investor analysis/unit/widget/web job 150501650253, Admin job 150501630323, Android 150501708307, iOS 150501708646, security 48933629671, financial calculator 48933629677, adapters 48933629666). All three browser paths were skipped. Prior Chrome failure and unverified harness correction remain recorded for consolidated acceptance. Main advanced to 66019de9b8f9a484c2564142313990fe86a94c2b via #58: preserve its automated merged-PR counter, fail-closed browser policy, exact-revision staging gate, BE-20-R1–R5 and all existing release safeguards. The consolidated integration workflow now includes Admin Playwright and Investor Chrome as separate jobs under the same browser-policy decision; exact revision release evidence requires all three successful actual browser jobs. Standalone Admin and Investor workflows retain manual dispatch, and automatic browser execution is deferred. The main policy counts distinct merges since the last accepted checkpoint; #70 counts once merged, not while open. Fresh combined non-browser CI and exact generated schema drift required before merge. Staging UAT, bank onboarding, external payout, financial reconciliation and policy approvals remain outstanding. No other PR changes, live migrations, deployments or gate activation.
