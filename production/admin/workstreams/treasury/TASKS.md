# SHEHNAT Admin — Treasury and finance

Branch: `feat/admin-treasury`

Baseline: `980154ceb7ae308da43c1bba364c055a452ae8e0` (main, includes ADM-006 + ADM-010 API contracts)

Created: 2026-12-11. Assigned tasks: 5. Completed in this workstream: 0 at creation.

Canonical tracker: [Admin TASKS.md](../../TASKS.md). This file is a scoped execution checklist, not a replacement for the canonical tracker. Original task IDs, priorities, status and scope are retained below. All tasks are pending; no implementation or UAT is claimed by this setup commit.

## Assigned tasks

- [ ] **ADM-076** — P1 — Overdue funding queue and treasury requests. Backend: ready. **[DEV-PARTIAL]** — *Development:* partial; *CI:* workflow pass B40; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding.

- [ ] **ADM-077** — P1 — Treasury decision and execution with maker-checker and replay-safe idempotency. Backend: ready; gated off in production. **[DEV-PARTIAL]** — *Development:* partial; *CI:* workflow pass B40; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding.

- [ ] **ADM-079** — P1 — Treasury and Reserve fund balances, exposure, funding history and reconciliation. Backend: existing treasury request list/detail and ledger/capital records are prerequisites; dedicated Treasury/Reserve balances, exposure, history and reconciliation UI/API remain incomplete. **[DEV-PARTIAL]** — *Development:* partial; *CI:* workflow pass B40; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding.

- [ ] **ADM-080** — P1 — Withdrawal approvals (finance; owner at USD 10,000 and above) and Cancelled-listing refunds. Backend: cancellation/original-source refunds (054, PR #43) and withdrawal decisions (055, PR #46) are merged with passing backend/database CI. Staff queues, actions, evidence and end-to-end acceptance remain. **[DEV-PARTIAL]** — *Development:* partial; *CI:* workflow pass B43,B46; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding.

- [ ] **ADM-081** — P1 — Settlement review: proposed by ops, approved by a different staff member (finance or owner), or sent back with a reason. Backend: missing / policy. **[DEV]** — *Development:* pending; *CI:* no task-level passing evidence identified; *Main:* task not integrated; *Staging UAT:* not accepted / live evidence outstanding.

## Implementation sequence and coordination

Complete treasury queue before decision/execution and related reconciliation. Use constrained commands, independent approval, idempotency, exact minor units and restricted runtime. Settlement proposal depends on Operations; no financial release or activation.

## Parallel coordination & reservations

- **Reserved migration prefix(es):** `081`–`082` (`081` treasury/reserve balances & reconciliation `ADM-079`; `082` settlement review `ADM-081`; `ADM-076`/`077`/`080` already use `052`/`054`/`055`/`064`).
- **Occupied prefixes:** `000`–`064` and `066`–`069` are merged on `main`; `065` is reserved by `be-20`; `070`–`073` are reserved by `inv-12`–`inv-15`; `074`–`080` and `083`–`086` are reserved across the other Admin parallel streams.
- **Generated API schema rule:** After any backend route schema change, run `npm run gen:api` in `production/admin` and commit `src/api/schema.d.ts` (never hand-merge `schema.d.ts`; regenerate after rebasing).
- **Canonical tracker rule:** Do not edit root `TASKS.md` or `production/admin/TASKS.md` until final PR integration to prevent cross-stream merge conflicts.

## Common delivery requirements

- Review current code and synchronize with main before implementation; preserve existing functionality and migration history.
- Coordinate unique migration numbering and shared backend/API changes with other streams before committing; do not overwrite other streams' work.
- Implement frontend, backend and database changes only as needed for assigned scope. Keep server authorization and restricted runtime safeguards intact.
- Add focused regression tests, including denied access, invalid input, stale versions, replay and concurrent operations where applicable.
- Run applicable lint/typecheck, unit, build, database and backend integration checks; record exact CI evidence and any remaining blockers.
- Update this scoped tracker and the corresponding canonical Admin tracker entries without replacing or reformatting unrelated tasks. Coordinate canonical tracker updates during PR integration.
- Commit, push and open a pull request when implementation is ready; do not merge without required review/CI.
- Staging UAT and business, financial and Sharia approvals remain separate. No deployment, live migration, financial activation or gate changes without explicit authorization.

## Candidate — 2026-12-12
- ADM-076: overdue queue, exact shortfall proposal with reason and confirmation, recent funding requests and detail/history using generated contracts.
- ADM-079: scoped per-request balance, remaining amount and journal/contribution readout; aggregate reserve/exposure/reconciliation remains unimplemented.
- ADM-080: paginated withdrawal queue and explicit versioned decision with reason; server enforces role and threshold. Cancellation/refunds and acceptance still open. No payout execution.
- ADM-077: review/execution controls not yet implemented; no client bypass of gates. ADM-081 remains policy/command dependent. No live changes or test pass claimed.

## Treasury command candidate — 2026-12-12
- ADM-077: generated review, execute and cancellation wrappers; maker/assignment/version/amount checks, explicit confirmation, gate-aware execution, server-owned replay identity, no automatic retries. Tests authored, not executed. Existing command remains authoritative; no live invocation.
- ADM-076: align proposal cap with SQL (1,000,000,000 cents). ADM-080: restrict displayed withdrawal decisions to valid request states. Listing cancellation/refunds remain separate.
- Temporary browser deferral is scoped to named Admin candidates. Non-browser checks retained. No release acceptance.


## PR #87 engineering checkpoint — 2026-12-12
At synchronized head `158801e80461a0410c89853291b4952d7f139433`, API workflow 48946245849 (job 150542643893) passed generator repeatability, mandatory checked-in drift, contract tests and typecheck. Database 48946245791, backend 48946245832, PG18 48946245798, Admin build 48946245806, dependency evidence 48946245995, security 48946245866, adapters 48946245796 and calculator 48946245795 passed. Investor 48946245813 was still running at this checkpoint. New code requires fresh acceptance. No browser or UAT pass claimed.
ADM-076/077/079/080 candidate queue, commands, request detail and withdrawal review retained. Aggregate reconciliation, cancellation/refunds, command journeys and ADM-081 independent settlement review remain open. No financial activation or approval claim.


## Admin Batch 2 expense and Treasury reporting increment — 2026-12-12
All ten workflows at f26040ee4032e7a9570599cedc787a17a442f040 passed (Admin 48947270071, API 48947270119, database 48947270136, backend 48947270120, PG18 48947270067, Investor 48947270078, dependency 48947270064, security 48947270117, adapters 48947270093, calculator 48947270076). ADM-083: operations-authorized unplanned expense proposal using the existing shipment endpoint; exact cents, mandatory active category and clean evidence reference, explicit confirmation, owner-scoped immutable recovery and same idempotency key. Existing overrun workflow linked; no expense payment or premature approval control. ADM-079: actual Treasury/financial overview and paginated date-bounded funding history using merged report APIs, independently timestamped balances and gross funding flows, no certification or invented net exposure. Missing account kinds not treated as zero. Expense approval/evidence selection, certified reconciliation, net exposure and ADM-080 cancellation/refund journey remain outstanding. Fresh CI required for this increment. Migration 080 unchanged pending independently verified applied-history receipts; preserve all 14 Admin task IDs, 25 Backend residuals, original branches, consolidated browser and staging UAT, closed gates. No deployment, live migration, financial activation or approval of reduced scope.


## Admin Batch 2 cancellation diagnostics and operations overview — 2026-12-12
All ten applicable workflows passed at 45c111c8a7d42cb52f2447722d3563b009100180 (Admin 48947686051, API 48947685771, database 48947685783, backend 48947685781, PG18 48947685829, Investor 48947685795, dependency 48947685858, security 48947685762, adapters 48947685822, calculator 48947685805). Main advanced to b8f22a3876824b685361b5674544a25182fb9d79 with only Deal Broker Mac mini CI and its documentation; synchronized without overlap or API changes. ADM-080: Treasury-authorized listing funding reconciliation view with exact cents, unmatched contribution counts, nullable escrow and funding-only match. Existing migration 054 cancellation command checks independent owner, original source, restrictions and gates; current API has no cancellation request discovery/read, requester projection, or per-contribution refund receipt projection. No cancellation mutation offered until safe review/recovery evidence exists; no manual IDs or guessed versions. ADM-086: operations-authorized global live listing/stage/expense overview and bounded UTC activity report, explicit non-amendment-aware coverage and no invented overdue rules. Regression tests authored; fresh acceptance required. ADM-083 expense decision following executed overrun, certified/net Treasury reconciliation, cancellation commands and refund receipts, global overdue queue and other outstanding functional/policy gaps remain open. Preserve all 14 Admin tasks, 25 Backend residuals, migration 080 unchanged pending verified deployed inventory, original branches, exact generated API, consolidated browser acceptance, staging UAT, closed financial gates. No deployment, live migration, or financial activation.


## PR #87 independent expense approval checkpoint — 2026-12-12
At 32a8fff9a2a1dcccefffc16624d3917d13a83497 eight completed workflows passed; backend 48984556644 and Investor 48984556574 still running at first verification. ADM-083: existing versioned expense approve endpoint wired in overrun workspace only for finance, selected proposed unplanned expense, matching executed overrun with exact amount/budget excess, matched reconciliation and open overrun gate; positive Treasury shortfall requires contribution and journal IDs. Fresh capability, expense and overrun reads before command, immutable confirmation fingerprint, session epoch checks and owner-scoped unresolved attempt record; no automatic replay or replacement on ambiguous receipt. Backend remains authoritative for requester separation, evidence and capital/budget checks. No pay/reject control added; expense creator not projected. Fresh unit and integration acceptance required. ADM-080 cancellation request/read/refund receipt contract still missing; new migration identity coordination blocked by open PR #89 reservation 139_investor_core_read_models and PR #90 reservation 139_outbox_queue_health plus 140–142; no change to either PR, no new migration or 080 renumber. BE-26-R2 deployed inventory evidence still open. ADM-079 certified/net exposure and ADM-086 amendment-aware overdue report remain open; do not preempt PR #90's 141 reporting candidate. Preserve all 14 Admin task identities and 25 Backend residuals, exact declarations, browser acceptance, staging UAT and all financial gates. No deployment, live migration or financial activation.


## Admin Batch 2 synchronized completion checkpoint — 2026-12-12
Previous head cdb4cd20389be90ebfc223c144ba98d6a2e7efcd all 10 workflows passed (48984908521, 48984908562, 48984908548, 48984908563, 48984908512, 48984908515, 48984908669, 48984909158, 48984908603, 48984908576). Main 11e23f1381c54a9a546da53b1e151a7e6818548f includes accepted Backend Batch 3 migrations 139–142; Investor #89 reserves 143. Synchronized exact main blobs, preserving all backend residuals and canonical tracker histories. Batch 3 upgrade anchored to accepted main four-migration delta, with checksum and row assertions preserved; Batch 2 uses merged anchor. Main-generated schema is provisional pending actual combined API regeneration; no manual union. ADM-086 now consumes merged amendment-aware operations activity, including incident/amendment actions and current effective Step status basis; global overdue queue remains open. ADM-085 operations incident and write-off/resale proposals via existing idempotent endpoint with clean evidence reference, explicit confirmation and owner-scoped immutable recovery; no financial resolution added. Remaining safe functionality: cancellation discovery/refund receipts, exact net Treasury exposure, evidence selection, full amendment kinds, Broker decision, counterparty verification, template publication; policy-bound settlement/financial rule/resale/write-off execution and mandatory browser/staging UAT remain. No migration renumber or new migration; 080 deployed history unverified. All 14 Admin tasks remain tracked, all 25 Backend residuals preserved. No deployment, live migration, financial activation or merge.


## Admin Batch 2 cancellation, exposure and overdue completion checkpoint — 2026-12-12
Head 1ab7bee813b2fad6013d573aaf02d2a8895b5d43 passed all ten workflows (48988235128, 48988235086, 48988235091, 48988235116, 48988235110, 48988235071, 48988235212, 48988235087, 48988235075, 48988235914). Full retained branch audit: 139/139 complete non-truncated trees; Investor #89 143_investor_core_read_models.sql at e60ade6dee1f21947652a942f2cbde14b0352764 sole 143+ reservation. Staging read-only evidence 2026-12-12 14:56:02.563681 UTC, PG17.12, 51 receipts latest 20261210053245, no 080/144/145 or catalogue receipt, catalogue function absent; only managed SHEHNAT staging DB previously owner-confirmed. Candidate-only 080 -> 144 preserves exact blob beeba82e20e2481d201c99f414be055389270ef1, original branches untouched. Reserve 145 for new read models; Investor 143 must integrate before Admin 144–145; no live migration authorized. ADM-080: treasury-restricted cancellation discovery/read, maker-checker actions from server, source account and posted exact reversal evidence, current request version, immutable unresolved command protection; added new-contribution freeze during active cancellation, preserving existing preflight and gates. ADM-079: recorded Treasury outstanding principal net of refunds and validated posted settlement principal, exact signed Treasury/Reserve balances and unmatched count, not certified reconciliation. ADM-086: bounded global overdue queue from existing effective schedule/Step lateness. ADM-083 correction: migration 064 overrun_decide execute already atomically approves expense, as existing 064 test proves; redundant second approval command removed, actual immutable overrun evidence displayed. New SQL/API/UI tests authored; actual generated declaration must be recovered from hosted generator and fresh acceptance required. Remaining: actual buyer/supplier verification, Broker acceptance/decline and template publication, full amendment types/evidence selection, policy-dependent financial rule/settlement/resale/write-off decisions, task-level browser/staging acceptance. All 14 tasks and 25 Backend residuals retained. No deployment, live migration, financial activation, merge or other PR modification.
