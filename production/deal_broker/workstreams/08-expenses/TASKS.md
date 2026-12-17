# SHEHNAT Deal Broker — 08-expenses: Expenses and trade finance

Status: 0/9 accepted at branch creation. Base: a925bd20eb8a1facbf4803882fff325f503047d1 (feat/deal-broker-app). This is a parallel work package, not a second master backlog. [Canonical tracker](../../TASKS.md).

## Assigned tasks (implementation order)

- [ ] DBR-061 — Planned expense management
- [ ] DBR-062 — Unplanned expense requests
- [ ] DBR-063 — Expense evidence and supporting documents
- [ ] DBR-064 — Expense submission and approval status
- [ ] DBR-065 — Escrow-funded expense payment status
- [ ] DBR-066 — Planned versus actual expense analysis
- [ ] DBR-067 — Budget variance and overrun requests
- [ ] DBR-068 — Treasury overrun contribution tracking
- [ ] DBR-069 — Shipment financial statement

## Dependencies and ownership

Depends on shipment execution and Treasury contracts; no broker ledger posting.

Own the feature module or test scope for this workstream under the Deal Broker app. Coordinate shared app/router/config/API changes through the integration branch; do not overwrite other workstreams. Begin independent work against stable contracts and synthetic fixtures; do not bypass dependencies for actual integration or acceptance. Base predates current main: synchronize with main via the integration branch and reverify CI before merging; do not merge directly into main.

## Applicable legacy requirements (cross-reference only)

- **DB-041 — Expense proposals and tracking** → DBR-061–068. (P1; 31 Dec). Planned/unplanned costs, evidence and review, payment references and shortfalls; no broker ledger posting.
- **DB-043 — Proceeds and overrun visibility** → DBR-068,076. (P1; 31 Dec). Approved within-listing proceeds and overrun status where exposed; treasury authorization staff-only.

## Completion evidence

For each ID record PR/commit, CI runs, applicable unit/widget/API tests, negative authorization and error/retry cases; record unresolved backend, policy, signing and staging/device UAT separately. Preserve server-authoritative amounts and permissions, integer minor units, private evidence and idempotency where relevant. No production financial activation, live migration or deployment without authorization. Update only this checklist for assigned IDs; integration owner reconciles the canonical tracker upon accepted merge.

## Implementation checkpoint

Initial code authored for DBR-061–069: typed planned/unplanned expense proposals, strict amount/step/evidence validation, durable actor-scoped intent contract and same-key retry, approval versus posted payment display, server paid total and approved budget comparison, read-only overrun quote/request and Treasury contribution/reconciliation display, shared SHEHNAT financial components, domain regression tests. No ledger, approval, overrun proposal or payment command exposed to the broker.

Remaining: broker-authorized active expense category read and clean expense_evidence upload (current API lacks these), actual draft form/picker, concrete durable command store, approved budget retrieval and complete shipment financial statement, per-step commitment variance and pagination, BLoC/router integration, localization, compile/CI and staging. Overrun proposal remains Operations-only; no broker override. Acceptance boxes unchanged; no PR/merge.

## Corrective checkpoint

EXP-01/02/08/10/12/14/16/19/20/21/24 authored: actor/manager binding, immutable approved budget, typed evidence validation, cryptographic keys, exact retry, persisted receipts, journal references, quote/overrun views, nullable escrow, BLoC. EXP-03/04/05/09/11/13/15/17/18/22/23/25/26/27 partial: draft form requires authorized selectors, native encrypted storage with single-isolate serialization (web disabled), same-key recovery, limited approval reasons and variance, overrun pagination only, expense summary not full statement, integration/Arabic/tests pending verification. EXP-06/07 blocked category and typed upload APIs. EXP-28 compile/CI pending. No acceptance checkboxes changed; no financial gates or staff commands modified.

## Batch 4 consolidation candidate — 2026-12-13

Retained implementation imported into the independent draft development candidate from 9cfeebbb15ae79699eb2e19300b70d1ffdcaba78. All assigned parent requirements remain open. Current main does not yet include Batch 3; no runtime routes or financial writes are connected. Typed expense evidence now exists via POST /api/v1/me/documents; broker category discovery and evidence recovery remain unverified. Repository mutations default closed. Strict analysis, tests and applicable platform builds pending; no acceptance or release claims.

## Batch 4 development iteration 2 — 2026-12-13

Workflow 49035779203 at acd4acea6a443a0abc347e1c8056eb2dcdf738d7: native policy job 150830219058 selected sensitive Web/Android/iOS, no deferred builds; validation 150830267848 passed exact lockfile and failed strict analysis with 20 diagnostics (braces, interpolation, deprecated DropdownButtonFormField.value); tests and builds skipped. Correct observed diagnostics without lint suppression. Expense reads require approved active manager before and after, approved plan binds owner party; read-only expense/sales BLoCs do not access command storage or advertise write eligibility. Signed overrun capital matches current response contract. Four synthetic expense regressions authored; fresh CI required. Migration 147 supports expense_evidence with application.submit and active manager; ownership, storage/scanner and uncertain upload recovery remain to verify before enablement. Migration 057 expense_read is limited to 100 without offset; do not invent pagination or totals. PR #99 still unmerged; no runtime route changes. All requirements and residuals remain open; no merge or financial activation.

## Batch 4 development iteration 3 — 2026-12-13

Verified 49036210516 at 5a8b5a10a969c034915894a1fae83577e04b99ae: native-policy 150831620734 selected Android only (Web/iOS deferred, ordinal 2); validation 150831677579 exact lockfile, strict analysis zero issues, 124/124 Flutter tests including all four expense regressions passed; Android job 150832140957 compiling at inspection. Investor 49036210512 and 49036210483 policy gates passed as not applicable. Migration 067 overrun read provides shipment, version, evidence and server amounts; verify displayed offset history prefix before and after new page, reject changed revisions/duplicates/changed totals/no progress, validate approved budget identity and exact amounts before and after reads; signed quote available capital per schema. No atomic snapshot guarantee. Typed expense evidence request/receipt preparation mirrors migration 147 and kyc-evidence.ts metadata, file signature and size constraints; no upload transport or recovery invented, all writes disabled. Seven synthetic tests authored, fresh CI required. Current public meta/categories exposes product_categories, not expense_categories; staff master data is not a broker selector. Expense read still capped at 100 without offset. PR #99 unmerged; no runtime route integration or requirement closure. Retain all 111 parent requirements, 52 prior residuals, 25 backend residuals, browser/staging/device/policy gates and original migrations/branches. No deployment or financial activation.

## Batch 4 runtime regression correction — 2026-12-13

Exact HEAD afc46670d1f0438c1f9a60067c33758f97d643d9, workflow 49042735811: policy 150852813100 selected all three sensitive platforms, validation 150852894807 exact lockfile and strict analysis passed; 198 tests passed, one existing Batch 3 amendment comparison widget failed because tap hit bottom language selector after additional navigation rows. Ensure target is visible before tap; preserve assertions. Builds skipped after failure, not accepted. Investor 49042735814 and 49042735820 passed. Add five synthetic authenticated expense/sales/history, wrong-owner and replaced-session widget regressions; hide stale expense snapshot during refresh and guard rendered financial views against invalid session; honest read-only notices. Distinguish original approved budget excluding live-added steps from recorded planned step costs, not effective amended budget; one additional domain regression. Fresh exact-head CI required (205 expected tests). Reverified current category and receiving-account discovery are staff scoped, KYC recovery limited and unknown sales upload outcomes unresolved. No unauthorized APIs or mutations. Complete effective amended financial statement, backend recovery, settlement authority, browser and staging/device acceptance remain outstanding. Preserve all 111 requirements, 52 broker residuals, 25 backend residuals, original branches, migrations and policies. PR remains draft. No financial activation.

## Batch 4 completion and amended budget verification — 2026-12-13

Exact HEAD b455ed973b2b8ff3fdd8d64c32eb42a1d0b61b50 workflow 49043242589: policy 150854451861 selected Web only; validation 150854485871 exact lockfile, zero analyzer issues, 204/205 tests. Previously failing amendment comparison and all five authenticated runtime regressions passed. Sole failure was test fixture Map<String,String> null assignment at batch4_expense_consistency_test.dart:24, not a production budget failure. Replace the added step with identical fields absent amendment_origin_id to retain the provenance assertion; no assertion weakened. Web skipped on failure, Android/iOS deferred. Investor 49043242583 and 49043242584 passed not applicable. Verify effective amended shipment budget against matching execution and amendment plan revision, exact step IDs, amendment provenance and integer/string cents, skipped zero-cost consistency; display original vs effective budget and paid variance separately, preserve nullable derived stage and source receipt truncation. Three new synthetic tests (positive completion route and two effective budget checks) authored; expected 208 tests, fresh CI required. Non-atomic double read; no authorized settlement or profit allocation, no staff API, no financial commands. Category/account discovery and uncertain evidence recovery unresolved. Synchronize main 397f391f09b79159945bcc75ea8b79a025be8a4b (11 additional commits, no Broker overlap). All 25 Batch 4 parents remain open, 111 requirements, 52 broker residuals, 25 backend residuals, policies, migrations, original branches, consolidated browser and staging/device UAT retained. No deployment, live migration, ready-for-review or financial activation.


## Batch 4 shipment expense effective budget — 2026-12-13

Exact HEAD 44f75946f7d881117d478ff74c2068963345a35f workflow 49044064035: policy 150857110183 selected Android only (ordinal 8); Web and iOS deferred. Validation 150857208019 passed exact lockfile, zero analyzer issues and 208/208 tests, including completion route and effective budget regressions. Android 150857792983 was running at inspection. Investor 49044064014/49044064045 passed non-applicable policy gates. Main 397f391f09b79159945bcc75ea8b79a025be8a4b synchronized (0 behind). Reuse completion effective budget validator in shipment expense reads (DBR-061/066/069), bind owned approved plan and current actor, recheck execution/amendment projections and plan, separately disclose effective budget and paid variance. Two additional repository/BLoC tests and expanded authenticated expense route assertions authored; expected 210 tests, not yet verified. Double-read checks are not atomic. All 25 Batch 4 requirements remain open; category/receiving account discovery, evidence recovery, expense/invoice/receipt/proceeds writes, authoritative settlement eligibility/proposal/allocation/payment and full histories remain blocked or partial. Preserve all 111 requirements, 52 Broker residuals, 25 backend residuals, original branches, migrations, policies, consolidated browser acceptance and staging/device UAT. No financial activation, deployment, ready-for-review or merge.


## Batch 4 independent source receipt history and paid expense integrity — 2026-12-13

Prior exact HEAD cb036b82d80dae92f61c8f663648cff484ac6c4a: workflow 49044720466 policy 150859369764 selected iOS only (ordinal 9); validation 150859419900 exact lockfile, zero analyzer issues, 210/210 tests. iOS 150859939706 running at inspection; Web/Android deferred. Previous Android 150857792983 cancelled and policy gate 150859256561 failed due to cancellation, not proven source failure. Investor 49044720461/49044720438 passed. Reuse existing ledger-backed expense page verification in expense read, independently paginate posted source receipts using migration 061 receiptsHasMore, validate row identity and signed exact-cent arithmetic, re-read receipt/shortfall first pages and source history prefix. Expose read-only per-source received/reserved/consumed/available balances with independent pagination (DBR-065/066/069/073/074/076/077). Four new synthetic regressions authored; expected 214 tests, fresh CI required. Synchronize main 2bd7e04da817edeb3803fb15ecd8c5c21f1268ca, five intervening Investor-only commits; no Broker overlap. Current backend expenses.ts/sales.ts/proceeds.ts verify proposal/receipt/proceeds contracts; staff-only expense categories/receiving accounts and settlement-diagnostic-routes.ts remain blockers. Unknown evidence upload outcomes and durable invoice recovery remain unresolved; no broadened authorization, staff fallback, policy invention or write gate enabled. All DBR-061–085 remain open with all 111 requirements, 52 prior Broker and 25 backend residuals, migration identities, original branches, consolidated browser acceptance, staging/device UAT and financial safeguards retained. No merge, ready transition, deployment, live migration or financial activation.


## Read-model provenance correction

Write-off collection is not an expense change. Derived budget rows are labeled as client comparisons, the loaded proposal fold is labeled as a page total, and treasury journal and contribution ids are not shown. The unused planned budget argument is removed. Acceptance boxes unchanged. Writes stay disabled.
