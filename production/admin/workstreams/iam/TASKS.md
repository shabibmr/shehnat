# SHEHNAT Admin — Identity and access management

Branch: `feat/admin-iam`

Baseline: `980154ceb7ae308da43c1bba364c055a452ae8e0` (main, includes ADM-006 + ADM-010 API contracts)

Created: 2026-12-11. Assigned tasks: 3. Completed in this workstream: 0 at creation.

Canonical tracker: [Admin TASKS.md](../../TASKS.md). This file is a scoped execution checklist, not a replacement for the canonical tracker. Original task IDs, priorities, status and scope are retained below. All tasks are pending; no implementation or UAT is claimed by this setup commit.

## Assigned tasks

- [ ] **ADM-021** — P1 · 31 Dec — Show the signed-in staff member's name and role. Backend: missing. **[DEV]** — *Development:* pending; *CI:* supporting workflow pass B31; not full acceptance; *Main:* prerequisite only; task not complete; *Staging UAT:* not accepted / live evidence outstanding.

- [ ] **ADM-020** — P1 · 31 Dec — Permission-aware navigation (server still enforces). **[DEV-PARTIAL]** — *Development:* partial; *CI:* workflow pass A8,A44; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding.

- [ ] **ADM-075** — P1 · 31 Dec — Owner staff/role management UI. Provision/status database commands exist (047); verify API coverage and complete role grant/revoke integration. **[DEV-PARTIAL]** — *Development:* partial; *CI:* workflow pass B31,B15; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding.

## Implementation sequence and coordination

Staff identity projection before permission-aware navigation and owner role management. Server-side checks remain authoritative; validate role revocation, unauthorized access and auditing.

## Parallel coordination & reservations

- **Reserved migration prefix(es):** `074` (`074_admin_staff_iam_*.sql` if DB changes are needed beyond `047`).
- **Occupied prefixes:** `000`–`064` and `066`–`069` are merged on `main`; `065` is reserved by `be-20`; `070`–`073` are reserved by `inv-12`–`inv-15`; `075`–`086` are reserved across the other Admin parallel streams.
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
