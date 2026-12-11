# SHEHNAT Admin — Listing management

Branch: `feat/admin-listings`

Baseline: `a9bc03831500dc07baa6d7bdf0da7b188ef413cb` (main)

Created: 2026-12-11. Assigned tasks: 3. Completed in this workstream: 0 at creation.

Canonical tracker: [Admin TASKS.md](../../TASKS.md). This file is a scoped execution checklist, not a replacement for the canonical tracker. Original task IDs, priorities, status and scope are retained below. All tasks are pending; no implementation or UAT is claimed by this setup commit.

## Assigned tasks

- [ ] **ADM-058** — P0 · 31 Dec — Revised terms UI and Broker acceptance/decline; backend supports three financial terms, not arbitrary term edits. Confirm remaining scope. **[DEV-PARTIAL]** — *Development:* partial; *CI:* workflow pass B31; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding.

- [ ] **ADM-059** — P0 · 31 Dec — Buyer and supplier verification. Backend: missing. **[DEV]** — *Development:* pending; *CI:* no task-level passing evidence identified; *Main:* task not integrated; *Staging UAT:* not accepted / live evidence outstanding.

- [ ] **ADM-066** — P1 · 31 Dec — Resale to a Shareholder: owner approval with market-price check. Backend: missing. **[DEV]** — *Development:* pending; *CI:* no task-level passing evidence identified; *Main:* task not integrated; *Staging UAT:* not accepted / live evidence outstanding.

## Implementation sequence and coordination

Confirm the supported revised-term scope; coordinate with Broker client and Operations (ADM-085) on resale workflow ownership, market-price evidence and approval. Do not bypass policy gates.

## Common delivery requirements

- Review current code and synchronize with main before implementation; preserve existing functionality and migration history.
- Coordinate unique migration numbering and shared backend/API changes with other streams before committing; do not overwrite other streams' work.
- Implement frontend, backend and database changes only as needed for assigned scope. Keep server authorization and restricted runtime safeguards intact.
- Add focused regression tests, including denied access, invalid input, stale versions, replay and concurrent operations where applicable.
- Run applicable lint/typecheck, unit, build, database and backend integration checks; record exact CI evidence and any remaining blockers.
- Update this scoped tracker and the corresponding canonical Admin tracker entries without replacing or reformatting unrelated tasks. Coordinate canonical tracker updates during PR integration.
- Commit, push and open a pull request when implementation is ready; do not merge without required review/CI.
- Staging UAT and business, financial and Sharia approvals remain separate. No deployment, live migration, financial activation or gate changes without explicit authorization.
