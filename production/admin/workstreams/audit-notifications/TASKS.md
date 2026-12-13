# SHEHNAT Admin — Audit and notifications

Branch: `feat/admin-audit-notifications`

Baseline: `980154ceb7ae308da43c1bba364c055a452ae8e0` (main, includes ADM-006 + ADM-010 API contracts)

Created: 2026-12-11. Assigned tasks: 2. Completed in this workstream: 0 at creation.

Canonical tracker: [Admin TASKS.md](../../TASKS.md). This file is a scoped execution checklist, not a replacement for the canonical tracker. Original task IDs, priorities, status and scope are retained below. All tasks are pending; no implementation or UAT is claimed by this setup commit.

## Assigned tasks

- [ ] **ADM-087** — P1 · 31 Dec — Audit log search and export (owner). Backend: missing. **[DEV-PARTIAL]** — *Development:* partial; *CI:* workflow pass B31; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding.

- [x] **ADM-088** — P1 · 31 Dec — Staff notification inbox. Backend: missing. **[DEV]** — *Development:* pending; *CI:* no task-level passing evidence identified; *Main:* task not integrated; *Staging UAT:* not accepted / live evidence outstanding. — **Current reconciliation (2026-12-13):** Merged recipient-scoped notification inbox, pagination and read markers; migration 086, PR #84 and historical browser acceptance. Event expansion remains open. Historical wording before this checkpoint is superseded for scoped engineering status. See canonical Admin TASKS and Group 01 evidence at `7622786e407d5bf2605f642b11d7cb3df569e290` (browser 49009193645). Staging UAT and exact-final-main release acceptance remain separate.

## Implementation sequence and coordination

Coordinate event contracts across streams; enforce owner-only audit export and staff notification scoping. Avoid exposing sensitive payloads or altering append-only histories.

## Parallel coordination & reservations

- **Reserved migration prefix(es):** `085`–`086` (`085` owner audit search/export `ADM-087`; `086` staff notification inbox `ADM-088`, align with `071` `inv-14-notification-inbox`).
- **Occupied prefixes:** `000`–`064` and `066`–`069` are merged on `main`; `065` is reserved by `be-20`; `070`–`073` are reserved by `inv-12`–`inv-15`; `074`–`084` are reserved across the other Admin parallel streams.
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

- ADM-087: migration 085 adds owner-only metadata search, action/entity/date filters and bounded cursor pages with timestamp/UUID tie-break. Raw audit details/request references are not projected. SQL regression authored for 101 equal-time events, denied access, invalid cursor and page bounds. Audit history unchanged. Export policy, HTTP/generated API, export format and UI remain required.
- ADM-088: pending; coordinate PR #72 investor notification migration 071 before designing staff read markers. No duplicate shared notification tables or migration 086 created.
- Main and open PR migration filenames checked with no 085/086 collision; applied environment inventory not verified. No live application of migration. SQL and integration CI pending.
- [Shared design-system acceptance](../../docs/DESIGN-SYSTEM-ACCEPTANCE.md) applies to forthcoming UI. No visual or release acceptance claimed.

## Second implementation slice — 2026-12-11

- ADM-088: inspected PR #72 at af341ae7 and authored migration 086 using the existing notification table and read_at semantics, with staff-only recipient scoping, delivered in-app metadata, exact unread count, UUID cursor, idempotent read markers and account lock against suspension. No raw payload, template, duplicate index or delivery dispatch. Added synthetic 51-row, foreign access and replay regression. No execution evidence yet.
- Remaining: HTTP contracts, exact generated types, shared inbox UI, event production acceptance, and integrated migration 071/086 compatibility. ADM-087 export remains pending. No live migrations or release acceptance; both tasks unchecked.

## Third implementation slice — 2026-12-11

- ADM-087: registered owner-scoped audit search HTTP route with concrete schemas, no-store and exact cursor. Added metadata search UI with action/entity/date filters and bounded fresh-authorized JSON page export; no raw details, unbounded bulk export or CSV. Full export policy and authorization/browser acceptance remain outstanding.
- ADM-088: staff-only notification GET/read command routes, commit-before-response, paginated inbox and read markers, defensive decoders and tests. Generic metadata only until approved event templates/production integration; no notification dispatch. Coordinate migration 071 with PR #72 and route integration with PR #79. Exact generated declarations still required; do not fabricate or weaken drift enforcement. Unit/HTTP/browser/SQL execution not verified. No live changes; tasks remain unchecked.

## Hosted acceptance correction — 2026-12-12
- Exact head eea95fd2: eight of nine workflows passed. Admin 48921299436 job 150460896570: strict typecheck, 87/87 Vitest tests (22 files), production build, 4/4 synthetic Chromium tests, lockfiles unchanged. API 48921299569 job 150460896767: generation, repeat check, artifact, mandatory tracked declaration diff, 94/94 audited operations, 19/19 contract tests, typecheck all passed. PG17 database 48921299438 and restricted backend 48921299369 (69/69, no skips), PG18 validation job 150460981919 (69/69, no skips), security 48921299395, financial 48921299367, adapters 48921299378, Investor 48921299355 passed.
- Real browser run 48921299364 job 150460981635: 16/17 passed. Staff assignment inbox test reached the Notifications page after successful recipient ownership, foreign read denial (404) and investor denial (403) assertions, then timed out at exact label Show. Source inspection identified an implicitly wrapped select whose option text can contaminate label matching. Give it an explicit separate label and associated id; use an exact accessible combobox locator and assert visible/enabled and initial/selected values. Preserve every prior read durability, recipient isolation, authorization and session-switch assertion. Fresh full browser acceptance still required; do not classify as passed. No live changes or policy/gate changes.

## Batch 1 engineering acceptance evidence — 2026-12-12
- Exact head `545f7901a19647cd0401065773ae4cf01911d85a`: all nine hosted PR workflows succeeded: API 48923265056, financial 48923265063, adapters 48923265112, security 48923265073, PG17 database 48923265057, backend 48923265067, Admin build/synthetic Chromium 48923265071, Investor 48923265087 and PG18/real browser 48923265058. Jobs 150467391156 (PG18) and 150467391317 (real browser) passed; real browser 17/17 including notification recipient isolation, durable read marking and staff switching. No waived checks.
- ADM-010/011/012: combined generated declarations, mandatory schema drift, component and review browser tests, server-generated safe support references accepted at that head. Prior exact artifact blob `603f34c86908c3576bc0f550bcdc8e80dc36bf30` retained. Main subsequently advanced to `13eb8082eb279c5b4acf2af738712d8b0ae77e02`: unrelated isolated Investor demo changes plus PR #85's 71-line Investor notification declaration addition, already byte-identical in the accepted combined generated schema. Preserve the exact combined generator output, not a manual union. Fresh synchronized-head checks required before merge.
- This is engineering evidence for the implemented Batch 1 scope, not staging UAT or complete policy approval. Keep enrollment/identity proof, Broker commitment lifecycle policy, export bounds approval, additional notification event policy, visual reference and live acceptance outstanding. Existing historical checkboxes retained until final task-level reconciliation; no deployment, live migration, Firebase or financial activation.

## Group 09 — first development iteration (2026-12-13)

Baseline `16504ae3e6b09a5af460ed5bc6ba1ba42e7e447d`. Dedicated draft candidate `feat/admin-audit-notifications-completion`; canonical task count remains 57/102, 45 open. Preserve all 102 ADM tasks and 25 backend residuals. Current CI Policy V2 replaces historical implementation instructions. No skip CI, deployment, live migration or financial activation.

- QLT-01 / ADM-087: existing migration 085 and owner-authorized metadata search/export retained unchanged (31-day interval, 1,000 rows, mandatory reason, auditable transaction). Add validated UTC calendar boundaries, block export while edits are unapplied, guard download against a changed API session, clear reason after success, and present retry/feedback. New filter unit regressions authored; exact-head acceptance pending. Do not widen export scope; policy acceptance remains open.
- QLT-02: only existing staff approval assignment producer is explicitly projected by migration 086. Other backend templates and in-app producers do not establish approved staff recipients/channels. Group 06 #121 and Group 07/08 must retain ownership of their own domain producers. No new events, channels, recipient rules, shared contracts or migration reservations introduced; coordinate exact event/recipient policies before further producer changes.
- QLT-03 / ADM-088: preserve server-side recipient-only selection, active staff check and idempotent committed read marker. Add focused read feedback, row context and page status. Existing historical real-stack acceptance is not fresh evidence.
- QLT-04–07 / ADM-092/093: localized audit/inbox accessible scroll region, minimum action targets, long-text wrapping, status/retry improvements; no shared theme or active feature screen redesign. Actual responsive renders at 320/360/768/1024/1440 CSS px, keyboard/screen reader/contrast and Chrome/Edge/Safari/Firefox acceptance remain pending. The authoritative PDF original bytes were not accessible per design acceptance record; preserve existing theme rather than inventing values.
- QLT-08/09 / ADM-098/099: retain deferrable Arabic/RTL and productivity scope; no new approval or completion.
- No SQL, generated schema, lockfile, financial commands or canonical tracker checkbox changes. Authored regressions have not been executed. Final exact-head engineering, consolidated browser acceptance, staging UAT and policy approval remain separate. The original historical `feat/admin-audit-notifications` named in this tracker returned 404 in compare at inspection; existing migration and code reused from main, no deletion or alteration of any retained branch.

## Group 09 — iteration 2 (2026-12-13)

Iteration 1 exact head `b491c42b2567efd05f4fa499dff7495240f4688e`: all six workflow runs successful; Admin 49051480140 job 150881333186 144/144 tests in 41 files; API 49051480141 job 150881333163 129/129 audited operations and 20 contract tests; PG18 49051480120 job 150881333195 240/240, zero skips. Investor native/web and Deal Broker policy gates successful (49051480134/49051480207/49051480164); platform builds and browser suites skipped, not acceptance.

Added three targeted API regressions (exact export payload, session-change response rejection, foreign/denied read marker), four synthetic Chromium scenarios (applied filters and metadata-only download, search recovery and 320/360/768/1024/1440 scoped layout, pending export during staff replacement, persistent read feedback/recipient switch). Scoped intrinsic sizing guards prevent long rows/inputs from expanding audit/inbox grids. Tests authored, not yet executed. Existing browser deferral policy unchanged; actual rendered and assistive-technology evidence remains open.

Groups 06 #121, 07 #122 and 08 #124 inspected via current PR file inventories: no audit/notification/SQL/generated API changes identified in their current deltas. Future producer additions remain with the respective domain owners and approved event/recipient policy; no new recipient/channel assumption or migrations. Canonical tracker unchanged (57/102); retain all 25 backend residuals, QLT-08/09, original branches, financial safeguards, exact-main browser and staging UAT. No unrelated PR edits or release actions.
