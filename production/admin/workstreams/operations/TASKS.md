# SHEHNAT Admin — Shipment operations

Branch: `feat/admin-operations`

Baseline: `980154ceb7ae308da43c1bba364c055a452ae8e0` (main, includes ADM-006 + ADM-010 API contracts)

Created: 2026-12-11. Assigned tasks: 4. Completed in this workstream: 0 at creation.

Canonical tracker: [Admin TASKS.md](../../TASKS.md). This file is a scoped execution checklist, not a replacement for the canonical tracker. Original task IDs, priorities, status and scope are retained below. All tasks are pending; no implementation or UAT is claimed by this setup commit.

## Assigned tasks

- [ ] **ADM-082** — P1 · 31 Dec — Step assignment, state changes, verification, required documents and skip approvals. Backend: shipment activation/start/complete/verify and evidence/history (056, PR #47) merged with passing backend/database CI; assignment and skip approvals not established; Admin operations screen missing. **[DEV-PARTIAL]** — *Development:* partial; *CI:* workflow pass B47; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding.

- [ ] **ADM-083** — P1 · 31 Dec — Live Step plan changes (reviewer approval; finance for cost changes) and unplanned Step costs. Backend: planned/unplanned expenses and controlled payments (057, PR #48) merged; live plan amendments and reviewer/finance approval remain open; approved plans must stay immutable, no in-place edits. Admin UI missing. **[DEV-PARTIAL]** — *Development:* partial; *CI:* workflow pass B48; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding.

- [ ] **ADM-085** — P1 · 31 Dec — Write-off and Resale proposals (ops) and approvals (a different staff member). Backend: missing / policy. **[DEV]** — *Development:* pending; *CI:* no task-level passing evidence identified; *Main:* task not integrated; *Staging UAT:* not accepted / live evidence outstanding.

- [ ] **ADM-086** — P1 · 31 Dec — Late and Overdue flags, Timeline view and operations dashboard. Backend: shipment execution progress/stage history (056, PR #47) is a foundation; late/overdue flags and operational timeline/dashboard still require implementation and acceptance. **[DEV-PARTIAL]** — *Development:* partial; *CI:* workflow pass B47; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding.

## Implementation sequence and coordination

Establish Step lifecycle before amendments and downstream operational views. Coordinate resale with Listings (ADM-066) and settlement handoff with Treasury (ADM-081). Preserve approved plans and policy gates.

## Parallel coordination & reservations

- **Reserved migration prefix(es):** `083`–`084` (`083` step assignment/skip/overdue `ADM-082`/`086`; `084` write-off & resale `ADM-085`; coordinate `ADM-083` amendments with `065` `be-20-shipment-amendments`).
- **Occupied prefixes:** `000`–`064` and `066`–`069` are merged on `main`; `065` is reserved by `be-20`; `070`–`073` are reserved by `inv-12`–`inv-15`; `074`–`082` and `085`–`086` are reserved across the other Admin parallel streams.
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
- ADM-082: listing-linked execution view with actor-aware start/verify and activation confirmation; exact current version, server gates, independent verification retained. Required document list is read-only; evidence completion, assignment and skips pending.
- ADM-083: scoped expense history, exact paid amounts and payment gate display; amendments/expense proposals pending BE-20 and verified evidence workflow.
- ADM-086: per-shipment ordered execution timeline; global dashboard and overdue policy remain pending.
- ADM-085: policy and independent write-off/resale commands not implemented. No migration, gate changes or acceptance claims. Defensive decoding and transition unit regressions authored, not run.

## Evidence completion candidate — 2026-12-12
- ADM-082: operations-owned in-progress Step completion through existing execution command; requires approved Step requirement projection and valid existing document version references, server enforces clean scans, ownership and mandatory evidence. No upload or bypass. Regression authored, not executed. Assignment and skip approval remain pending.
- ADM-083/086 expense history and timeline retained; amendments, proposals and overdue dashboard remain incomplete. Browser job deferred on named Admin candidates only; no live activation or test pass claimed.


## PR #87 engineering checkpoint — 2026-12-12
At synchronized head `158801e80461a0410c89853291b4952d7f139433`, API workflow 48946245849 (job 150542643893) passed generator repeatability, mandatory checked-in drift, contract tests and typecheck. Database 48946245791, backend 48946245832, PG18 48946245798, Admin build 48946245806, dependency evidence 48946245995, security 48946245866, adapters 48946245796 and calculator 48946245795 passed. Investor 48946245813 was still running at this checkpoint. New code requires fresh acceptance. No browser or UAT pass claimed.
- ADM-082/083/085/086: read-only effective plan, assignment presence, authoritative server Step/listing lateness, revised schedule, paginated amendment and incident history via merged migration 065 and existing GET /api/v1/shipments/:id/amendments. Exact cents and shipment identity validation; no amendment, incident, resale, write-off or settlement mutation added. Unit regressions authored. Assignment/skip/plan-change commands, unplanned expense workflows, independent decisions and global overdue dashboard remain open. Existing BE-20-R1–R5 and all financial gates remain intact.


## Admin Batch 2 command increment — 2026-12-12
At exact head `e2df52bdca8500f57160e5e2a3f2e28012b8f49e` nine completed workflows succeeded (Admin 48946597541, API 48946597529, database 48946597559, backend 48946597575, PG18 48946597509, dependency 48946597510, security 48946597537, adapters 48946597502, calculator 48946597514); Investor 48946597584 was running at verification. ADM-082/083: existing BE-20 duration, assignment and skip proposals exposed for pending Steps, exact plan/execution revisions, mandatory existing clean evidence reference, bounded reason, explicit confirmation and owner-scoped immutable session recovery with same idempotency key. ADM-085: existing versioned independent incident review/reject and delay-only resolution UI; server remains authoritative and financial resolution is unavailable. No new routes, migrations, execution gates or financial policy. Unit regressions authored; fresh acceptance required. Independent amendment approval (before/after review and finance), unplanned expenses, verified evidence workflow, financial incident resolution and global dashboard remain open. All 14 Admin Batch 2 parent tasks remain open; previous count of 13 was erroneous. Preserve all 25 Backend residual requirements, migration 080 identity pending deployed receipts, consolidated browser acceptance and staging UAT.


## Independent amendment review increment — 2026-12-12
PR #87 at f76e3614ca067a375e7a414fac636fe2762618d8 passed seven completed workflows including Admin build 48947005018, API 48947005075 and database 48947005028; backend 48947005030, PG18 48947005067 and Investor 48947005053 were still running at the checkpoint. ADM-082/083 now exposes immutable before/after Step snapshots including stages, evidence, assignments, verification and exact cost differences; versioned review/reject/cancel and distinct finance review via existing BE-20 commands. Approvals require server-reported open amendment gate and current base revision; finance cannot be the recorded reviewer. Requester identity is not projected by existing read endpoint; server enforces requester separation and reviewer assignment. Confirmation bound to snapshot, version, action, reason and session; receipt checked. No financial execution gate changes, new API declarations, migrations or policy. New tests require fresh CI. Remaining: full independent reviewer journey and browser acceptance, evidence selection, unplanned expense proposal/review, aggregate Treasury/Reserve reconciliation, cancellation/refunds, other outstanding tasks and policy decisions. All 14 Admin parent tasks and 25 Backend residuals remain open/preserved as applicable. Migration 080 applied-history evidence still unavailable; no rename. No deployment or live actions.


## Admin Batch 2 expense and Treasury reporting increment — 2026-12-12
All ten workflows at f26040ee4032e7a9570599cedc787a17a442f040 passed (Admin 48947270071, API 48947270119, database 48947270136, backend 48947270120, PG18 48947270067, Investor 48947270078, dependency 48947270064, security 48947270117, adapters 48947270093, calculator 48947270076). ADM-083: operations-authorized unplanned expense proposal using the existing shipment endpoint; exact cents, mandatory active category and clean evidence reference, explicit confirmation, owner-scoped immutable recovery and same idempotency key. Existing overrun workflow linked; no expense payment or premature approval control. ADM-079: actual Treasury/financial overview and paginated date-bounded funding history using merged report APIs, independently timestamped balances and gross funding flows, no certification or invented net exposure. Missing account kinds not treated as zero. Expense approval/evidence selection, certified reconciliation, net exposure and ADM-080 cancellation/refund journey remain outstanding. Fresh CI required for this increment. Migration 080 unchanged pending independently verified applied-history receipts; preserve all 14 Admin task IDs, 25 Backend residuals, original branches, consolidated browser and staging UAT, closed gates. No deployment, live migration, financial activation or approval of reduced scope.


## Admin Batch 2 cancellation diagnostics and operations overview — 2026-12-12
All ten applicable workflows passed at 45c111c8a7d42cb52f2447722d3563b009100180 (Admin 48947686051, API 48947685771, database 48947685783, backend 48947685781, PG18 48947685829, Investor 48947685795, dependency 48947685858, security 48947685762, adapters 48947685822, calculator 48947685805). Main advanced to b8f22a3876824b685361b5674544a25182fb9d79 with only Deal Broker Mac mini CI and its documentation; synchronized without overlap or API changes. ADM-080: Treasury-authorized listing funding reconciliation view with exact cents, unmatched contribution counts, nullable escrow and funding-only match. Existing migration 054 cancellation command checks independent owner, original source, restrictions and gates; current API has no cancellation request discovery/read, requester projection, or per-contribution refund receipt projection. No cancellation mutation offered until safe review/recovery evidence exists; no manual IDs or guessed versions. ADM-086: operations-authorized global live listing/stage/expense overview and bounded UTC activity report, explicit non-amendment-aware coverage and no invented overdue rules. Regression tests authored; fresh acceptance required. ADM-083 expense decision following executed overrun, certified/net Treasury reconciliation, cancellation commands and refund receipts, global overdue queue and other outstanding functional/policy gaps remain open. Preserve all 14 Admin tasks, 25 Backend residuals, migration 080 unchanged pending verified deployed inventory, original branches, exact generated API, consolidated browser acceptance, staging UAT, closed financial gates. No deployment, live migration, or financial activation.


## PR #87 independent expense approval checkpoint — 2026-12-12
At 32a8fff9a2a1dcccefffc16624d3917d13a83497 eight completed workflows passed; backend 48984556644 and Investor 48984556574 still running at first verification. ADM-083: existing versioned expense approve endpoint wired in overrun workspace only for finance, selected proposed unplanned expense, matching executed overrun with exact amount/budget excess, matched reconciliation and open overrun gate; positive Treasury shortfall requires contribution and journal IDs. Fresh capability, expense and overrun reads before command, immutable confirmation fingerprint, session epoch checks and owner-scoped unresolved attempt record; no automatic replay or replacement on ambiguous receipt. Backend remains authoritative for requester separation, evidence and capital/budget checks. No pay/reject control added; expense creator not projected. Fresh unit and integration acceptance required. ADM-080 cancellation request/read/refund receipt contract still missing; new migration identity coordination blocked by open PR #89 reservation 139_investor_core_read_models and PR #90 reservation 139_outbox_queue_health plus 140–142; no change to either PR, no new migration or 080 renumber. BE-26-R2 deployed inventory evidence still open. ADM-079 certified/net exposure and ADM-086 amendment-aware overdue report remain open; do not preempt PR #90's 141 reporting candidate. Preserve all 14 Admin task identities and 25 Backend residuals, exact declarations, browser acceptance, staging UAT and all financial gates. No deployment, live migration or financial activation.
