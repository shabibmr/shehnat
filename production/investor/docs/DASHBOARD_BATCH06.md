# Investor Batch 06 — implementation and remaining scope

Issue #93. Baseline `4f00eea5f43c0df02da52133934a47e3d6ebdd0c` (PR #110). PR #112 merged at `e92b102bb6bccb22e4a722ab90cca0ec456944aa`. Post-merge [Investor](https://github.com/shabibmr/shehnat/actions/runs/49026978984), [native](https://github.com/shabibmr/shehnat/actions/runs/49026976666) and [PG18](https://github.com/shabibmr/shehnat/actions/runs/49026976671) workflows passed. Browser jobs followed the approved deferral policy. The [search follow-up](https://github.com/shabibmr/shehnat/pull/113) merged at `e362fccbed2ae4e3b2985688b7ee8054ac41ad65`, and all ten post-merge workflows passed.

Retained branches codex/investor-dashboard-discovery, codex/investor-participation and codex/investor-participation-hardening are ancestors of main (zero ahead). Reuse session-owned read BLoCs, account-owned portfolio summaries, exact-cent money, posted allocation validation, approved listing terms, review/replay and restricted runtime commands. The status summary extends the existing response; it requires no migration or command change.

| Requirement | Candidate disposition |
|---|---|
| B06-01 | Existing actor-scoped portfolio total and version-aware posted returns page; comprehensive authoritative performance API remains open. |
| B06-02 | Candidate displays gross contributions, refunds and exact net contributed capital. Net is not remaining exposure after settlement. Existing partial-page labels retained. |
| B06-03 | Candidate adds separate loaded posted settlement capital, signed profit/loss and recorded payout; no inferred expected investor returns or external payout claims. Dashboard can load additional snapshot-bound pages; only terminal, nonoverlapping fingerprinted results are labeled complete for that snapshot. Server aggregate endpoint and approved forecasts remain open. |
| B06-04 | The account-wide portfolio snapshot groups owned listing-version holdings by current listing status. Active counts live listings and Completed counts completed listings. Other retains all remaining statuses, including cancellations. The dashboard reads these counts separately from posted settlement amounts. Older responses can omit the status breakdown. |
| B06-05 | Open: authorized settlement schedule and expected dates. |
| B06-06 | Partial: the dashboard shows the latest five posted wallet journals through the existing owner-scoped statement endpoint. The preview stays unfiltered, refreshes independently, and links to the full statement. Candidate GET /api/v1/me/activity adds a separate chronological 20-event panel spanning net posted wallet journals, top-up requests, withdrawal requests and delivered inbox notices. Other account events and integrated acceptance remain open. |
| B06-07 | Open: approved period metrics and performance charts. |
| B06-08 | Existing authenticated contribution refresh; candidate adds posted returns to manual dashboard refresh. Other financial event refresh coverage remains to be verified. |
| B06-09–10 | Existing listing name and route/cycle; commodity quantity and complete approved logistics projection remain open. |
| B06-11 | Existing funding target, raised and remaining amounts; verify actual allocation and acceptance. |
| B06-12–14 | Existing anonymous approved terms and access control; POL-03/14 disclosures, authorized counterparty fields and secure approved shipment documents remain open. |
| B06-15 | Existing version-aware progress; approved timeline/milestone coverage remains open. |
| B06-16 | Global search and category/country filters use the existing authorized server query. Listing name and active category/country names remain searchable. Filter changes restart pagination, and subsequent pages retain the same criteria. Overlap or a vanished promised page requires refresh. Stable listing snapshot consistency under concurrent changes and integrated browser acceptance remain open. |
| B06-17–19 | Existing review and terms references; approved legal revisions, charges and risk/expected-return disclosures remain blocked pending POL-03/14. |
| B06-20–22 | Existing approved-version/rule review, exact cents, server enforcement and durable same-key replay; preserve and verify exact-head regressions. |
| B06-23 | Consolidated real Chrome command-lock acceptance mandatory; never count skipped/deferred jobs as passed. |
| B06-24 | Existing atomic funding command; exact concurrent restricted-runtime reconciliation evidence must be verified. |
| B06-25 | Existing confirmed contribution/journal receipt; verify exact-head and staging acceptance. |

Regression source: portfolio_pagination_test.dart (exact BigInt aggregate and duplicate allocation identity), discovery_widget_test.dart (net contribution and separate posted loss panel). All 134 findings, 25 backend residuals, unresolved policies, original branches, migration identities and mandatory staging UAT retained. No new business rules introduced.


PR #114 merged at `842b5801ed31d0bd4c666606642d28e6aedbb9d9` from `dd3f7fefdcd4efcf01c45174df224fd636f2325b`. Exact final Web 49031784944 (217 tests), native 49031785030, restricted backend 49031308331 and PG18 49031308318 (219 tests each), database 49031308386 (14 jobs), and API drift 49031308290 passed. The scoped B06-04 count improvement is merged; other open requirements and real browser/staging acceptance remain.


### A03 iteration 02

Exact prior HEAD `1fb7bc671cc524d3ccb3b8309d78c858e9d35fd7`: Investor run 49181883401/job 151296547248 passed enforced lockfile, strict analysis, 257/257 tests (all four A03 regressions individually passed) and actual Web compilation. Final Web gate 151297338465 and native gate 151296579200 explicitly DEFERRED; Android 151296580050 and iOS 151296580652 skipped. Deal Broker 49181883482/gate 151296631005 passed as inapplicable. No rerun required.

Iteration 02 candidate: B06-03/GAP-020 legacy empty posted returns no longer display account-wide zero; verified empty snapshots may display zero. B06-20/21/22/GAP-031 new confirmation disabled on refreshed insufficient capacity/balance/eligibility while same-key recovery bypasses new-contribution limits (existing gate and permission checks unchanged). Saved or stale review does not substitute current terms; recovery wording distinguishes requested debit from confirmed posting. Three widget regressions authored; fresh CI pending. No new finance policy, endpoint, migration or activation. A01 #135 ded42856 unchanged; review region matched before editing, dashboard edits must reconcile with A01 navigation. A02 #138 now 4217582d; #131 remains 0e438283. All findings remain classified, logical screen mapping on A01 retained for integration.


### A03 iteration 03

Iteration 02 exact `9af0195e3e9afd8a23e0ae5943d85c4d829be38d`: Investor 49182430544/job 151298360092 passed strict analysis, enforced lockfile, 260/260 tests including all seven A03 tests. Web final gate 151299198013 explicitly DEFERRED, Chrome deferred. Deal Broker 49182430545/gate 151298367123 passed unaffected. Native 49182430548 Android 151298302494 release compilation in progress at observation; iOS 151298303740 skipped. Do not count pending or deferred checks as passes.

Iteration 03 candidate: B06-01–04 verifies fingerprinted portfolio prefixes against server count, contribution/refund totals and status counts; terminal aggregate must reconcile exactly. Legacy nonfingerprinted rows remain supported. Malformed continuation invalidates cached financial reads; transient failures remain retryable. B06-11/20/21 validate listing funding target/net raised/remaining against merged investor-read.ts contract (greatest target minus raised, zero). B06-22/25 reject malformed receipt references and retain durable intent if valid response arrives after route/session retirement; same-key recovery remains gated and actor scoped. Six new regression tests authored; not yet executed. A01 #135 ded42856 has adjacent but distinct holding/posted-allocation projection checks; preserve both when integrating. A02 #138 4217582d unchanged; #131 now b1101b129 and remains unmerged. No new command, policy, migration, financial activation or requirement closure. Account activity broader producer coverage, authorized settlement dates, performance metrics, legal disclosures, owner outcome lookup and browser/staging remain outstanding.


### A03 iteration 04 candidate

Iteration 04 candidate (not yet tested): B06-06 source filtering over the existing 20-event owner-scoped activity window, explicit displayed count and empty result, read-only wallet/inbox navigation, and mandatory explicit nullable amount field. B06-08 manual dashboard refresh also refreshes instantiated discovery. B06-09/10/12 existing authorized immutable listing_number is displayed, no invented commodity or counterparty detail. B06-16 shared dashboard/discovery page parser validates exact amount bounds, case-insensitive duplicate IDs, names, cycle and pagination shape; A01 #135 filter predicate checks must be preserved alongside shared parser at integration. Four regression cases authored. A02 #138 5f531bcf and backend #131 f4e7c783 read-only; no merged new contract. No new financial rule, endpoint, migration or gate activation. All classifications and browser/staging dependencies retained.


### A03 iteration 05 candidate extension

Iteration 05 candidate extension: B06-22/24/25 requires verified durable storage read-back before new contribution dispatch, including exact key, cents and pinned review. If a platform write silently loses data, reports failure after committing, or returns a different saved request, dispatch is prevented and any observed saved intent retained. Existing actor/session, gate, lock, eligibility and server idempotency checks remain unchanged. Three fault-injection regressions authored; not executed. This extension is a child of the prepared iteration 04 candidate; no new migration, contract, financial policy, requirement closure or activation. Read-only review confirmed IBD-11/12/13/22/26/28/29 remain unresolved; current listing progress SQL 065 does not return listingVersionId, so do not bind it to approved review terms or infer settlement dates. A01 #135, A02 #138 and backend #131 are unchanged by this extension.
