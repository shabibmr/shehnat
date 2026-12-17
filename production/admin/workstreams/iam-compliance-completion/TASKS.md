# Admin Group 04 — IAM, KYC and compliance completion

Branch: `feat/admin-iam-compliance-completion`

Base: `7622786e407d5bf2605f642b11d7cb3df569e290` (main, 2026-12-12)

Canonical plan: [COMPLETION_PLAN.md](../../COMPLETION_PLAN.md), Group 04. Canonical task IDs remain in [Admin TASKS.md](../../TASKS.md); this file records execution and evidence only.

## Scope

| Package | Work | Current disposition |
|---|---|---|
| IAM-01 | Complete staff enrollment verification. | **Scoped enrollment engineering verified at `a9e27a25b6348b9a7108ecc9ffbb8529310c47ea`; operator/live acceptance remains open.** Verify issuer/subject binding, audit, duplicate and operator-only access; live provisioning/provider checks depend on Group 02. |
| IAM-02 | Verify staff role assignment and revocation. | **Scoped engineering verified at `cc46d1ab2b101edc62d35a1bdf772be0a3f32f81`.** Existing non-owner staff management and operator reconciliation, role concurrency, pending-review assignment protection, final-role, versions and audit passed. Treasury-specific race and real operator recovery/acceptance remain open. |
| IAM-03 | Verify server-side permission boundaries for every staff role. | **Engineering verified — all 111 staff operation fixtures and scoped actual role matrix on PG17/18.** Staging/live acceptance and exhaustive record-level combinations remain open. |
| IAM-04 | Complete compliance-check validity handling against approved policy. | **Implemented in the ADM-037/038 candidate.** Owner decision 30 approves seven days for new checks. The review shows the recorded expiry and the approval command uses the latest current pass on the submitted revision. |
| IAM-05 | Integrate approved AML and sanctions screening. | **Manual workflow implemented in the ADM-037/038 candidate.** Owner decision 30 requires a manual sanctions lookup with a reference note. The reviewer records the result and reference. No provider integration is part of the approved workflow. |
| IAM-06 | Complete trading verification requirements. | **Blocked — evidence policy.** Await approved evidence standard and reviewer authority; do not infer verification from uploaded documents or manual notes. |
| IAM-07 | Validate KYC documents, secure preview and review history. | **Scoped backend/component engineering verified.** Authenticated assigned-reviewer history, denied access, no-store and private PDF response plus preview signature/size/type unit tests passed. Browser rendering/session transition and live scanner/storage acceptance remain open. |
| IAM-08 | Verify Return, Reject, Resubmit and owner-only Reopen. | **Scoped HTTP lifecycle engineering verified at `cc46d1ab2b101edc62d35a1bdf772be0a3f32f81`.** KYC and Broker Return/resubmit, Reject, owner-only reasoned Reopen, stale/replay and revision history passed. Cross-app browser and staging acceptance remain separate. |

## Source review checkpoint — 2026-12-12

Static source inspection completed on the branch base. This is not runtime or acceptance evidence.

### IAM-01/02
- `auth.ts` resolves a local account using the verified token issuer and subject, requires an active account, derives permissions from active roles, enforces the 15-minute token-age limit and conditionally requires Firebase TOTP for staff.
- Migration 074 provides self-identity and owner directory read models. The owner management command is narrowly scoped to existing non-owner staff; it blocks self/owner targets, owner-role grants, final-role removal and changes that would strand pending approval assignments. Commands are versioned, reasoned and audited.
- The named-staff provisioning function is deliberately not granted to the HTTP runtime. Identity provisioning remains an audited operator procedure; email is not an identity-binding key.
- Residual: the static review does not prove concurrent assignment safety, database grants on a live restricted runtime, Firebase subject correctness or real operator provisioning.

### IAM-03
- The shared `staff(actor, permission)` guard checks both staff account type and the server-derived permission. The token's email or client navigation does not confer permissions.
- Staff KYC detail/history/document reads require `application.review`; check/decision commands require `application.approve`. The database review function further enforces assignment and maker-checker constraints.
- Owner directory and management commands independently enforce owner capability in the database function. Registration reopen is checked in the backend and owner-guarded in the database command.
- Residual: a complete route-by-route matrix for owner, reviewer, operations and finance, plus direct unauthorized HTTP tests, is still required. Do not mark IAM-03 verified from these examples.

### IAM-07
- KYC document access uses an authenticated binary endpoint, `Cache-Control: no-store`, `nosniff`, scoped database authorization and encrypted evidence storage. The preview component uses an ephemeral Blob URL, validates the preview and revokes the URL on close/unmount; it does not use a public URL or query cache.
- Approval history is fetched only when explicitly opened, uses zero cache retention and reports truncation.
- Residual: actual browser PDF/image behavior, cross-party denial, stale/session-change response handling and restricted-runtime grants require executable tests.

### IAM-08
- KYC and Deal Broker decisions support approve/return/reject; non-approval decisions require reasons. Decision commands check version and maker-checker separation.
- Registration reopen is a separate backend command; database policy restricts it to owner authority and the client supplies a reason. Return/resubmission and final rejection need integrated Investor/Deal Broker browser verification.
- Residual: no fresh staging or cross-app acceptance is claimed.

## Execution sequence

1. Reconcile current source, generated contracts, migrations and tests against this branch base. Do not merge or cherry-pick historical feature branches.
2. Complete IAM-03 authorization matrix and add only missing focused denial tests. Cover direct API calls, not merely hidden navigation.
3. Verify IAM-01/02 provisioning and staff-management invariants. Preserve Firebase UID binding, audited operator provisioning, no self/owner mutation, no owner grant, no final active-role removal, stale-version checks and pending-review/treasury assignment protection.
4. Verify IAM-07 private document preview and approval history, including cross-party denial, session-change response discard, clean-only evidence, content type/size/signature and browser-specific PDF/image behavior.
5. Verify IAM-08 lifecycle across Investor and Deal Broker: return/resubmit, final rejection, owner-only reopen with reason, stale versions, duplicate/replay and concurrent decisions.
6. Verify IAM-04/05 against owner decision 30. Track Broker trading evidence under IAM-06 independently.
7. Run locked install, generated API drift, typecheck, unit/component, backend, database/restricted-runtime and exact browser acceptance on the final candidate. Record exact workflow IDs and SHA.
8. Update the canonical completion plan and task tracker only when the corresponding evidence exists. Open a PR for review; no self-merge.

## Acceptance invariants

- Firebase identity is bound by verified issuer and subject; email alone never links or provisions staff.
- Backend checks current active staff identity, role and permission for every protected operation. UI visibility is convenience only.
- Staff provisioning remains an audited operator process; no public staff enrollment or arbitrary identity-binding endpoint.
- Role/status changes are owner-only, versioned, reasoned and audited; preserve separation of duties and assignment safety.
- KYC documents and history are private, no-store and authorized on every request; no public URL or persistent browser cache.
- Return is correctable; Reject is final; reopening requires owner authority and a reason.
- Compliance validity, AML/sanctions provider status and trading-verification criteria remain unavailable until approved.
- No live Firebase configuration, staging migration/deployment, real customer data, financial activation or gate changes in this group.

## Evidence log

| Date | SHA / PR / workflow | Result |
|---|---|---|
| 2026-12-12 | Base `7622786e407d5bf2605f642b11d7cb3df569e290` | Branch created from current main. |
| 2026-12-12 | PR #100 / commit `203b1dc9801c1d2c6c7773cb16a71051e31535ea` | Workstream scope and static source review recorded. Documentation only; no tests or live acceptance claimed. |

## Current blockers

- Group 02: Firebase Identity Platform/MFA configuration and operator access.
- Group 03: restricted staging deployment and synthetic staff/account provisioning.
- IAM-04/05 require native PostgreSQL, hosted browser and staging acceptance of the manual workflow. See owner decision 30.
- Verify implementation of the company and individual Broker evidence requirements under IAM-06.

## IAM-03 engineering checkpoint — 2026-12-12

Candidate test commit: `650300beccb8bacdd5e53ac56f5430bb1f573abd`.
Test: `production/backend/tests/admin-iam-permission-matrix.test.mjs`, included by the existing backend test glob.

| Route/command family | Owner | Reviewer | Operations | Finance |
|---|---|---|---|---|
| Approval queue, assignment, history, comments, KYC and broker evidence/detail | application.review | application.review | HTTP deny | HTTP deny |
| KYC checks/decision and broker registration decision | application.approve | application.approve | HTTP deny | HTTP deny |
| Rejected registrations and reopen | owner SQL check after application.approve | owner SQL denies | HTTP deny | HTTP deny |
| Settings read | settings.manage | HTTP deny | HTTP deny | HTTP deny |
| Treasury requests read/execute | treasury.manage + domain controls | HTTP deny | HTTP deny | treasury.manage + domain controls |
| Staff self identity | staff | staff | staff | staff |
| Staff directory and role mutation | owner SQL check | SQL denies | SQL denies | SQL denies |

Matrix describes the expected boundaries for single-role fixtures on this scoped route inventory, not blanket access to each record. Assignment, maker-checker, current owner membership, financial gates and other domain restrictions remain authoritative. Permission fixtures represent only the permissions exercised by these routes, not complete role grants.

- 22 concrete HTTP method/path combinations. Tests cover no authentication, inactive/missing account, absent required TOTP, customer even with staff permissions, cross-role denial before any domain query or transaction, fresh permission lookup after revocation, and simulated owner SQL denial with rollback.
- Existing identity/owner SQL checks are unchanged. Simulated SQLSTATE 42501 proves HTTP translation, actor binding and rollback only; it is not proof of actual database role enforcement.
- Latest main had advanced 21 commits from the workstream base at reconciliation; shared backend app, manager and DB transaction guards used here were inspected on main. The branch is not synchronized or merged yet; recheck current main and integrate without reverting upstream work before consolidated verification.
- No tests executed in this checkpoint (intermediate commit uses `[skip ci]`; no authenticated local checkout or Node 24 test environment available here). Verify locked backend build/tests and actual restricted-runtime role/assignment tests on synchronized candidate. Full Admin domain route matrix, positive authorization/record isolation and live Firebase/browser acceptance remain open.
- No application, SQL, financial gates or staging changes. Canonical Admin task completion counts unchanged.

Next: finish IAM-03 residuals and verification before moving to IAM-01/02.

## IAM-03 synchronization and restricted-runtime candidate

- Synchronized branch with main `fb53f3b7e55062322ac883d33949c2e02fb0bfa6` via merge `d1ba276796556b6732727eb3658d3112428f09ed`. Verified zero commits behind and only the two workstream additions in the comparison. All 21 upstream commits preserved; no force push.
- Existing SQL smoke tests 074 cover owner-only commands, stale versions, role grants/revocation, final-role and owner-role denial, audit and runtime grants. Existing restricted staff-comment integration covers assignment isolation and concurrent reassignment.
- Add a dedicated actual restricted-login HTTP test using synthetic single-role owner, reviewer, operations, finance and customer fixtures on the existing disposable CI database. Verify identity/permission resolution, positive owner/reviewer queue, non-owner directory and management denials, settings and Treasury boundaries, and same-token role revocation. No actual financial command executed. Refuse non-local/non-CI database URLs.
- Consolidated CI requested through one final test commit without the skip marker; no pass claimed until workflow results are available. No live deployment or policy changes. IAM-03 remains in progress pending results and remaining domain inventory.

## IAM-03 CI verification checkpoint

Exact tested candidate `abf8a70c17abd3a2fa6671df70098e51c06dffd8`: all ten PR workflows successful. [PG17 backend](https://github.com/shabibmr/shehnat/actions/runs/49017614243) and [PG18 integration](https://github.com/shabibmr/shehnat/actions/runs/49017614203) job logs independently confirm 231/231 backend tests passed, zero failures/skips, including all 11 mocked IAM boundary subtests and the actual restricted-login IAM role/revocation test. [Database validation](https://github.com/shabibmr/shehnat/actions/runs/49017614162) passed all 14 jobs. The three browser jobs in the PG18 workflow were skipped, not accepted. Scope is the 22 HTTP combinations and real IAM role-boundary checks described above, not every Admin domain endpoint. No production application logic or migration changes. Canonical completion counts remain unchanged until the remaining scope is verified.

## IAM-03 cross-domain expansion — candidate

- Expanded the independent HTTP denial fixture inventory from 22 to 54 method/path combinations, including listing review/decision/evidence, configuration/master-data changes, shareholder changes, exposure defaults, Treasury/cancellation/withdrawal and expense commands. New fixtures use the owner/reviewer listing permission grants in migration 017. Unauthorized requests must stop before any domain query or transaction.
- Extend actual restricted-login test across owner-only audit, broker directory, management/compliance reports; owner/operations report access; owner/finance financial reports; and operations/finance capability discovery. Verify expected role boundaries in SQL as well as HTTP. No actual financial execution or successful business mutation in this expansion.
- Existing restricted-runtime tests cover domain-specific sale, amendment, overrun, proceeds, withdrawal, Treasury, waiver and export workflows; they remain separate record-level/financial acceptance tests. Do not treat this matrix as proof of every action/record combination. Shared customer/staff routes, delegated SQL command-level coverage and live staging acceptance remain separate residuals.
- Run one consolidated applicable CI batch on the expanded candidate. No result claimed until logs confirm execution. Canonical Admin completion counts unchanged.

## IAM-03 expanded candidate verification and inventory closure work

- Candidate `a265e475eed94012395ab242be15d1549d42e6b5`: all ten PR workflows passed. [PG17](https://github.com/shabibmr/shehnat/actions/runs/49019086241) and [PG18](https://github.com/shabibmr/shehnat/actions/runs/49019086229) logs independently show 231/231 backend tests passing, zero skipped or failed, including expanded HTTP and actual restricted role matrix. Three browser jobs remain deferred.
- Main advanced six Investor-only commits to `e3997b74bbb9464411ece968c0472f677f21222c`; synchronized without altering upstream files via `a59ba9adb074158b705e5bb26638528fe313ea6e`.
- Added explicit fixtures for the remaining 57 staff operations, bringing the expected inventory to 111 distinct method/path combinations. Assert equality with actual registered OpenAPI operations, including future drift detection; check anonymous/inactive/MFA denials and HTTP staff guards. For SQL-only routes, inject a synthetic SQLSTATE 42501 and verify verified-actor binding, safe denial and absence of commit. This is not proof of the underlying SQL policy.
- Expand actual restricted-login read-only report checks across all four single staff roles (activity, CSV, treasury export list). Existing real restricted command tests continue to cover their own business-state and record-level assertions. No financial execution, live data, or policy changes.
- Run consolidated CI once for the final inventory candidate. Full staff authentication fixture inventory and tested role boundaries are distinct from exhaustive role/action/record combinations, shared routes and live browser acceptance. No additional task completion claimed without evidence.

## IAM-03 verified engineering checkpoint

Exact candidate `b84678da9da48eaffe57c341d9b311ca075da4c7` passed all ten workflows. [PG17](https://github.com/shabibmr/shehnat/actions/runs/49020191490) and [PG18](https://github.com/shabibmr/shehnat/actions/runs/49020191585) logs confirm 238/238 backend tests passed each, zero failures/skips, exactly 111 staff operations reconciled, all remaining anonymous/inactive/MFA guards and SQL-denial delegation passed, and actual restricted role matrix passed. Existing restricted domain suites passed with this candidate as part of npm test. Three browser jobs skipped by existing policy. Engineering baseline accepted at the stated scope; do not claim exhaustive record/action combinations or live staging acceptance. Re-run on final integrated candidate.

Main advanced three commits (including migration 148 and investor bank account changes); synchronized without upstream replacement via `edd05624f6052d77d38a5f570496d31aa6e09ca3` with main `7fef865d08f60ff7fd244d9ac3b8d2e34c18ddde`. Earlier CI does not apply to this new exact head.

## IAM-01 enrollment engineering

- Existing operator CLI test covers dry-run, create, grant/revoke, activation/suspension and audit. Migration 047 smoke verifies operator-only SQL provisioning and stale status; 074 adds named staff provisioning. Both provider verification and operator authorization remain external requirements.
- Added `production/backend/tests/restricted-staff-enrollment.test.mjs` in `075f7b4d5a8cfa2eec9a4d004baf8ce5b2791857`: disposable PG17/18 only; operator SQL named enrollment, actual restricted login denial of provisioning, missing/mismatched issuer or subject, email-independent binding, required MFA, duplicate identities/email, non-owner denial and audit. Injected verifier is synthetic, not live Firebase signature verification.
- Review finding for IAM-02: two operator paths exist. Legacy Node CLI directly writes roles/status and differs from migration 074 owner management safeguards (versioning, pending assignment protection, final-role/self/owner-target restrictions). It is not granted to the API runtime; reconcile operator procedures before claiming consistent role-management acceptance. No operator policy or code changed in this checkpoint.
- Enrollment test not yet executed. Intermediate commit uses skip-ci to consolidate verification with IAM-02 work. No live provisioning or deployment performed. Canonical Admin counts unchanged.

## Exact-head evidence and IAM-02/07 regression candidate — 2026-12-13

- Verified synchronized `a9e27a25b6348b9a7108ecc9ffbb8529310c47ea` against main `e362fccbed2ae4e3b2985688b7ee8054ac41ad65`: 10/12 workflows successful; Investor aggregate gates 150817030834 and 150818335432 explicitly DEFERRED because draft, not compilation failures. PG17 49031399564 / 150816010279 and PG18 49031399584 / 150816010707 each executed 239 backend tests (PG17 log confirms 239 passed, zero failed/skipped); named enrollment and IAM role inventory passed on both. Admin build 49031399572 / 150816010406: 136/136 tests, production build and advisory verification; API drift 49031399558 passed; database 49031399583 14/14 jobs passed. Three browser jobs deferred; no browser or live acceptance inferred.
- IAM-02 candidate: expand existing disposable restricted runtime regression with concurrent owner role grants using the same version, one success and one stale denial, same-token permission refresh and revoke, final-role/owner-role denial, exact audit and version assertions. Existing command, SQL and authority unchanged. Operator CLI divergence and pending assignment/treasury concurrency remain to be reconciled.
- IAM-07 candidate: extend existing KYC end-to-end disposable regression with authenticated assigned-reviewer history, anonymous/customer/unassigned-reviewer denial, exact private PDF headers and history response bounds. Existing preview and download contracts unchanged. Browser session, rendering and live scanner evidence remain open.
- Reconciled nine stale scoped ADM checkboxes against the already checked canonical entries and historical Group 01 engineering evidence, without increasing the 57/102 count. IAM-04/05/06 remain policy-blocked; IAM-08 remains open. New candidate tests not yet executed; no merge, deployment, live migration, policy or financial activation.

## IAM-02/07 verified and operator/lifecycle candidate — 2026-12-13

Prior exact HEAD `773a020d4b098e56ea86e6ce63162749c103ccd0`: PG17 49032975057 / 150821103488 and PG18 49032975053 / 150821103992 both 239/239 passed, zero skipped/failures, including expanded role-concurrency and KYC history assertions and named enrollment. Admin 49032975039 / 150821103316 136/136; API 49032975023 and database 49032975027 (14/14) passed. Investor web aggregate 150822010148 deliberately DEFERRED; native still running at inspection. Three browser jobs deferred. No final acceptance inferred.

- New candidate delegates Node CLI ordinary staff grant/revoke/status to existing versioned owner_staff_manage command; enrollment uses existing operator-only iam_provision_staff. Shell status wrapper delegates to same management command. Explicit current version required; no-op/stale commands denied. Existing-owner management/recovery not authorized by this narrow path; separate operator decision required. No role grants or SQL migration changes. New tests cover dry-run, stale/last-role/owner-role denials, exact canonical audit and version changes, plus pending-review assignment denial through operator CLI. Treasury-specific concurrent acceptance still separate.
- IAM-08: expand existing KYC and Deal Broker disposable restricted HTTP regression for Return/resubmit, final Reject, owner-only reasoned Reopen, stale/replay rejection and immutable revision preservation. Cross-app browser/staging UAT separate. IAM-04/05/06 remain blocked. Candidate tests unverified until fresh CI. Canonical 57/102 unchanged.
- Candidate synchronized with main `842b5801ed31d0bd4c666606642d28e6aedbb9d9` in one merge-parent commit preserving latest Investor work. No live operation or financial activation.

## Scoped engineering verified — final acceptance candidate (2026-12-13)

PR #100 candidate `cc46d1ab2b101edc62d35a1bdf772be0a3f32f81`: 10/12 workflows successful; both failed aggregate gates explicitly report intentional draft DEFERRED (Investor web job 150824488821, native job 150823676292). PG17 49033679431 / 150823371727 and PG18 49033679442 / 150823372059 each 239/239, zero skipped/failed; logs confirm staff provisioning transactional lifecycle/audit, KYC and Broker lifecycle, restricted role matrix and named enrollment. Admin 49033679423 / 150823371582 136/136; Investor 49033679414 / 150823419098 217/217; API 49033679416 and all 14 DB jobs 49033679389 passed. Three browsers skipped, neither native build passed (both intentionally skipped). Existing preview validator tests cover matching PDF/JPEG/PNG signatures and invalid MIME/size/signature; no claim of browser rendering/session acceptance.

Scoped IAM-01/02/03/07/08 engineering is ready for final PR acceptance, not full release closure. IAM-04–06 policy/provider blockers, operator recovery, Treasury-specific concurrent assignment proof, exhaustive record-level combinations, actual Firebase/operator enrollment, scanner/storage, browser session/rendering and cross-app staging UAT remain explicit residuals. ADM-040/075 and canonical 57/102 unchanged until evidence closes remaining scope. All 25 backend residuals, financial controls, migration identities and browser policy preserved. Synchronize with main `17cae58b20253b10eaba3f4e90ce0c01356dfeab` without upstream changes, then request ready-for-review final CI; no merge before full exact-head acceptance and authorized review. No live operation.


## Final merged engineering checkpoint — 2026-12-13
PR #100 merged at `62098024bfc31a37750d231f5132bafa8f1ea812`, accepted head `6c9d382a1432d74e549343f770971bcffd524857`; all 12 final workflows passed ([evidence](https://github.com/shabibmr/shehnat/pull/100#issuecomment-7661421033)). Scoped IAM-01/02/03/07/08 integrated; IAM-04–06 remain blocked. Operator recovery, Treasury race, exhaustive record/action combinations, real provider and enrollment, browser rendering/session and cross-app staging UAT remain explicit. ADM-040/075 remain open; 57/102 unchanged. No policy, migration or financial activation.


## ADM-037/038 candidate checkpoint — 2026-12-17

The Admin now shows check expiry and records a dedicated manual sanctions lookup reference. The scoped approval command requires a current pass for all three checks on the application revision and rejects legacy sanctions notes without a recorded lookup reference. Existing timestamps and decisions are preserved. Admin build, 262 tests and API drift check passed locally. Embedded PostgreSQL 17.5 passed the migration chain, existing KYC smoke tests and targeted validity, reference, ACL and approval checks. Native PostgreSQL and real browser acceptance remain open. Migration 226 is a candidate identity pending integration coordination.
