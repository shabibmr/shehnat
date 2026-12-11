# SHEHNAT Admin — API tooling

Branch: `feat/admin-api-tooling`

Baseline: `980154ceb7ae308da43c1bba364c055a452ae8e0` (main, includes ADM-006 + ADM-010 API contracts)

Created: 2026-12-11. Assigned tasks: 3. Completed in this workstream: 0 at creation.

Canonical tracker: [Admin TASKS.md](../../TASKS.md). This file is a scoped execution checklist, not a replacement for the canonical tracker. Original task IDs, priorities, status and scope are retained below. All tasks are pending; no implementation or UAT is claimed by this setup commit.

## Assigned tasks

- [ ] **ADM-010** — P1 · 31 Dec — Generate API types (`npm run gen:api`) once routes declare response schemas. Backend: PR #78 (`feat/admin-api-contracts`) landed the offline generator (`scripts/generate-api.mjs`), `src/api/schema.d.ts`, drift CI (`production-admin-api-contracts.yml`), and 45 initial staff/domain contracts on `main`; 28 remaining staff operation contracts and full listing detail remain tracked under ADM-010. **[DEV]** — *Development:* partial (PR #78 merged on main); *CI:* PR #78 contract checks passed; *Main:* initial 45 contracts merged; remaining contracts open; *Staging UAT:* not applicable as standalone engineering/documentation task; integrated acceptance separate.

- [ ] **ADM-011** — P1 · 31 Dec — Component tests for the decision form, queue and error states; end-to-end tests for the main review flows. **[DEV]** — *Development:* pending; *CI:* supporting workflow pass A44; not full acceptance; *Main:* prerequisite only; task not complete; *Staging UAT:* not applicable as standalone engineering/documentation task; integrated acceptance separate.

- [ ] **ADM-012** — P1 · 31 Dec — Client error reporting with request IDs for support. **[DEV]** — *Development:* pending; *CI:* no task-level passing evidence identified; *Main:* task not integrated; *Staging UAT:* not applicable as standalone engineering/documentation task; integrated acceptance separate.

## Implementation sequence and coordination

Complete response schemas before regenerating types; coordinate shared staff route changes with all streams. Add focused component/E2E tests and sanitized error reporting without exposing tokens or personal data.

## Parallel coordination & reservations

- **Reserved migration prefix(es):** None (tests, Playwright harness, and request-ID correlation only).
- **Occupied prefixes:** `000`–`064` and `066`–`069` are merged on `main`; `065` is reserved by `be-20`; `070`–`073` are reserved by `inv-12`–`inv-15`; `074`–`086` are reserved across the other Admin parallel streams.
- **Generated API schema rule:** `src/api/schema.d.ts` is tracked and drift-checked on `main`. After any backend route schema change, run `npm run gen:api` in `production/admin` and commit `src/api/schema.d.ts` (never hand-merge `schema.d.ts`; regenerate after rebasing).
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

## Implementation update — 2026-12-11

- ADM-010: superseded local `export-openapi.mjs` draft after PR #78 merged offline `generate-api.mjs`, checked-in `src/api/schema.d.ts`, drift check CI, and 45 initial contracts into `main`. Remaining 28 staff operation contracts and full listing detail stay tracked for follow-up.
- ADM-011: added decision/error and review-queue component tests plus synthetic-browser approve/return/reject and failure flows, with Vitest/Playwright separation (`vite.config.ts`) and `ubuntu-24.04` runner pin in `production-admin.yml`. Remaining: passing CI and additional broker/listing/live integration coverage.
- ADM-012: server-issued UUID request correlation (`X-Request-ID`) and bounded support references with no raw messages, body or credentials, preserving `role="alert"` accessible text compatibility with ADM-006 browser tests. Remaining: passing CI; support delivery is manual (copyable reference), no telemetry service introduced.

All tasks remain unchecked until PR #79 verification passes. No production deployment, financial gate changes or live data used.


### ADM-010 coverage follow-up
- Audited the checked-in declarations at `bf058068`: 70 staff method/path operations; 42 have a declared success content schema and 28 lack one. The 45 initial contracts also include three non-staff session/metadata operations. Listing detail is one of the 28, not an extra operation.
- Added an offline live-route inventory regression test to the backend and contract workflow; newly uncontracted staff operations and loss of previously contracted success responses fail CI. Existing gaps remain explicitly listed; this is not full contract acceptance.
- Replaced the duplicate master row, shareholder candidate and shareholder review interfaces with generated aliases. No runtime authorization, response schema, financial logic, or migration changed. Fresh CI required. Complete each remaining producer contract and regenerate declarations from the actual backend before closing ADM-010.
