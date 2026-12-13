# SHEHNAT Deal Broker — 10-settlement: Settlement and profitability

Status: 0/8 accepted at branch creation. Base: a925bd20eb8a1facbf4803882fff325f503047d1 (feat/deal-broker-app). This is a parallel work package, not a second master backlog. [Canonical tracker](../../TASKS.md).

## Assigned tasks (implementation order)

- [ ] DBR-078 — Listing completion summary
- [ ] DBR-079 — Settlement eligibility and readiness
- [ ] DBR-080 — Settlement proposal visibility
- [ ] DBR-081 — Expected versus actual profit analysis
- [ ] DBR-082 — Manager profit share statement
- [ ] DBR-083 — Capital return and loss allocation statement
- [ ] DBR-084 — Settlement approval and payment status
- [ ] DBR-085 — Historical settlement reports

## Dependencies and ownership

Depends on expenses, sales, funding and approved settlement rules; read-only statements, no posting.

Own the feature module or test scope for this workstream under the Deal Broker app. Coordinate shared app/router/config/API changes through the integration branch; do not overwrite other workstreams. Begin independent work against stable contracts and synthetic fixtures; do not bypass dependencies for actual integration or acceptance. Base predates current main: synchronize with main via the integration branch and reverify CI before merging; do not merge directly into main.

## Applicable legacy requirements (cross-reference only)

- **DB-046 — Settlement and profitability** → DBR-078–085. (P1; 31 Dec). Read-only actual sales/costs, capital/profit/loss and performance share, approved settlement statement; no posting.

## Completion evidence

For each ID record PR/commit, CI runs, applicable unit/widget/API tests, negative authorization and error/retry cases; record unresolved backend, policy, signing and staging/device UAT separately. Preserve server-authoritative amounts and permissions, integer minor units, private evidence and idempotency where relevant. No production financial activation, live migration or deployment without authorization. Update only this checklist for assigned IDs; integration owner reconciles the canonical tracker upon accepted merge.

## Implementation checkpoint

DBR-078/079/081/085 partial: read-only approved listing completion, diagnostic shipment/collection/escrow readiness, exact expected-versus-observed gross cash comparison, latest listing financial history and shared-design screens. Regression tests authored. DBR-080/082/083/084 blocked: no settlement read route or production-approved calculation/approval/posting adapter exists; statements explicitly unavailable rather than invented. No settlement writes or local fee/profit allocation calculation.

Remaining: authoritative atomic completion/eligibility summary, broker-scoped settlement proposal and statement API, approved financial rules and signed rounding/loss policies, manager allocation/capital/loss/approval/posted history read models, historical pagination, BLoC/router/session integration, localization and compile/CI/staging. Acceptance boxes unchanged. No PR or merge; no activation of financial gates.

## Corrective checkpoint

SET-01/02/05/08/09/11/13/26 code authored: explicit actor/manager scope, approved revision, server collection closure projection, initial/overrun capital, nullable escrow and reconciliation, exact observed revenue/gross cash comparison and read-only BLoC. SET-03/04/06/07/10/12/25/27/28/29 partial: shipment diagnostics, visible unresolved obligations only (bounded history), double-read consistency not atomic, funding target used as labelled planned-cost proxy, filtering capped listing history, route callback and partial Arabic, tests authored not executed. SET-14–24 blocked: settlement read/eligibility, rule version, fee, allocation, approval/posting/history/PDF authoritative statement unavailable. SET-30 pending compilation and CI. No policy activation or mutation; acceptance boxes unchanged. Commit uses [skip ci].

## Batch 4 consolidation candidate — 2026-12-13

Retained implementation imported into the independent draft development candidate from 91bc45ba46c20ecb6aa8684af8dc842bd26296cd. All assigned parent requirements remain open. Current main does not yet include Batch 3; no runtime routes or financial writes are connected. Settlement diagnostics remain staff-scoped; no broker entitlement or settlement execution inferred. Strict analysis, tests and applicable platform builds pending; no acceptance or release claims.

## Batch 4 development iteration 2 — 2026-12-13

Workflow 49035779203 at acd4acea6a443a0abc347e1c8056eb2dcdf738d7: native policy job 150830219058 selected sensitive Web/Android/iOS, no deferred builds; validation 150830267848 passed exact lockfile and failed strict analysis with 20 diagnostics (braces, interpolation, deprecated DropdownButtonFormField.value); tests and builds skipped. Correct observed diagnostics without lint suppression. Expense reads require approved active manager before and after, approved plan binds owner party; read-only expense/sales BLoCs do not access command storage or advertise write eligibility. Signed overrun capital matches current response contract. Four synthetic expense regressions authored; fresh CI required. Migration 147 supports expense_evidence with application.submit and active manager; ownership, storage/scanner and uncertain upload recovery remain to verify before enablement. Migration 057 expense_read is limited to 100 without offset; do not invent pagination or totals. PR #99 still unmerged; no runtime route changes. All requirements and residuals remain open; no merge or financial activation.

## Batch 4 development iteration 6 — 2026-12-13

Workflow 49037013511 at b851a7e92a4da3f6fd6bde8f8bddf11755317488 passed exact lockfile, zero analyzer issues, 131/131 tests and iOS job 150834773640 (Runner.app); final gate 150837036456 intentionally deferred. Attached existing synchronized commit 41b139771e0388160b9f84c41ec3e72a56691c77 without recreation. Fresh 49038232451 selected Web only (policy 150838178398, ordinal 4); validation 150838226354 lockfile, analysis and test steps passed at inspection; exact test logs and Web build pending. Investor policy gates 49038232499/49038232578 passed as not applicable. Prepare settlement diagnostics using original approved goods plus original steps per migration 065 listing_plan_totals (exclude live-added steps), authoritative collection closure and matching invoice projection, ledger-backed expense payment reconciliation, manager revalidation, signed overrun capital, expected/actual escrow cross-check and actor-filtered collection history notices. Approved skipped steps require server status plus reason. Six additional synthetic settlement tests authored; candidate unverified. Cash comparison only, not approved net profit, allocation, or settlement eligibility. No staff endpoint use, no writes, no invented recovery/category/account or settlement API. Synchronize main fdfc152e13b8d0d49804e5a0153db3dbd6353bf7 (four additional commits, Investor-only; Deal Broker subtree unchanged). All 25 Batch 4 parent tasks remain open; preserve 111 parent requirements, 52 prior broker residuals, 25 backend residuals, original branches, migration identities, policies, browser acceptance and staging/device UAT. PR #99 untouched. No merge, release or financial activation.

## Batch 4 runtime regression correction — 2026-12-13

Exact HEAD afc46670d1f0438c1f9a60067c33758f97d643d9, workflow 49042735811: policy 150852813100 selected all three sensitive platforms, validation 150852894807 exact lockfile and strict analysis passed; 198 tests passed, one existing Batch 3 amendment comparison widget failed because tap hit bottom language selector after additional navigation rows. Ensure target is visible before tap; preserve assertions. Builds skipped after failure, not accepted. Investor 49042735814 and 49042735820 passed. Add five synthetic authenticated expense/sales/history, wrong-owner and replaced-session widget regressions; hide stale expense snapshot during refresh and guard rendered financial views against invalid session; honest read-only notices. Distinguish original approved budget excluding live-added steps from recorded planned step costs, not effective amended budget; one additional domain regression. Fresh exact-head CI required (205 expected tests). Reverified current category and receiving-account discovery are staff scoped, KYC recovery limited and unknown sales upload outcomes unresolved. No unauthorized APIs or mutations. Complete effective amended financial statement, backend recovery, settlement authority, browser and staging/device acceptance remain outstanding. Preserve all 111 requirements, 52 broker residuals, 25 backend residuals, original branches, migrations and policies. PR remains draft. No financial activation.

## Batch 4 completion and amended budget verification — 2026-12-13

Exact HEAD b455ed973b2b8ff3fdd8d64c32eb42a1d0b61b50 workflow 49043242589: policy 150854451861 selected Web only; validation 150854485871 exact lockfile, zero analyzer issues, 204/205 tests. Previously failing amendment comparison and all five authenticated runtime regressions passed. Sole failure was test fixture Map<String,String> null assignment at batch4_expense_consistency_test.dart:24, not a production budget failure. Replace the added step with identical fields absent amendment_origin_id to retain the provenance assertion; no assertion weakened. Web skipped on failure, Android/iOS deferred. Investor 49043242583 and 49043242584 passed not applicable. Verify effective amended shipment budget against matching execution and amendment plan revision, exact step IDs, amendment provenance and integer/string cents, skipped zero-cost consistency; display original vs effective budget and paid variance separately, preserve nullable derived stage and source receipt truncation. Three new synthetic tests (positive completion route and two effective budget checks) authored; expected 208 tests, fresh CI required. Non-atomic double read; no authorized settlement or profit allocation, no staff API, no financial commands. Category/account discovery and uncertain evidence recovery unresolved. Synchronize main 397f391f09b79159945bcc75ea8b79a025be8a4b (11 additional commits, no Broker overlap). All 25 Batch 4 parents remain open, 111 requirements, 52 broker residuals, 25 backend residuals, policies, migrations, original branches, consolidated browser and staging/device UAT retained. No deployment, live migration, ready-for-review or financial activation.


## Read-model provenance correction

Server write-off collection is accepted without an invoice. Derived cash rows are labeled as client comparisons. Escrow is compared from the server fields rather than recomputed. Acceptance boxes unchanged. No settlement writes.
