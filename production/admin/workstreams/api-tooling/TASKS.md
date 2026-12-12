# SHEHNAT Admin — API tooling

Branch: `feat/admin-api-tooling`

Baseline: `980154ceb7ae308da43c1bba364c055a452ae8e0` (main, includes ADM-006 + ADM-010 API contracts)

Created: 2026-12-11. Assigned tasks: 3. Completed in this workstream: 0 at creation.

Canonical tracker: [Admin TASKS.md](../../TASKS.md). This file is a scoped execution checklist, not a replacement for the canonical tracker. Original task IDs, priorities, status and scope are retained below. All tasks are pending; no implementation or UAT is claimed by this setup commit.

## Assigned tasks

- [x] **ADM-010** — P1 · 31 Dec — Generate API types (`npm run gen:api`) once routes declare response schemas. Backend: PR #78 (`feat/admin-api-contracts`) landed the offline generator (`scripts/generate-api.mjs`), `src/api/schema.d.ts`, drift CI (`production-admin-api-contracts.yml`), and 45 initial success response contracts on `main` (42 staff + 3 common session/metadata); 28 of the 70 staff operations remain uncontracted, including full listing detail. Nine shared non-staff operations used by the Admin overrun/sales clients are tracked separately below. **[DEV]** — *Development:* partial (PR #78 merged on main); *CI:* PR #78 contract checks passed; *Main:* 42 staff + 3 common contracts merged; 28 staff gaps and 9 shared Admin-consumed gaps open; *Staging UAT:* not applicable as standalone engineering/documentation task; integrated acceptance separate. — **Current reconciliation (2026-12-13):** 129/129 scoped producer contracts, exact generated declaration equality and 16 serializer fixtures accepted in Group 01 (PRs #92/#97). Historical wording before this checkpoint is superseded for scoped engineering status. See canonical Admin TASKS and Group 01 evidence at `7622786e407d5bf2605f642b11d7cb3df569e290` (browser 49009193645). Staging UAT and exact-final-main release acceptance remain separate.

- [x] **ADM-011** — P1 · 31 Dec — Component tests for the decision form, queue and error states; end-to-end tests for the main review flows. **[DEV]** — *Development:* pending; *CI:* supporting workflow pass A44; not full acceptance; *Main:* prerequisite only; task not complete; *Staging UAT:* not applicable as standalone engineering/documentation task; integrated acceptance separate. — **Current reconciliation (2026-12-13):** 136/136 Admin unit/component tests, real-stack 17/17 and synthetic Admin browser 8/8 at Group 01 accepted scope. Historical wording before this checkpoint is superseded for scoped engineering status. See canonical Admin TASKS and Group 01 evidence at `7622786e407d5bf2605f642b11d7cb3df569e290` (browser 49009193645). Staging UAT and exact-final-main release acceptance remain separate.

- [x] **ADM-012** — P1 · 31 Dec — Client error reporting with request IDs for support. **[DEV]** — *Development:* pending; *CI:* no task-level passing evidence identified; *Main:* task not integrated; *Staging UAT:* not applicable as standalone engineering/documentation task; integrated acceptance separate. — **Current reconciliation (2026-12-13):** Merged safe request-ID support reporting; PR #84 and subsequent Admin/contract checks. Historical wording before this checkpoint is superseded for scoped engineering status. See canonical Admin TASKS and Group 01 evidence at `7622786e407d5bf2605f642b11d7cb3df569e290` (browser 49009193645). Staging UAT and exact-final-main release acceptance remain separate.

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

- ADM-010: superseded local `export-openapi.mjs` draft after PR #78 merged offline `generate-api.mjs`, checked-in `src/api/schema.d.ts`, drift check CI, and 45 initial contracts into `main` (42 staff + 3 common). The remaining 28 staff operation contracts include full listing detail; nine shared Admin-consumed operations are separate.
- ADM-011: added decision/error and review-queue component tests plus synthetic-browser approve/return/reject and failure flows, with Vitest/Playwright separation (`vite.config.ts`) and `ubuntu-24.04` runner pin in `production-admin.yml`. Remaining: passing CI and additional broker/listing/live integration coverage.
- ADM-012: server-issued UUID request correlation (`X-Request-ID`) and bounded support references with no raw messages, body or credentials, preserving `role="alert"` accessible text compatibility with ADM-006 browser tests. Remaining: passing CI; support delivery is manual (copyable reference), no telemetry service introduced.

All tasks remain unchecked until PR #79 verification passes. No production deployment, financial gate changes or live data used.


### ADM-010 coverage follow-up
- Audited the checked-in declarations at `bf058068`: 70 staff method/path operations; 42 have a declared success content schema and 28 lack one. The 45 initial contracts also include three non-staff session/metadata operations. Listing detail is one of the 28, not an extra operation.
- Added an offline live-route inventory regression test to the backend and contract workflow; newly uncontracted staff operations and loss of previously contracted success responses fail CI. Existing gaps remain explicitly listed; this is not full contract acceptance.
- Replaced the duplicate master row, shareholder candidate and shareholder review interfaces with generated aliases. No runtime authorization, response schema, financial logic, or migration changed. Fresh CI required. Complete each remaining producer contract and regenerate declarations from the actual backend before closing ADM-010.

### ADM-010 operation-count reconciliation — 2026-12-11

Count an operation once per HTTP method + normalized OpenAPI path. Do not count response statuses, reusable schema definitions or duplicated client wrappers as operations.

| Scope | Operations | Contracted | Outstanding |
|---|---:|---:|---:|
| Staff-prefixed API (65 unique paths: 34 GET, 34 POST, 2 PATCH) | 70 | 42 | 28 |
| Common session / metadata (me, countries, categories) | 3 | 3 | 0 |
| Original ADM-010 counted scope | 73 | 45 | 28 |
| Shared non-staff APIs used by Admin overrun/sales clients | 9 | 0 | 9 |
| Expanded audited Admin scope | 82 | 45 | 37 |

The original 45/73 and staff-only 42/70 counts describe the same initial contract delivery with different denominators. Listing detail is one of the 28. The nine shared routes are not duplicates or extra staff operations; track them explicitly for full Admin client contract adoption and coordinate producer changes with other clients. Do not count unrelated Investor/Deal Broker APIs in this Admin inventory.

Exact baseline CI: API contract workflow 48803234806, job 150046577844, at `0a419fac4b295b10558a544f4f3b7ac175af4e6c`: 13/13 tests passed, staff inventory 42/70 (28 outstanding). The strengthened inventory test now reports all three disjoint scopes, detects deleted audited operations, new uncontracted routes and stale gap entries. Fresh CI required. No producer schemas or generated declarations changed in this reconciliation. Canonical tracker changes remain reserved for final integration per the coordination rule above.

### ADM-010 implementation candidate — full reconciled response inventory

- `8bc776281aed1f4fabe2958b4753108f9dddc5a0`: added 24 staff and seven shared success response contracts for sales, overrun, durable recovery and raw evidence. Producer review: migrations 060/064/067/068. Added serializer regressions for exact large cents, replay, nullable outcomes, abandoned command recovery and raw PDF/JPEG/PNG bytes.
- `5fcae1883d8241cdb3ee9d1b7e458ce104b4f824`: added the remaining four staff and two shared contracts for listing detail, funding reconciliation, cancellation, settings, proceeds and shipment expenses. Producer review: 001/005/051/054/057/061/063. Added serializer regressions for historical terms, nullable fields, settings JSON kinds, exact cents and both cancellation success statuses.
- Candidate source inventory: 70/70 staff, 3/3 common, 9/9 shared, 82/82 expanded. Each of the 37 previous gaps was replaced with an explicit registered response schema before removal from the gap baseline; all operations remain required in the inventory. This is authored coverage, not passing CI or completed generated client adoption.
- Last verified contract evidence remains 45/82 at `0a419fac` (workflow 48803234806, 13/13 tests, staff 42/70). Count reconciliation workflow 48805002892 and candidate workflow 48806175571 were queued when checked. Checked-in declarations still reflect the previous generator output: obtain exact regenerated declarations from the real backend CI artifact or equivalent generator output, commit them without manual editing, adopt generated client types, run full serializer and actual PostgreSQL/API regression acceptance. Until then ADM-010 remains unchecked and PR #79 stays draft. No migrations, authorization or financial gate changes; ADM-011 and ADM-012 remain intact.

### ADM-010 integrated serialization verification follow-up
- Added exact wire-to-producer equality assertions in existing disposable PostgreSQL integration suites: listing detail compared with the original manager detail projection; restricted sales, overrun and proceeds reads compared with their effective SQL JSON results; replay responses compared with immutable recorded outcomes; recovery list responses compared with their actor-scoped SQL producer. Existing denial, concurrency, financial gate and ledger assertions retained. These tests are authored, not yet executed at this head.
- Moved backend contract tests before the mandatory checked-in declaration diff within the dedicated contract workflow (generation and artifact upload still precede both; mandatory tracked-file and byte-for-byte diff checks remain unchanged). This provides independent backend coverage/serialization evidence while the regeneration commit is outstanding; it does not permit a stale schema to pass CI.
- At `2005984a77f0445c715f50471b02bad694152231` the generation jobs 150052847202 (48805002892), 150057016544 (48806175571) and 150057653518 (48806353159) were queued, with no steps executed and no artifacts listed. Previous verified head `0a419fac` contract 48803234806 and PostgreSQL integration 48803234945 passed. No new verified 82/82 result or generated declaration identity yet. Do not mark ADM-010 accepted until exact generator output, generated client adoption and fresh CI are verified.


## Batch 1 consolidated source reconciliation — 2026-12-12

- Source changes from PR #79 at f6a6edf6 have been reconciled into feat/admin-batch-1-integration, without merging that PR. Existing staff session epoch and body-consumption isolation, Batch 1 route registrations, restricted transactions, financial gate checks and prior workflow runner configuration remain intact.
- ADM-010: ported all 37 outstanding response contracts from PR #79 (settings, listings, funding, expenses, sales, proceeds and overrun); added the 12 additive Batch 1 staff methods to the required operation inventory. Source-level candidate scope: 82 staff + 3 common + 9 shared = 94 operations. This is NOT verified runtime coverage. Serializer and exact producer equality regression cases retained. Generated declarations still require exact regeneration from the combined backend and remaining client wrappers must be reviewed for generated type adoption. Do not hand-edit declarations or weaken the mandatory drift check.
- ADM-011: decision form, paginated queue projection and existing producer regression coverage authored, not executed. Synthetic browser cases from PR #79 still need adaptation to the paginated queue and current session model; combined PostgreSQL and browser acceptance remains open.
- ADM-012: request references generated on the server, incoming request-id headers ignored, safe references in the shared client and ErrorNote, known Batch 1 error messages; support report excludes arbitrary error content. No external reporting service introduced. Regressions authored, not executed.
- Implementation only. All changes use [skip ci] at the project owner's request. No workflow dispatch, test execution, PR merge, deployment, live migration, Firebase change or financial gate activation. Synchronize current main and regenerate exact declarations locally before the single combined acceptance pass.

### Deferred acceptance commands

From repository root, with the approved Node version:

```sh
npm --prefix production/backend ci
npm --prefix production/admin ci
npm --prefix production/admin run gen:api
npm --prefix production/admin run gen:api:check
npm --prefix production/admin run typecheck
```

Review and commit the exact generator output, then run the repository's combined verification procedure. No task marked accepted until actual evidence exists.

### 12 December — synthetic browser source consolidation
- Ported #79's approve/return/reject and sanitized-reference browser scenarios into the combined Batch 1 candidate. Adapted mock queue path, UUID and timestamp validation, paginated response, identity and inbox bootstrap, and empty-state assertion to the effective UI. Preserved reason, exact decision body and support-reference checks. Vitest excludes only the separate Playwright e2e directory; test artifacts are ignored.
- Browser execution remains temporarily deferred by the owner, not passed. Restore the dedicated Playwright execution steps from #79 against the final hosted-runner workflow after #83 is integrated; keep the tests separate from unit CI. This commit uses normal CI, superseding the earlier implementation-only skip instruction. No generated declarations fabricated or financial safeguards changed.

### Hosted acceptance restart
- Restore both browser suites, exact artifact generation, expanded offline contract coverage and mandatory byte-for-byte drift checks on Ubuntu 24.04. Full CI is required; the former browser deferral no longer applies to this candidate. No task accepted until verified.

## Exact combined API generation — 2026-12-12
- Hosted contract run 48920997308, job 150459898892 at df961fae: actual generator and repeat generation check passed; artifact 16593750141 recovered. Offline contract and serializer tests 19/19 passed, 82/82 staff plus 3 common and 9 shared = 94/94 audited success operations. Mandatory drift check correctly failed against previous checked-in declarations. Admin build 48920997192 failed typecheck with missing success response types and cascading implicit-any diagnostics; no evidence of a separate type defect yet.
- Verified artifact ZIP SHA-256 b8d030a5fa469b72d63bd03ddca73c25aeac33b4bdeacdd5a166847d4b4504cf against Actions metadata. Exact extracted declaration: 566635 bytes, SHA-256 7ef799a7b51afce636ac9173208b9fa60813a7a8f7bcf3c8f7a841ac6b9d4faf, Git blob 603f34c86908c3576bc0f550bcdc8e80dc36bf30. Applied all 166 hunks of the actual CI generator diff to the previously tracked blob, verified every context line and identical Git blob hash to the extracted artifact before committing. No handwritten declaration or drift-check exception. Fresh exact-head acceptance remains required.

## Batch 1 engineering acceptance evidence — 2026-12-12
- Exact head `545f7901a19647cd0401065773ae4cf01911d85a`: all nine hosted PR workflows succeeded: API 48923265056, financial 48923265063, adapters 48923265112, security 48923265073, PG17 database 48923265057, backend 48923265067, Admin build/synthetic Chromium 48923265071, Investor 48923265087 and PG18/real browser 48923265058. Jobs 150467391156 (PG18) and 150467391317 (real browser) passed; real browser 17/17 including notification recipient isolation, durable read marking and staff switching. No waived checks.
- ADM-010/011/012: combined generated declarations, mandatory schema drift, component and review browser tests, server-generated safe support references accepted at that head. Prior exact artifact blob `603f34c86908c3576bc0f550bcdc8e80dc36bf30` retained. Main subsequently advanced to `13eb8082eb279c5b4acf2af738712d8b0ae77e02`: unrelated isolated Investor demo changes plus PR #85's 71-line Investor notification declaration addition, already byte-identical in the accepted combined generated schema. Preserve the exact combined generator output, not a manual union. Fresh synchronized-head checks required before merge.
- This is engineering evidence for the implemented Batch 1 scope, not staging UAT or complete policy approval. Keep enrollment/identity proof, Broker commitment lifecycle policy, export bounds approval, additional notification event policy, visual reference and live acceptance outstanding. Existing historical checkboxes retained until final task-level reconciliation; no deployment, live migration, Firebase or financial activation.
