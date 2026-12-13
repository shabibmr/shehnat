# SHEHNAT Admin — Deal Broker management

Branch: `feat/admin-deal-broker`

Baseline: `980154ceb7ae308da43c1bba364c055a452ae8e0` (main, includes ADM-006 + ADM-010 API contracts)

Created: 2026-12-11. Assigned tasks: 1. Completed in this workstream: 0 at creation.

Canonical tracker: [Admin TASKS.md](../../TASKS.md). This file is a scoped execution checklist, not a replacement for the canonical tracker. Original task IDs, priorities, status and scope are retained below. All tasks are pending; no implementation or UAT is claimed by this setup commit.

## Assigned tasks

- [ ] **ADM-049** — P1 · 31 Dec — Exposure limit changes with history and Deal Broker suspension/reactivation. Default exposure command exists; per-broker lifecycle UI/API still needed. **[DEV-PARTIAL]** — *Development:* partial; *CI:* workflow pass B31; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding.

## Implementation sequence and coordination

Treat exposure changes and suspension/reactivation as audited, authorized lifecycle actions; coordinate with listing eligibility and financial restrictions.

## Parallel coordination & reservations

- **Reserved migration prefix(es):** `076` (`076_admin_deal_broker_lifecycle.sql` for exposure history & suspend/reactivate).
- **Occupied prefixes:** `000`–`064` and `066`–`069` are merged on `main`; `065` is reserved by `be-20`; `070`–`073` are reserved by `inv-12`–`inv-15`; `074`–`075` and `077`–`086` are reserved across the other Admin parallel streams.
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

- ADM-049: migration 076 adds an owner-only read directory with bounded keyset pages, exact exposure cents and independent role/profile versions. SQL regression authored for owner/reviewer/customer/suspended-owner boundaries, cursor and exact amounts. No lifecycle mutation or financial/eligibility change.
- Remaining: exposure history and safe suspension/reactivation semantics, financial concurrency acceptance, HTTP/generated API, UI and actual test execution. Main and open PR migration filenames checked with no 076 collision; applied environment inventory not verified. No live application of migration.
- [Shared design-system acceptance](../../docs/DESIGN-SYSTEM-ACCEPTANCE.md) applies to forthcoming UI. No visual or release acceptance claimed.

## Second implementation slice — 2026-12-11

- ADM-049: extended the unmerged, repository-only 076 migration with an owner-only exposure amendment command and bounded amendment history. Uses party-first locks consistent with migration 009/018, profile and role version checks, positive exact cents, audited old/new values and reason. Does not change listings or ledger entries. Added denial, precision, stale version and side-effect count regressions; unexecuted. Existing approved registration audit remains separate from amendment history.
- Remaining: suspension/reactivation rules and concurrency (including ongoing shipment responsibilities and funding eligibility), integration of initial approval history, HTTP/generated contracts, UI and full database/financial acceptance. No live migration or financial gate change. Do not alter 076 after it is applied; verify environment inventory at release. Task remains unchecked.

## Third implementation slice — 2026-12-11

- ADM-049: registered owner-scoped directory, exposure history and versioned exposure amendment HTTP routes and exact string schemas; mutation response follows commit. Added directory/history UI, reason and confirmation, stale-version handling, precise USD amount entry, pagination and defensive decoder tests. Initial approval history and suspension/reactivation remain outstanding; no new lifecycle policy assumed.
- Regenerate exact declarations from actual generator output and reconcile shared app/routes/layout with PR #79 and IAM/audit workstreams. Authored tests are unexecuted; restricted-runtime, lock concurrency, ledger reconciliation, browser and design acceptance remain open. No deployment, live migration or gate activation. Task remains unchecked.

## Fourth implementation slice — 2026-12-11

- ADM-049: added candidate audited, versioned owner-only suspension/reactivation SQL command, HTTP schema and confirmation UI. Conservatively blocks suspension with nonterminal listings or active shareholder designation; reactivation rechecks current KYC/account/party, exposure and restrictions without changing original approval. No listing, wallet, ledger or financial gate writes. Authored stale, denied, restriction and exact ledger snapshot smoke tests; unexecuted. Policy for active commitments and historical completed/cancelled financial dependencies still requires acceptance. Combined BE-20 concurrency, shareholder and funding compatibility, initial exposure approval history, exact generated declarations and actual browser/HTTP/DB tests pending. No live change. Task unchecked.


## LST-06 engineering candidate — 2026-12-13
Existing merged 076 owner-only command and history use separate profile/role versions, exact cents, initial default/override audit provenance and versioned lifecycle restriction. Add fresh reviewed-row matching, session-aware page-local command exclusion and visible recorded profile version; actual disposable restricted HTTP race, replay, history pagination and actor-isolation regressions authored. Existing SQL unchanged. No policy extension for suspension with active commitments. CI and staging acceptance pending; ADM-049 remains unchecked.


## LST-06 scoped engineering verified — 2026-12-13
Exact `1254f23a5fa855e7401fd760a8bbe9cb1f0c4f4e`: actual restricted exposure race/history regression passed on PG17 150858792267 and PG18 150858791691, 240/240 each with zero skipped/failed; Admin 150858792112 141/141. Confirmed one winner, stale/replay denial, exact cents and version, owner-only history and amendment, audited actor/reason, isolated paginated history, role-version change and unchanged financial snapshot. Synthetic approval-history fixtures do not establish business approval. Existing lifecycle limits and policy dependency retained. Final synchronized PR acceptance, browser/UAT outstanding; ADM-049 remains open.
