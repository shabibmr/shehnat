# SHEHNAT Deal Broker — 09-sales: Sales, receipts and proceeds

Status: 0/8 accepted at branch creation. Base: a925bd20eb8a1facbf4803882fff325f503047d1 (feat/deal-broker-app). This is a parallel work package, not a second master backlog. [Canonical tracker](../../TASKS.md).

## Assigned tasks (implementation order)

- [ ] DBR-070 — Record shipment sales and invoices
- [ ] DBR-071 — Upload sales supporting documents
- [ ] DBR-072 — Record buyer payment and receipts
- [ ] DBR-073 — Partial receipts and outstanding amounts
- [ ] DBR-074 — Receipt verification status
- [ ] DBR-075 — Payment shortfall and exceptions
- [ ] DBR-076 — Sale proceeds utilization requests
- [ ] DBR-077 — Actual revenue and collection summary

## Dependencies and ownership

Depends on shipment and Treasury contracts; staff verifies receipts, no broker ledger posting.

Own the feature module or test scope for this workstream under the Deal Broker app. Coordinate shared app/router/config/API changes through the integration branch; do not overwrite other workstreams. Begin independent work against stable contracts and synthetic fixtures; do not bypass dependencies for actual integration or acceptance. Base predates current main: synchronize with main via the integration branch and reverify CI before merging; do not merge directly into main.

## Applicable legacy requirements (cross-reference only)

- **DB-042 — Sales and receipt tracking** → DBR-070–075,077. (P1; 31 Dec). Buyer, invoice, receipts and exceptions; authorized evidence submission, staff confirmation separate.
- **DB-043 — Proceeds and overrun visibility** → DBR-068,076. (P1; 31 Dec). Approved within-listing proceeds and overrun status where exposed; treasury authorization staff-only.

## Completion evidence

For each ID record PR/commit, CI runs, applicable unit/widget/API tests, negative authorization and error/retry cases; record unresolved backend, policy, signing and staging/device UAT separately. Preserve server-authoritative amounts and permissions, integer minor units, private evidence and idempotency where relevant. No production financial activation, live migration or deployment without authorization. Update only this checklist for assigned IDs; integration owner reconciles the canonical tracker upon accepted merge.

## Implementation checkpoint

Initial code authored for DBR-070–077: invoice proposal and returned correction contracts, scoped clean sales evidence uploads, receipt observations and returned receipt correction, exact server collection/outstanding amounts, verification and exception status, visible shortfalls, proceeds request/reconciliation repository, durable intent interface and same-key retry, shared-design sales/collection screen and regression tests. No staff confirmation, approval, shortfall decision or ledger posting exposed.

Remaining: actual invoice/receipt form and file picker, broker-safe approved receiving account selector, concrete durable intent storage and recovery tests, proceeds request UI and target-expense selection, receipt correction UI, binary evidence viewing, pagination, BLoC/router integration, localization, compile/CI/staging. Staff-only exception details not exposed. Acceptance boxes unchanged; no PR or merge.

## Corrective checkpoint

SAL-01/02/03/04/05/06/10/12/14/17/19/20/24/27 implemented in code: actor and scope preflight, forms, typed file upload, exact money/time and retry, persistent submission references, server collection display and BLoC. SAL-08/11/13/15/16/18/21/22/23/25/26/28/29/30 partial: receipt form needs authorized accounts, native encrypted storage serializes only one isolate, invoice readback exact payload but no durable invoice command, receipt correction first page only, proceeds target from current shipment and initial receipt page, offset pagination not atomic, summary/localization/router/tests pending acceptance. SAL-07/09 blocked secure preview transport and broker account discovery; SAL-31 compilation/CI pending. No financial gates or staff commands changed. Acceptance boxes unchanged.

## Batch 4 consolidation candidate — 2026-12-13

Retained implementation imported into the independent draft development candidate from a486e9d10cd51d88172e5c43d022fcb86b63d8bf. All assigned parent requirements remain open. Current main does not yet include Batch 3; no runtime routes or financial writes are connected. Current sale evidence upload and retrieval, receipt pagination/correction and shortfall routes exist; receiving-account discovery remains staff-only. Repository mutations default closed; ambiguous invoice state no longer attributed to the submitting client. Strict analysis, tests and applicable platform builds pending; no acceptance or release claims.

## Batch 4 development iteration 2 — 2026-12-13

Workflow 49035779203 at acd4acea6a443a0abc347e1c8056eb2dcdf738d7: native policy job 150830219058 selected sensitive Web/Android/iOS, no deferred builds; validation 150830267848 passed exact lockfile and failed strict analysis with 20 diagnostics (braces, interpolation, deprecated DropdownButtonFormField.value); tests and builds skipped. Correct observed diagnostics without lint suppression. Expense reads require approved active manager before and after, approved plan binds owner party; read-only expense/sales BLoCs do not access command storage or advertise write eligibility. Signed overrun capital matches current response contract. Four synthetic expense regressions authored; fresh CI required. Migration 147 supports expense_evidence with application.submit and active manager; ownership, storage/scanner and uncertain upload recovery remain to verify before enablement. Migration 057 expense_read is limited to 100 without offset; do not invent pagination or totals. PR #99 still unmerged; no runtime route changes. All requirements and residuals remain open; no merge or financial activation.

## Batch 4 development iteration 5 — 2026-12-13

At b851a7e92a4da3f6fd6bde8f8bddf11755317488, workflow 49037013511 policy 150834201725 selected iOS only (ordinal 3); validation 150834304588 exact lockfile, zero analyzer issues, 131/131 tests including seven additional expense regressions passed. iOS job 150834773640 still running at inspection; Web/Android deferred. Investor 49037013600/49037013544 gates passed as not applicable. Prepare protected sales reads: approved manager before/after, owned approved revision, stable sale collection status and proceeds totals, re-read actor-filtered history prefix, detect duplicate/changed/no-progress pages, label histories as restricted. Proceeds source receipt pages share offset with utilization pages; compare totals across offsets and source receipt page only at identical offset. Shared evidence signature validation used for sales request preparation; no upload activation or recovery invented. Migration 058 KYC recovery only returns photo_id/proof_of_address, not expense evidence; sales binary retrieval requires known scoped identifier and does not recover unknown upload outcomes. Expense categories and receiving accounts remain staff scoped; no alternative staff calls. Settlement authority remains blocked. Six new synthetic sales regressions authored; fresh CI required. Prepared integration candidate synchronizes main 62098024bfc31a37750d231f5132bafa8f1ea812 (24 additional commits, broker subtree unchanged at merge base). Preserve all 111 requirements, 52 prior residuals, 25 backend residuals, policies, original branches, migrations, staging/device and browser gates. All financial writes remain disabled; PR #99 untouched. No acceptance checkbox or release changes.

## Batch 4 runtime regression correction — 2026-12-13

Exact HEAD afc46670d1f0438c1f9a60067c33758f97d643d9, workflow 49042735811: policy 150852813100 selected all three sensitive platforms, validation 150852894807 exact lockfile and strict analysis passed; 198 tests passed, one existing Batch 3 amendment comparison widget failed because tap hit bottom language selector after additional navigation rows. Ensure target is visible before tap; preserve assertions. Builds skipped after failure, not accepted. Investor 49042735814 and 49042735820 passed. Add five synthetic authenticated expense/sales/history, wrong-owner and replaced-session widget regressions; hide stale expense snapshot during refresh and guard rendered financial views against invalid session; honest read-only notices. Distinguish original approved budget excluding live-added steps from recorded planned step costs, not effective amended budget; one additional domain regression. Fresh exact-head CI required (205 expected tests). Reverified current category and receiving-account discovery are staff scoped, KYC recovery limited and unknown sales upload outcomes unresolved. No unauthorized APIs or mutations. Complete effective amended financial statement, backend recovery, settlement authority, browser and staging/device acceptance remain outstanding. Preserve all 111 requirements, 52 broker residuals, 25 backend residuals, original branches, migrations and policies. PR remains draft. No financial activation.

## Batch 4 completion and amended budget verification — 2026-12-13

Exact HEAD b455ed973b2b8ff3fdd8d64c32eb42a1d0b61b50 workflow 49043242589: policy 150854451861 selected Web only; validation 150854485871 exact lockfile, zero analyzer issues, 204/205 tests. Previously failing amendment comparison and all five authenticated runtime regressions passed. Sole failure was test fixture Map<String,String> null assignment at batch4_expense_consistency_test.dart:24, not a production budget failure. Replace the added step with identical fields absent amendment_origin_id to retain the provenance assertion; no assertion weakened. Web skipped on failure, Android/iOS deferred. Investor 49043242583 and 49043242584 passed not applicable. Verify effective amended shipment budget against matching execution and amendment plan revision, exact step IDs, amendment provenance and integer/string cents, skipped zero-cost consistency; display original vs effective budget and paid variance separately, preserve nullable derived stage and source receipt truncation. Three new synthetic tests (positive completion route and two effective budget checks) authored; expected 208 tests, fresh CI required. Non-atomic double read; no authorized settlement or profit allocation, no staff API, no financial commands. Category/account discovery and uncertain evidence recovery unresolved. Synchronize main 397f391f09b79159945bcc75ea8b79a025be8a4b (11 additional commits, no Broker overlap). All 25 Batch 4 parents remain open, 111 requirements, 52 broker residuals, 25 backend residuals, policies, migrations, original branches, consolidated browser and staging/device UAT retained. No deployment, live migration, ready-for-review or financial activation.


## Batch 4 independent source receipt history and paid expense integrity — 2026-12-13

Prior exact HEAD cb036b82d80dae92f61c8f663648cff484ac6c4a: workflow 49044720466 policy 150859369764 selected iOS only (ordinal 9); validation 150859419900 exact lockfile, zero analyzer issues, 210/210 tests. iOS 150859939706 running at inspection; Web/Android deferred. Previous Android 150857792983 cancelled and policy gate 150859256561 failed due to cancellation, not proven source failure. Investor 49044720461/49044720438 passed. Reuse existing ledger-backed expense page verification in expense read, independently paginate posted source receipts using migration 061 receiptsHasMore, validate row identity and signed exact-cent arithmetic, re-read receipt/shortfall first pages and source history prefix. Expose read-only per-source received/reserved/consumed/available balances with independent pagination (DBR-065/066/069/073/074/076/077). Four new synthetic regressions authored; expected 214 tests, fresh CI required. Synchronize main 2bd7e04da817edeb3803fb15ecd8c5c21f1268ca, five intervening Investor-only commits; no Broker overlap. Current backend expenses.ts/sales.ts/proceeds.ts verify proposal/receipt/proceeds contracts; staff-only expense categories/receiving accounts and settlement-diagnostic-routes.ts remain blockers. Unknown evidence upload outcomes and durable invoice recovery remain unresolved; no broadened authorization, staff fallback, policy invention or write gate enabled. All DBR-061–085 remain open with all 111 requirements, 52 prior Broker and 25 backend residuals, migration identities, original branches, consolidated browser acceptance, staging/device UAT and financial safeguards retained. No merge, ready transition, deployment, live migration or financial activation.
