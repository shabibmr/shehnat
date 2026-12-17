# SHEHNAT Admin — KYC review

Branch: `feat/admin-kyc`

Baseline: `980154ceb7ae308da43c1bba364c055a452ae8e0` (main, includes ADM-006 + ADM-010 API contracts)

Created: 2026-12-11. Assigned tasks: 2. Completed in this workstream: 0 at creation.

Canonical tracker: [Admin TASKS.md](../../TASKS.md). This file is a scoped execution checklist, not a replacement for the canonical tracker. Original task IDs, priorities, status and scope are retained below. All tasks are pending; no implementation or UAT is claimed by this setup commit.

## Assigned tasks

- [x] **ADM-039** — P1 — Inline document preview (PDF/image). **[DEV]** — *Development:* pending; *CI:* supporting workflow pass A8; not full acceptance; *Main:* prerequisite only; task not complete; *Staging UAT:* not accepted / live evidence outstanding. — **Current reconciliation (2026-12-13):** Merged private PDF/image preview with response and session guards; PR #84 and Admin unit/build. Live PDF/image and scanner acceptance separate. Historical wording before this checkpoint is superseded for scoped engineering status. See canonical Admin TASKS and Group 01 evidence at `7622786e407d5bf2605f642b11d7cb3df569e290` (browser 49009193645). Staging UAT and exact-final-main release acceptance remain separate.

- [ ] **ADM-040** — P1 — Review history and audit view per registration. Database history command exists (049); verify API and integrate UI. **[DEV-CANDIDATE]** — *Development:* paging candidate in draft PR #191 (migration 227); *CI:* workflow pass B31; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding.

## Implementation sequence and coordination

Preserve authenticated evidence access and avoid public URLs or caching sensitive documents. Verify scoped registration history and document access, including denial tests.

## Parallel coordination & reservations

- **Reserved migration prefix(es):** None expected (migration 049 approval history exists; ADM-039 is UI-only).
- **Occupied prefixes:** `000`–`064` and `066`–`069` are merged on `main`; `065` is reserved by `be-20`; `070`–`073` are reserved by `inv-12`–`inv-15`; `074`–`086` are reserved across the other Admin parallel streams.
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

- ADM-039: Private, explicit PDF/JPEG/PNG preview in KYC and Deal Broker review pages; validates MIME, bounded size and signature, revokes Blob URLs on close/unmount and discards late responses. Sandboxed PDF with existing open/download fallback. Unit regressions authored; actual browser PDF rendering, permission-denial and session-change integration checks remain outstanding.
- ADM-040: Existing migration 049 and generated history contract reused in both registration review pages; explicit on-demand scoped history, status/version, truncation notice and error/refresh states. No API or DB changes. Restricted-runtime history and real browser acceptance still required.
- ADM-040 (PR #191 candidate): History is no longer limited to the latest 100 actions. The panel adds Older, Newer and Latest controls; the API accepts an optional `before` UUID cursor and returns `nextCursor`, with pages bounded to 100 actions and database timestamp precision. Migration 227 adds the three-argument `staff_approval_history`, which rechecks reviewer permission and assignment on every page and rejects unknown cursors; the two-argument call and payload remain available. Exact-head CI, hosted browser and staging acceptance remain open.
- Both tasks remain unchecked. No local dependency execution available in this environment; CI and staging UAT pending. Main baseline synchronized in this candidate; no live changes.

## Design-system first pass — 2026-12-11

- Adopt [mandatory Admin design-system acceptance](../../docs/DESIGN-SYSTEM-ACCEPTANCE.md) for all five Batch 1 workstreams. Retrieved the user's design-system.pdf preview, but exact visual tokens were not legible and the original file could not be materialized. Repository accepted specification, prototype and operational CSS disagree; full visual conformity remains blocked on a readable authoritative reference.
- Refactored the KYC/Deal Broker evidence and history UI to shared components and centralized logical, token-based styling; no feature-local inline presentation styles. Evidence controls now wrap, have named disclosure states and a full-width private viewer. History unmounts its zero-retention query when closed and renders readable action/actor/assignee/step/reason rows, retry and truncation feedback. Shared accessible loading status/still skeleton and static rendering regressions authored.
- No backend/schema, global theme, migration, environment or financial gate changes. All visual/browser/authorization and CI acceptance items remain open. No new PR or CI rerun was requested solely for documentation.
