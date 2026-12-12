# SHEHNAT Admin — Identity and access management

Branch: `feat/admin-iam`

Baseline: `980154ceb7ae308da43c1bba364c055a452ae8e0` (main, includes ADM-006 + ADM-010 API contracts)

Created: 2026-12-11. Assigned tasks: 3. Completed in this workstream: 0 at creation.

Canonical tracker: [Admin TASKS.md](../../TASKS.md). This file is a scoped execution checklist, not a replacement for the canonical tracker. Original task IDs, priorities, status and scope are retained below. All tasks are pending; no implementation or UAT is claimed by this setup commit.

## Assigned tasks

- [x] **ADM-021** — P1 · 31 Dec — Show the signed-in staff member's name and role. Backend: missing. **[DEV]** — *Development:* pending; *CI:* supporting workflow pass B31; not full acceptance; *Main:* prerequisite only; task not complete; *Staging UAT:* not accepted / live evidence outstanding. — **Current reconciliation (2026-12-13):** Merged actor-bound staff name and active-role projection; migration 074, PR #84 and Admin/contract checks. Historical wording before this checkpoint is superseded for scoped engineering status. See canonical Admin TASKS and Group 01 evidence at `7622786e407d5bf2605f642b11d7cb3df569e290` (browser 49009193645). Staging UAT and exact-final-main release acceptance remain separate.

- [x] **ADM-020** — P1 · 31 Dec — Permission-aware navigation (server still enforces). **[DEV-PARTIAL]** — *Development:* partial; *CI:* workflow pass A8,A44; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding. — **Current reconciliation (2026-12-13):** Merged permission-aware navigation and session/access-scope reset; PR #84 and Admin unit/build. Historical wording before this checkpoint is superseded for scoped engineering status. See canonical Admin TASKS and Group 01 evidence at `7622786e407d5bf2605f642b11d7cb3df569e290` (browser 49009193645). Staging UAT and exact-final-main release acceptance remain separate.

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

## Candidate implementation — 2026-12-11

- ADM-020: Implemented candidate navigation filtering matching server application.review, listing.review, application.approve and settings.manage checks, preserving owner flag and explicit financial capabilities. Auth state changes recompute the links; regression cases authored. Direct URL access and all requests remain server-authorized; route/permission-revocation browser tests and acceptance still required.
- ADM-021 and ADM-075: still pending; /me lacks staff name/role and migration 047 has no complete staff-management HTTP surface. Do not infer identity or role from permission counts. API contract generation required before schema changes.
- Synchronized main within this commit; no backend schema, migration or financial changes. Unit/build/browser CI not executed locally.

- [Shared design-system acceptance](../../docs/DESIGN-SYSTEM-ACCEPTANCE.md) applies; authoritative visual reference and rendered acceptance remain unverified. No canonical completion or release acceptance claimed.

## Second implementation slice — 2026-12-11

- ADM-021/075: migration 074 authors explicit optional staff display name, self identity with active roles, paginated owner directory, and operator-only audited name and role updates with version checks. No fabricated names; no direct API grant for management writes, respecting migration 047. Role updates exclude owner targets, owner grants, self changes and revocation of the final active role (conservative candidate restriction, review required). Added synthetic denial, audit, stale version and grant/revoke regression. No execution evidence yet.
- Remaining: agree on safe owner UI command boundary for previously operator-only management, HTTP contract and real generated declarations, staff identity UI, actual role revocation/browser and restricted runtime acceptance. No Firebase changes or live migration; tasks unchecked.

## Third implementation slice — 2026-12-11

- ADM-021: added authenticated actor-bound `/staff/identity` route, concrete schema, no-store, client response validation and sidebar real staff name/email fallback plus active roles. Explicit unavailable/missing-name states; no inferred role. ADM-075: added owner-scoped paginated read-only directory API and UI. Management writes remain operator-only; no authority expansion. Authored HTTP/decoder tests; execution pending.
- Regenerate exact API declarations from actual generator output; no fabricated declaration and no weakened drift enforcement. Coordinate app.ts, App.tsx and Layout.tsx integration with other branches and PR #79. Actual permission revocation, owner management command boundary, browser and staging acceptance pending. Tasks remain unchecked.

## Fourth implementation slice — 2026-12-11

- ADM-075: added candidate narrow owner-only staff management command and confirmation UI for existing non-owner staff name/status and role grant/revoke. No direct table or original operator command grants; no provisioning or arbitrary identity binding. Blocks self/owner changes, final-role revocation and suspend/revoke with pending assigned approvals. This conservative restriction needs concurrency and policy acceptance; treasury assignment concurrency not yet proved. HTTP commit-before-response. SQL smoke authored, not run. Generated declarations, actual restricted runtime, HTTP/browser tests and CI remain outstanding. No live change. Task unchecked.

## Consolidated implementation follow-up — 2026-12-12

- ADM-020: root landing now derives from available navigation; refresh server access on window focus, remount the protected query cache when the actor's reported permission scope changes. Server authorization remains authoritative.
- ADM-075: migration 074 adds a narrow treasury assignment trigger that locks the active recipient and rechecks treasury eligibility after waiting, serializing assignment with staff management's target-user lock. This is an unverified candidate; no live migration or financial gate change.
- Shared session isolation: discard JSON and private Blob responses if the authentication epoch changes during body consumption; two deferred-body regression cases authored. No assertions removed.
- Implementation commits: 31c5233, db766f5, ba8d0cb, 7af15ac, 84b70a7. GitHub Actions execution intentionally deferred at the owner's request; these commits use [skip ci]. Combined local/CI acceptance, main synchronization, PR #79 contract reconciliation, policy and staging UAT remain outstanding. Do not mark tasks accepted on source review alone.
