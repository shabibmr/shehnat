# ADM-006 task register

Baseline: 7301ca1110354db4c57c36218974ba2972981a84. Status is evidence-based; OPEN means not yet verified. DONE on 01 refers only to initial repository inspection. All dependencies reference ADM-006 suffixes. No completion implied by code authoring alone.

| ID | Task | Dependencies | Acceptance criterion | Status |
|---|---|---|---|---|
| ADM-006-01 | Audit latest main, dependencies and PRs | — | Latest commit, migration inventory and conflicts recorded | DONE (inspection; recheck before merge) |
| ADM-006-02 | Define local architecture and ports | 01 | Loopback-only ports, separate disposable database and signed identity service documented | DONE (documented architecture and ports) |
| ADM-006-03 | Isolated PostgreSQL 18 Compose service | 02 | Fresh PG18 starts with healthy service and isolated volumes | DONE (both PG18 browser jobs started Compose DB) |
| ADM-006-04 | Backend and Admin startup | 02 | Actual server and Vite proxy use npm ci and local URLs | DONE (actual backend and Admin startup reached Playwright) |
| ADM-006-05 | Start, stop, reset and health scripts | 03,04 | Documented commands work; reset explicit and local-only | DONE (CI job 149596253198 confirmed reset, second startup and health) |
| ADM-006-06 | Destructive-operation safeguards | 03 | Reject external database/hosts, shared volumes and unapproved reset | DONE (unconfirmed, remote, duplicate and shared-volume reset rejected; healthy stack retained in CI) |
| ADM-006-07 | Migration identities and ordering | 01 | Full filenames, ordering and identity validation recorded | DONE (both PG18 migration identity/order validations passed) |
| ADM-006-08 | PG18 complete validation | 03,07 | All migration/seed/smoke/race tests pass, PG17 retained | DONE (migration 069 PG18 PR/push and PG17 each 46/46, no skips) |
| ADM-006-09 | Separate database identities | 03,07 | Actual direct restricted runtime login; owner rejected | DONE (actual restricted server started; owner refusal startup check passed) |
| ADM-006-10 | Synthetic staff/customer fixtures | 07,09 | Owner, two reviewers, two finance, ops, suspended, investor, Broker reproducibly seeded | DONE (synthetic Broker and listing bootstrap completed) |
| ADM-006-11 | Registration, approval, listing and shipment fixtures | 10 | Representative assigned/unassigned, ordinary/shareholder, multi-shipment scenarios | DONE (real assigned/unassigned Broker, ordinary two-shipment and Shareholder fixtures verified) |
| ADM-006-12 | Evidence and financial rule fixtures | 10,11 | Synthetic clean/missing/denied evidence; approved test rules, no gate activation | DONE (synthetic clean and denied evidence, corrupted/unlinked listing evidence and approved synthetic rules verified in restricted backend and real KYC/Broker browser suites; closed gates) |
| ADM-006-13 | Isolated signed JWT/HTTPS JWKS | 02 | Ephemeral keys, actual verifier, no production bypass | DONE (actual signed HTTPS verification used in real API calls) |
| ADM-006-14 | Actual staff sign-in/out and /me | 04,10,13 | Browser uses real HTTP and persisted identity | DONE (actual owner browser login/settings/sign-out passed) |
| ADM-006-15 | Deny unauthorized roles and accounts | 14 | Customer, suspended and unprivileged routes rejected | DONE (customer/suspended denied and reviewer settings denied) |
| ADM-006-16 | Reject stale/expired/foreign/malformed tokens | 13,14 | Actual verifier rejects each without bypass | DONE (signed stale/foreign/expired/malformed and MFA negatives passed) |
| ADM-006-17 | Restricted runtime and protected writes | 09 | Startup guard rejects owner; protected financial writes denied | DONE (owner startup rejected; protected direct writes denied before/after browser and after rebuild) |
| ADM-006-18 | Approval queue and assignment race | 11,14 | Real browser assignment/unassignment, stale conflict and persisted state | DONE (concurrent assignment, unassignment and real browser reassignment verified) |
| ADM-006-19 | Investor KYC workflow | 11,12,14 | Real review, checks, evidence and decisions | DONE (PR/push 15/15: KYC review, checks, evidence recovery, return, reject, owner reopening, resubmit, final approval) |
| ADM-006-20 | Broker review and exposure validation | 11,12,14 | Individual/company review, exact exposure and decisions | DONE (both 16-scenario runs: company return/reject/reopen/resubmit, exact owner override and individual default approval passed) |
| ADM-006-21 | Listing review and assessment | 11,12,14 | Ordinary listing terms, plans, evidence, refusal/approval | DONE (PR/push 15/15: two shipments, assessment, return/approval/rejection; restricted listing evidence passed; exact escrow provisioning delta regression pending) |
| ADM-006-22 | Shareholder and gate rejection | 12,14,17 | Scoped classification/waiver, closed gate, no financial side effect | DONE (job 149605695125: independent HTTP 422 denial, unchanged exact ledger/account/contribution/approval/listing/action state) |
| ADM-006-23 | Master data and RBAC | 11,14 | Owner reads/edits, denied reviewer writes, audit | DONE (15/15: exact exposure audit, categories/goods mutations, country restriction/revoke, stale/unauthorized rejection) |
| ADM-006-24 | Evidence, errors and recovery | 12,14,17 | Denied evidence, stale data, request failures and recovery | PARTIAL (KYC recovery/isolation passed; transport alert selector failed; scoped alert and exact request/audit checks corrected pending CI) |
| ADM-006-25 | Browser framework | 02 | Real Chromium automation, no mocked API; reproducible dependency setup | DONE (real Chromium executed seven tests with locked dependencies) |
| ADM-006-26 | Browser/API acceptance scenarios | 14,25 | Scenario-level assertions and reports, no required skips | PARTIAL (15/16 PR and push; one transport alert selector failed) |
| ADM-006-27 | Fix actual integration defects | 18–26 | Root cause, regression test and verification for each blocker | PARTIAL (nine-gate inventory and shared-volume refusal passed; transport alert assertion corrected pending CI) |
| ADM-006-28 | PG18 and browser CI | 08,26 | New local-only job, existing PG17/financial suites retained | PARTIAL (PG17/PG18 passed, 15/16 browser PR/push; new head pending) |
| ADM-006-29 | Runbook and acceptance documentation | 05,26 | Commands tested, current auth and npm ci, evidence documented | PARTIAL (updated acceptance evidence; final green run pending) |
| ADM-006-30 | Final validation and merge | 27–29 | All applicable CI passes, acceptance evidence, both trackers reconciled | OPEN (required browser acceptance and merge pending) |

Initial local harness authored: PG18 Compose, separate restricted login, synthetic staff/KYC/Broker/listing fixtures, signed HTTPS JWT service and six browser scenarios. PG18 and browser CI pending. Remaining scenarios, actual decisions, persistence, full negative tokens, multi-shipment and recovery coverage must be completed. No staging acceptance. No parent completion.

Browser installation failure on initial head: runner OS incompatible; browser job pinned to Ubuntu 24.04. Added actual migration-owner startup rejection, exact SQLSTATE permission-denial assertion, expanded token negative cases and persisted assignment/KYC return assertions. CI pending.

52b58b3 manual SQL correction verified. First real browser execution: three passed, four failed (three UUIDv7 prefix selector collisions and dependent unassigned KYC review). Full request IDs now shown in queue and used for exact browser selection. Fresh combined CI and full acceptance still required.

UUIDv7 fix verified by push browser job 149589345549 (6 passed, 1 failed; KYC exact-label selector timeout). Explicit label fix and additional real browser/API acceptance tests authored; verification pending.

Combined migration 067 PR/push confirmed 6/7 browser tests and protected-ledger pre-probe. Added two-shipment fixture, audit verification and guarded reset/restart checks; keep these acceptance rows partial pending fresh CI.

61dec2a PR/push browser results 7/10. Added scoped KYC read projection correction, preserved production rate limiter and paced runner, recorded actual command responses. Verification remains pending.

Authored five further browser scenarios covering KYC recovery and lifecycle, company registration/owner override, ordinary listing approval/rejection and master-data audit. Await actual execution before accepting these rows.

At a8ceeea migration 069 PG17/PG18 all passed 46/46 tests. Extended company decisions, transport fault/retry and independent closed-gate financial state tests; browser verification pending.

Verified intermediate push job 149596253198 at 00f52a9: 10/10 browser tests, no failures/skips; guarded reset/restart completed, pre/post/rebuilt runtime checks passed. Two additional tasks now DONE (05,17). Expanded lifecycle and shared-volume guard remain pending. Do not infer expanded acceptance from this checkpoint.

Shared-volume refusal verified in jobs 149600142458, 149600121234, 149600827903. Exact gate assertion had wrong key; corrected inventory to nine observed false switches without modifying settings. Expanded browser execution pending.

At a8ceeea PR 48671205448 job 149597427183 and push 48671198640 job 149597405551 each passed 15/15, no failures/skips, pre/post/rebuilt runtime probes and confirmed reset. At 9ac1b43 PG17 job 149602986076 and PG18 jobs 149602985838 / 149602955231 each passed 46/46, including the scoped KYC projection assertions and listing evidence regression. Mark 12,19,21,23 done; expanded Broker correction, transport retry and independent gate denial pending. Strengthened ordinary and Shareholder financial reconciliation from counts to exact deterministic row snapshots across financial tables and scoped listing/approval/action state. Fresh CI required. Parallel PR #69 also uses 069; coordinate forward renumbering of its later top-up migration before combined acceptance, do not edit applied identities or another workstream here.

9ac1b43 PR job 149602986204 and push 149602955694 both 15/16. Company Broker full correction lifecycle and independent Shareholder 422 denial passed; nine required gates and shared-volume refusal verified before browser. Sole failure in scenario 4: exact text ignored ErrorNote's leading Error label. Scoped alert assertion now checks full message, exact intercepted request, actual network failure, no failed-download audit, actual PDF retry/no-store and exactly one successful audit. Latest exact snapshot assertions await CI. Migration collision coordination posted on #69 comment 7604225563; awaiting confirmed unique reservation. No merge.

At 68b0e58 PR job 149605695125 passed 14/16: original transport alert assertion plus ordinary approval exact snapshot failed. Exact independent Shareholder denial snapshot passed. Ordinary approval legitimately creates exactly one empty listing escrow account under migration 063; the new assertion now verifies that exact delta and every unchanged existing account, ledger entry, transaction, contribution and Shareholder record, and full equality on rejection. No financial policy or backend change. Combined with main 2d7e875 (ADM-084 migration 068), fresh validation required.

### ADM-006 combined backend regression — db8ef16
PG17 job 149612674579 and PG18 PR job 149612675602 each failed 1/46: committed manager draft assertion returned 0 rows immediately after HTTP 201; PG18 push 149612637440 passed 46/46. Root cause identified in app.ts: reply.send(201) inside tx callback precedes COMMIT. Same pattern in listing draft route corrected; response now emitted after awaited transaction. Added real delayed-COMMIT observation to both draft regressions and preserved immediate committed ownership/cross-customer denial. No change to grants, ownership, migrations, financial policy or gates. Prior browser push 149605674560 confirmed 14/16, same transport and legitimate empty escrow delta failures. Latest browser fixes and combined backend correction require fresh CI. Register 24 DONE, 5 PARTIAL, 1 OPEN; ADM-006 and staging UAT remain open. Migration #69 collision coordination outstanding.

### ADM-006 commit-order and exact escrow verification
At 3b5a579, PG17 job 149615300181 and PG18 PR/push 149615300228 / 149615279034 passed 46/46, no failures/skips, including real delayed-COMMIT application/listing regressions. Browser jobs 149612675191, 149612637924, 149615300801 and 149615279539 each passed 15/16: exact ordinary empty escrow delta and independent full-state Shareholder denial passed, nine gates and shared-volume guard passed before browser. Evidence test now passes real injected request failure, visible alert, no failed-download audit and actual retry HTTP 200, but Playwright response.body returned empty. Cause of empty inspection not established. Observe original application Blob at URL.createObjectURL handoff, preserve actual network and navigation, require MIME, exact fixture bytes, equality to earlier authenticated API bytes and existing no-store and exactly-one-audit checks. Fresh CI needed; no production evidence behavior changed. Main synchronized through d8dca92 (staging changes preserved); staging UAT remains outstanding. PR #69 migration conflict remains unresolved. Register 24 DONE, 5 PARTIAL, 1 OPEN. No live actions.
