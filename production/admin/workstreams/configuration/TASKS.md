# SHEHNAT Admin — Financial rules and configuration

Branch: `feat/admin-configuration`

Baseline: `a9bc03831500dc07baa6d7bdf0da7b188ef413cb` (main)

Created: 2026-12-11. Assigned tasks: 2. Completed in this workstream: 0 at creation.

Canonical tracker: [Admin TASKS.md](../../TASKS.md). This file is a scoped execution checklist, not a replacement for the canonical tracker. Original task IDs, priorities, status and scope are retained below. All tasks are pending; no implementation or UAT is claimed by this setup commit.

## Assigned tasks

- [ ] **ADM-072** — P1 · 31 Dec — Money rules (Shareholder share, Reserve fund, stand-in %, deposit timeout) change only by proposing and approving a new financial rule version. Backend: missing / policy. **[DEV]** — *Development:* pending; *CI:* no task-level passing evidence identified; *Main:* task not integrated; *Staging UAT:* not accepted / live evidence outstanding.

- [ ] **ADM-073** — P1 · 31 Dec — Expense categories, workflow and Step plan template publication. Backend: migration 045 and master-data.ts implement expense-category reads/writes; no corresponding Admin editor, workflow or Step plan publication established. **[DEV-PARTIAL]** — *Development:* partial; *CI:* workflow pass B31; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding.

## Implementation sequence and coordination

Coordinate financial rules with ADM-065 policy approval and Treasury; preserve immutable effective versions and controlled template publication. No financial activation.

## Common delivery requirements

- Review current code and synchronize with main before implementation; preserve existing functionality and migration history.
- Coordinate unique migration numbering and shared backend/API changes with other streams before committing; do not overwrite other streams' work.
- Implement frontend, backend and database changes only as needed for assigned scope. Keep server authorization and restricted runtime safeguards intact.
- Add focused regression tests, including denied access, invalid input, stale versions, replay and concurrent operations where applicable.
- Run applicable lint/typecheck, unit, build, database and backend integration checks; record exact CI evidence and any remaining blockers.
- Update this scoped tracker and the corresponding canonical Admin tracker entries without replacing or reformatting unrelated tasks. Coordinate canonical tracker updates during PR integration.
- Commit, push and open a pull request when implementation is ready; do not merge without required review/CI.
- Staging UAT and business, financial and Sharia approvals remain separate. No deployment, live migration, financial activation or gate changes without explicit authorization.
