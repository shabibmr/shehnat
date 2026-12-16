# SHEHNAT Admin — Review queue

Branch: `feat/admin-review-queue`

Baseline: `980154ceb7ae308da43c1bba364c055a452ae8e0` (main, includes ADM-006 + ADM-010 API contracts)

Created: 2026-12-11. Assigned tasks: 2. Completed in this workstream: 0 at creation.

Canonical tracker: [Admin TASKS.md](../../TASKS.md). This file is a scoped execution checklist, not a replacement for the canonical tracker. Original task IDs, priorities, status and scope are retained below. All tasks are pending; no implementation or UAT is claimed by this setup commit.

## Assigned tasks

- [x] **ADM-026** — P1 · 31 Dec — Show requested date, applicant name and step name. Backend: approval queue deliberately omits requested_at in app.ts; applicant/step projection and UI still needed. **[DEV]** — *Development:* pending; *CI:* supporting workflow pass B31; not full acceptance; *Main:* prerequisite only; task not complete; *Staging UAT:* not accepted / live evidence outstanding. — **Current reconciliation (2026-12-13):** Merged authorized queue date/applicant/step projection; migration 075, PR #84 and Admin/contract checks. Historical wording before this checkpoint is superseded for scoped engineering status. See canonical Admin TASKS and Group 01 evidence at `7622786e407d5bf2605f642b11d7cb3df569e290` (browser 49009193645). Staging UAT and exact-final-main release acceptance remain separate.

- [x] **ADM-027** — P1 · 31 Dec — Filters by type and assignment; pagination beyond 100 rows. Backend: missing. **[DEV]** — *Development:* pending; *CI:* supporting workflow pass B31; not full acceptance; *Main:* prerequisite only; task not complete; *Staging UAT:* not accepted / live evidence outstanding. — **Current reconciliation (2026-12-13):** Merged server-side filters and cursor pagination; migration 075, PR #84 and Admin/contract checks. Historical wording before this checkpoint is superseded for scoped engineering status. See canonical Admin TASKS and Group 01 evidence at `7622786e407d5bf2605f642b11d7cb3df569e290` (browser 49009193645). Staging UAT and exact-final-main release acceptance remain separate.

## Implementation sequence and coordination

Coordinate approval queue response contracts with API tooling; retain assignment rules, stable ordering, authorization and pagination correctness.

## Parallel coordination & reservations

- **Reserved migration prefix(es):** `075` (`075_admin_review_queue_*.sql` if SQL projection/filter/pagination needed).
- **Occupied prefixes:** `000`–`064` and `066`–`069` are merged on `main`; `065` is reserved by `be-20`; `070`–`073` are reserved by `inv-12`–`inv-15`; `074` and `076`–`086` are reserved across the other Admin parallel streams.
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

## Candidate implementation — 2026-12-11

- ADM-027: Candidate labelled type/assignment filters, clear action, loaded/matched counts and explicit 100-row server-limit disclosure. Retains server ordering, assigned reviewer and version checks; closes assignment picker on filter changes. Pure filter regression cases authored. This is deliberately a partial slice: actual server filtering and pagination beyond 100 are not implemented.
- ADM-026 remains pending: current contract omits requested_at and applicant/step name. No fabricated names or dates; migration/API/contract generation still required.
- Main synchronized within this commit. No backend schema, migration or financial changes; unit/build/browser CI not executed locally.

- [Shared design-system acceptance](../../docs/DESIGN-SYSTEM-ACCEPTANCE.md) applies; authoritative visual reference and rendered acceptance remain unverified. No canonical completion or release acceptance claimed.

## Second implementation slice — 2026-12-11

- ADM-026/027: authored migration 075 for the existing authorized queue scope, request date, step and current applicant/Deal Broker display names, server type/assignment filters and bounded stable timestamp/UUID cursor. Treasury subjects without an applicant project null. Existing queue and assignment commands unchanged. Synthetic 101-row regression authored; no database execution verified. Cursor is a live queue, not a snapshot.
- Remaining: actual restricted-runtime SQL acceptance, HTTP query/response contracts and exact regenerated declarations (coordinate PR #79), replace bounded client filters with server pages, browser authorization and design acceptance. No live migration applied. Both tasks remain unchecked.

## Third implementation slice — 2026-12-11

- ADM-026/027: additive authenticated `/api/v1/staff/approval-queue` HTTP route and explicit response/query schemas, no-store and existing authorization, exact opaque cursor timestamps. UI now uses server pages/filters and displays applicant, step and requested date, preserves assignment version checks and clears selection when paging. Treasury assignment remains on its separate workflow. Authored HTTP and defensive decoder tests; no test execution yet.
- Existing legacy `/staff/approvals` preserved. Exact `schema.d.ts` regeneration and adoption must follow actual generator artifact; no declaration fabricated, no drift check weakened. Expected schema drift until regeneration. PR #79 conflict coordination and real browser/database acceptance still outstanding. Both tasks unchecked.
