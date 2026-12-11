# SHEHNAT Admin — Review queue

Branch: `feat/admin-review-queue`

Baseline: `a9bc03831500dc07baa6d7bdf0da7b188ef413cb` (main)

Created: 2026-12-11. Assigned tasks: 2. Completed in this workstream: 0 at creation.

Canonical tracker: [Admin TASKS.md](../../TASKS.md). This file is a scoped execution checklist, not a replacement for the canonical tracker. Original task IDs, priorities, status and scope are retained below. All tasks are pending; no implementation or UAT is claimed by this setup commit.

## Assigned tasks

- [ ] **ADM-026** — P1 · 31 Dec — Show requested date, applicant name and step name. Backend: approval queue deliberately omits requested_at in app.ts; applicant/step projection and UI still needed. **[DEV]** — *Development:* pending; *CI:* supporting workflow pass B31; not full acceptance; *Main:* prerequisite only; task not complete; *Staging UAT:* not accepted / live evidence outstanding.

- [ ] **ADM-027** — P1 · 31 Dec — Filters by type and assignment; pagination beyond 100 rows. Backend: missing. **[DEV]** — *Development:* pending; *CI:* supporting workflow pass B31; not full acceptance; *Main:* prerequisite only; task not complete; *Staging UAT:* not accepted / live evidence outstanding.

## Implementation sequence and coordination

Coordinate approval queue response contracts with API tooling; retain assignment rules, stable ordering, authorization and pagination correctness.

## Common delivery requirements

- Review current code and synchronize with main before implementation; preserve existing functionality and migration history.
- Coordinate unique migration numbering and shared backend/API changes with other streams before committing; do not overwrite other streams' work.
- Implement frontend, backend and database changes only as needed for assigned scope. Keep server authorization and restricted runtime safeguards intact.
- Add focused regression tests, including denied access, invalid input, stale versions, replay and concurrent operations where applicable.
- Run applicable lint/typecheck, unit, build, database and backend integration checks; record exact CI evidence and any remaining blockers.
- Update this scoped tracker and the corresponding canonical Admin tracker entries without replacing or reformatting unrelated tasks. Coordinate canonical tracker updates during PR integration.
- Commit, push and open a pull request when implementation is ready; do not merge without required review/CI.
- Staging UAT and business, financial and Sharia approvals remain separate. No deployment, live migration, financial activation or gate changes without explicit authorization.
