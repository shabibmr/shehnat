# SHEHNAT Admin — Treasury and finance

Branch: `feat/admin-treasury`

Baseline: `a9bc03831500dc07baa6d7bdf0da7b188ef413cb` (main)

Created: 2026-12-11. Assigned tasks: 5. Completed in this workstream: 0 at creation.

Canonical tracker: [Admin TASKS.md](../../TASKS.md). This file is a scoped execution checklist, not a replacement for the canonical tracker. Original task IDs, priorities, status and scope are retained below. All tasks are pending; no implementation or UAT is claimed by this setup commit.

## Assigned tasks

- [ ] **ADM-076** — P1 · 31 Dec — Overdue funding queue and treasury requests. Backend: ready. **[DEV-PARTIAL]** — *Development:* partial; *CI:* workflow pass B40; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding.

- [ ] **ADM-077** — P1 · 31 Dec — Treasury decision and execution with maker-checker and replay-safe idempotency. Backend: ready; gated off in production. **[DEV-PARTIAL]** — *Development:* partial; *CI:* workflow pass B40; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding.

- [ ] **ADM-079** — P1 · 31 Dec — Treasury and Reserve fund balances, exposure, funding history and reconciliation. Backend: existing treasury request list/detail and ledger/capital records are prerequisites; dedicated Treasury/Reserve balances, exposure, history and reconciliation UI/API remain incomplete. **[DEV-PARTIAL]** — *Development:* partial; *CI:* workflow pass B40; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding.

- [ ] **ADM-080** — P1 · 31 Dec — Withdrawal approvals (finance; owner at USD 10,000 and above) and Cancelled-listing refunds. Backend: cancellation/original-source refunds (054, PR #43) and withdrawal decisions (055, PR #46) are merged with passing backend/database CI. Staff queues, actions, evidence and end-to-end acceptance remain. **[DEV-PARTIAL]** — *Development:* partial; *CI:* workflow pass B43,B46; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding.

- [ ] **ADM-081** — P1 · 31 Dec — Settlement review: proposed by ops, approved by a different staff member (finance or owner), or sent back with a reason. Backend: missing / policy. **[DEV]** — *Development:* pending; *CI:* no task-level passing evidence identified; *Main:* task not integrated; *Staging UAT:* not accepted / live evidence outstanding.

## Implementation sequence and coordination

Complete treasury queue before decision/execution and related reconciliation. Use constrained commands, independent approval, idempotency, exact minor units and restricted runtime. Settlement proposal depends on Operations; no financial release or activation.

## Common delivery requirements

- Review current code and synchronize with main before implementation; preserve existing functionality and migration history.
- Coordinate unique migration numbering and shared backend/API changes with other streams before committing; do not overwrite other streams' work.
- Implement frontend, backend and database changes only as needed for assigned scope. Keep server authorization and restricted runtime safeguards intact.
- Add focused regression tests, including denied access, invalid input, stale versions, replay and concurrent operations where applicable.
- Run applicable lint/typecheck, unit, build, database and backend integration checks; record exact CI evidence and any remaining blockers.
- Update this scoped tracker and the corresponding canonical Admin tracker entries without replacing or reformatting unrelated tasks. Coordinate canonical tracker updates during PR integration.
- Commit, push and open a pull request when implementation is ready; do not merge without required review/CI.
- Staging UAT and business, financial and Sharia approvals remain separate. No deployment, live migration, financial activation or gate changes without explicit authorization.
