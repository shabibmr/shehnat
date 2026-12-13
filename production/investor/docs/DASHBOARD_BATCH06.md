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

### Latest reconciliation — continuation cycle 5

PR #129 merged four-category account activity (B06-06), not merely a candidate. Retain #112 net contribution/posted returns, #113 search and #114 account-wide counts; no aggregate, forecast, schedule or full snapshot acceptance inferred. B06-16 candidate enforces the existing server category, origin and destination predicates on every page, rejects oversized or duplicate-ID pages and invalidates inconsistent continuations rather than broadening displayed results. Free-text matching remains authoritative server behavior. Two regression cases authored; fresh CI pending. All original 25 requirements remain tracked.

### Continuation cycle 14 candidate

B06-04, DASH-04/05: dashboard account-wide live/completed counts now link directly to corresponding loaded portfolio filters via allowlisted group query. Invalid group falls back to All. Filter selection updates the route; same group persists as pages append. Explicit loaded-record scope remains and a missing match does not mean no account-wide holdings. No financial status or aggregate inferred. One route/widget regression authored. Two actual KYC strict-analysis brace diagnostics corrected; new CI pending.
