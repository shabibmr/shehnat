# SHEHNAT Admin — Financial rules and configuration

Branch: `feat/admin-configuration`

Baseline: `980154ceb7ae308da43c1bba364c055a452ae8e0` (main, includes ADM-006 + ADM-010 API contracts)

Created: 2026-12-11. Assigned tasks: 2. Completed in this workstream: 0 at creation.

Canonical tracker: [Admin TASKS.md](../../TASKS.md). This file is a scoped execution checklist, not a replacement for the canonical tracker. Original task IDs, priorities, status and scope are retained below. All tasks are pending; no implementation or UAT is claimed by this setup commit.

## Assigned tasks

- [ ] **ADM-072** — P1 · 31 Dec — Money rules (Shareholder share, Reserve fund, stand-in %, deposit timeout) change only by proposing and approving a new financial rule version. Backend: missing / policy. **[DEV]** — *Development:* pending; *CI:* no task-level passing evidence identified; *Main:* task not integrated; *Staging UAT:* not accepted / live evidence outstanding.

- [ ] **ADM-073** — P1 · 31 Dec — Expense categories, workflow and Step plan template publication. Backend: migration 045 and master-data.ts implement expense-category reads/writes; no corresponding Admin editor, workflow or Step plan publication established. **[DEV-PARTIAL]** — *Development:* partial; *CI:* workflow pass B31; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding.

## Implementation sequence and coordination

Coordinate financial rules with ADM-065 policy approval and Treasury; preserve immutable effective versions and controlled template publication. No financial activation.

## Parallel coordination & reservations

- **Reserved migration prefix(es):** `079`–`080` (`079` versioned financial rules `ADM-072`; `080` workflow & step-plan templates `ADM-073`).
- **Occupied prefixes:** `000`–`064` and `066`–`069` are merged on `main`; `065` is reserved by `be-20`; `070`–`073` are reserved by `inv-12`–`inv-15`; `074`–`078` and `081`–`086` are reserved across the other Admin parallel streams.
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

## ADM-073 expense category implementation candidate — 2026-12-12

- Reuses existing owner-only master-data read/write commands (045) and generated category request/response contract. Expense category editor supports separate pagination, create/edit, immutable code, parent hierarchy, sort, active status, version and required audit reason. Product category default routing preserved. No new backend grants, financial-rule activation or migration.
- API routing and stale-version denial regression authored; execution pending. Workflow/Step plan publication and ADM-072 remain open. Relevant Admin and backend contract files were verified identical to main at implementation start; branch synchronization and integration CI remain required. Browser acceptance is not claimed.

## Read-only configuration catalogue candidate — 2026-12-12
- ADM-072/073: migration 080 adds bounded owner-only financial rule/workflow/Step template metadata catalogue; no raw financial parameter projection, write or publication privileges. HTTP no-store, explicit response schema and defensive client decoder; read-only shared design-system display. SQL denial and client decoder tests authored, not run. Exact combined schema.d.ts generation required from CI; no fabricated declarations. Publication, proposal/approval policy and immutable edit commands remain open. Browser temporarily deferred on named candidates only.

## Integration checkpoint — 2026-12-12
Migration 080 retains its exact SQL blob `beeba82e20e2481d201c99f414be055389270ef1`. Main through 138 does not contain this identity; operator receipts have not established its applied status. Do not renumber or bypass append-only history until evidence is reconciled. Owner-only read-only scope and publication/financial policy blockers remain. Combined API regeneration and fresh CI pending.


## PR #87 engineering checkpoint — 2026-12-12
At synchronized head `158801e80461a0410c89853291b4952d7f139433`, API workflow 48946245849 (job 150542643893) passed generator repeatability, mandatory checked-in drift, contract tests and typecheck. Database 48946245791, backend 48946245832, PG18 48946245798, Admin build 48946245806, dependency evidence 48946245995, security 48946245866, adapters 48946245796 and calculator 48946245795 passed. Investor 48946245813 was still running at this checkpoint. New code requires fresh acceptance. No browser or UAT pass claimed.
ADM-072 financial version proposal/independent approval and ADM-073 workflow/Step publication remain open. Catalogue/expense categories candidate only. Migration 080 operator receipts unavailable; original identity and SQL unchanged.


## Admin Batch 2 synchronized completion checkpoint — 2026-12-12
Previous head cdb4cd20389be90ebfc223c144ba98d6a2e7efcd all 10 workflows passed (48984908521, 48984908562, 48984908548, 48984908563, 48984908512, 48984908515, 48984908669, 48984909158, 48984908603, 48984908576). Main 11e23f1381c54a9a546da53b1e151a7e6818548f includes accepted Backend Batch 3 migrations 139–142; Investor #89 reserves 143. Synchronized exact main blobs, preserving all backend residuals and canonical tracker histories. Batch 3 upgrade anchored to accepted main four-migration delta, with checksum and row assertions preserved; Batch 2 uses merged anchor. Main-generated schema is provisional pending actual combined API regeneration; no manual union. ADM-086 now consumes merged amendment-aware operations activity, including incident/amendment actions and current effective Step status basis; global overdue queue remains open. ADM-085 operations incident and write-off/resale proposals via existing idempotent endpoint with clean evidence reference, explicit confirmation and owner-scoped immutable recovery; no financial resolution added. Remaining safe functionality: cancellation discovery/refund receipts, exact net Treasury exposure, evidence selection, full amendment kinds, Broker decision, counterparty verification, template publication; policy-bound settlement/financial rule/resale/write-off execution and mandatory browser/staging UAT remain. No migration renumber or new migration; 080 deployed history unverified. All 14 Admin tasks remain tracked, all 25 Backend residuals preserved. No deployment, live migration, financial activation or merge.


## Admin Batch 2 cancellation, exposure and overdue completion checkpoint — 2026-12-12
Head 1ab7bee813b2fad6013d573aaf02d2a8895b5d43 passed all ten workflows (48988235128, 48988235086, 48988235091, 48988235116, 48988235110, 48988235071, 48988235212, 48988235087, 48988235075, 48988235914). Full retained branch audit: 139/139 complete non-truncated trees; Investor #89 143_investor_core_read_models.sql at e60ade6dee1f21947652a942f2cbde14b0352764 sole 143+ reservation. Staging read-only evidence 2026-12-12 14:56:02.563681 UTC, PG17.12, 51 receipts latest 20261210053245, no 080/144/145 or catalogue receipt, catalogue function absent; only managed SHEHNAT staging DB previously owner-confirmed. Candidate-only 080 -> 144 preserves exact blob beeba82e20e2481d201c99f414be055389270ef1, original branches untouched. Reserve 145 for new read models; Investor 143 must integrate before Admin 144–145; no live migration authorized. ADM-080: treasury-restricted cancellation discovery/read, maker-checker actions from server, source account and posted exact reversal evidence, current request version, immutable unresolved command protection; added new-contribution freeze during active cancellation, preserving existing preflight and gates. ADM-079: recorded Treasury outstanding principal net of refunds and validated posted settlement principal, exact signed Treasury/Reserve balances and unmatched count, not certified reconciliation. ADM-086: bounded global overdue queue from existing effective schedule/Step lateness. ADM-083 correction: migration 064 overrun_decide execute already atomically approves expense, as existing 064 test proves; redundant second approval command removed, actual immutable overrun evidence displayed. New SQL/API/UI tests authored; actual generated declaration must be recovered from hosted generator and fresh acceptance required. Remaining: actual buyer/supplier verification, Broker acceptance/decline and template publication, full amendment types/evidence selection, policy-dependent financial rule/settlement/resale/write-off decisions, task-level browser/staging acceptance. All 14 tasks and 25 Backend residuals retained. No deployment, live migration, financial activation, merge or other PR modification.


## Group 06 — initial CFG-03/08 catalogue and immutability acceptance candidate (2026-12-13)
Group 05 PR #120 merged at `16504ae3e6b09a5af460ed5bc6ba1ba42e7e447d` after exact ready HEAD a5955bc8ec6f879fecb117a93c42f5d74f3cd462 passed 12/12 workflow categories, PG17/18 240/240 each, Admin 141/141, DB 16/16, Investor 232/232 and actual Web/Android/iOS; [final evidence](https://github.com/shabibmr/shehnat/pull/120#issuecomment-7663475935). LST-01/02/06 scoped engineering integrated; policy and staging/cross-app residuals retained. Group 06 reuses migration 144 catalogue and merged expense category editor, existing immutable financial rules (001), workflow/steps (003), Step templates/items (005). ADR 0015 pins immutable approved versions; Financial Business Rules is a candidate, not approval. CFG-01–03 persistent proposal/independent approval/effective-version management and CFG-04–07 draft template editor/controlled publication remain unimplemented. Do not activate any financial rule or weaken maker-checker. This first safe slice validates recorded catalogue UUID/version uniqueness, bounded pages and effective intervals, isolates owner cache and makes stored status distinct from execution authority. Add actual restricted HTTP owner-only no-store catalogue tests, deny raw configuration writes, and rollback-only future-dated synthetic rule/workflow/template immutability tests. Tests authored, not yet run; no migration/contract, production approval or publication added. All eight packages remain open pending scope and acceptance. Canonical 57/102, 25 backend residuals, prior browser checkpoint 2bd7e04d and staging UAT retained. No live action.
