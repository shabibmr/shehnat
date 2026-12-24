# Investor Batch 07 — portfolio, shipment progress and settlement

Issue #93, baseline main `17cae58b20253b10eaba3f4e90ce0c01356dfeab` after PR #115. PR #116 merged engineering scope for B07-07/08 at fdfc152e13b8d0d49804e5a0153db3dbd6353bf7; not settlement completion.

| Requirement | Disposition |
|---|---|
| B07-01 | Existing version-aware portfolio and holding reads reused. |
| B07-02 | Partial: the empty-account portfolio read logs elapsed milliseconds in `investor-read.postgres.test.mjs`. No approved workload or latency target exists. DEF-09 stays Partial. |
| B07-03–04 | Partial: the restricted-waiver test reads the portfolio during cancellation and checks rows, counts, refunds, fingerprint, stale 409, and foreign isolation. The client drops loaded pages on `financial_snapshot_changed`. Representative scale remains open. |
| B07-05 | Historical version identity stays pinned by `versionId`. |
| B07-06 | Listing filters stay live, completed, cancelled, and other. `settled` is not a listing group. Posted settlements open at `/portfolio?statement=posted`. |
| B07-07–08 | Recorded milestones show the server stage and `recordedAt`. An empty shipment says none are recorded. When the original and effective cycles differ, the screen says the change is approved. The late flag is shown only when the server sets it. No settlement date is invented. |
| B07-09 | Not in this change. Document download waits for Batch 10. |
| B07-10–20 | Not in this change. Posting, wallet distribution, and financial activation wait on POL-09 and POL-10. |
| B07-21–22 | The app reads `GET /api/v1/me/returns/summary` for posted account totals. History is shown when a complete page matches that snapshot and those sums. A mismatch hides the rows. A partial page is not added up into the account totals. |
| B07-23–28 | Not in this change. Receipts, loss recovery, and ledger reconciliation wait on POL-09 and POL-10. No posting is activated. |

Contract: `GET /api/v1/listings/:id/progress?versionId=...` retains the exact holding revision. Migration 143 permits a historical holding but migration 065 schedule is nullable when no longer current. Both cycles may still be returned. No client clock, expected settlement payment date or implied on-time status. Legacy responses without these fields remain readable. The server's `late` flag is only displayed when true; no delay policy invented. Invalid schedule fields or contradictory cycles fail closed. Existing monetary amounts unchanged.

Collection iteration: reviewed migrations 060/065/143 and SHIPMENT_AMENDMENTS.md (safe investor projection). Candidate consumes known collectionStatus, independent collectionClosed, and exact-cent amounts in confirmed original sale, awaiting-sale and zero-recovery write-off shapes. Historical omitted/null collection stays unavailable. No buyer identities, private evidence, financial entitlement or settlement inference. Seven new regressions authored; CI pending. Remaining: detailed operational notices remain POL-15 dependent. Batch 10 date range, receipts and exports need authoritative period/report contracts; no loaded-page completeness or inferred opening balances. No API/migration changes, deployment or financial activation. Exact-head CI, consolidated browser and staging UAT mandatory. All 134 findings and 25 backend residuals retained.

### B07-03–06 · listing filters and stale pages

Baseline #127. Use the owner-scoped portfolio response and retain each listing revision. Only live, completed and cancelled map to named listing groups. Other values remain accessible. Filters cover loaded pages and explicitly retain the continuation control. Posted allocations stay in their independent section. No listing status, collection closure or schedule proves final settlement. Overlapping or vanished continuation pages now invoke the existing financial snapshot refresh path for positions and contributions. See holding_filter_test.dart. Restricted concurrency, full settlement lifecycle and integrated acceptance remain open.

### A04-01 · account overview and holding reconciliation — development candidate

Baseline `10363c478b0dd785a2b9127741aeb5f219bfac00`. Candidate adds an account-wide portfolio panel and per-holding recorded refunds/net contributed capital, explicit loaded-only fallback, and exact-cent validation against server count, status counts and gross/refund totals on the initial page and accumulated final page. Duplicate initial rows, contradictory totals, invalid holding amounts and malformed continuations fail closed. Reuses the scoped listing-group deep-link candidate from draft #135; coordinate overlapping dashboard/data/route edits with #135 and #139 before integration. The existing API reports live/completed/other counts, where other includes cancelled; cancelled and other filters remain loaded-page filters, not separate authoritative account totals. No settled status inferred. Tests authored, not yet run; representative full-account query benchmarks, restricted concurrency, exact-head engineering acceptance, consolidated browser acceptance and staging UAT remain open. No requirement or audit finding is marked engineering verified; preserve all residuals, original branches and closed financial gates. A04-02–10 remain outside this increment.

### A04-01 · acceptance correction and coordination

Initial candidate `f6e08bceed3a047b3d958e76c62b3a6213c307a9`: Investor 49188022363 job 151316331184 passed strict analyzer, enforced lockfile and 257 tests; one existing 18-screen journey missed an off-viewport contribution button at 390×844. Correct the test by scrolling to the actual control; retain the screen assertion. Add real dashboard-filter route and repository contradiction regressions. Native 49188022361 gate 151316309439 explicitly DEFERRED under CI V2; neither native platform ran. Deal Broker 49188022354 gate 151316396817 passed as not applicable. No Web build ran after failed tests. Final CI remains pending.

Concurrent work: #135 owns the 71-screen reconciliation document (absent from main) and overlapping route candidate; #139 owns dashboard/discovery changes. Keep those PRs untouched and reconcile shared file hunks at integration. Product INV-01/04, DASH-02/04/05 remain partial pending broader acceptance; original 71 screen rows and 134 findings must remain intact. No backend/API/migration change or policy closure. B07-02 approved performance target/workload and real restricted concurrent acceptance remain open.

Restricted concurrency candidate: extend the existing disposable PostgreSQL restricted-waiver fixture (actual two posted contributions and approved cancellation) with an overlapping portfolio read, internally consistent row/count/refund/fingerprint assertions, stale account-wide snapshot rejection after committed refunds, and concurrent fresh/foreign read isolation. No production backend or financial policy changes; the existing fixture's synthetic setup is unchanged. CI evidence required; representative workload/latency targets still not established.


### Latest reconciliation — continuation cycle 5

PR #119 merged collection projection and #128 merged listing lifecycle filters and stale-page recovery; prior candidate descriptions are historical. B07-03–08 remain partial where concurrency, scale, complete operational coverage and integrated acceptance are outstanding. #131 draft ordinary and zero settlement execution evidence is not an available Investor settlement read API. Do not close B07-10–28 or infer settlement from listing completion.

### Continuation cycle 6 candidate

B07-03/04/05/21–23: inspected merged investor-read.ts holding fingerprint (complete holding projection plus own contribution digest) and posted allocation snapshot. Reject changed holding header on continuation even with identical token; reject conflicting legacy allocation overlaps and duplicate identities within a page. Identical legacy overlap remains deduplicated and snapshot-bound overlap remains prohibited. Two regressions authored, fresh acceptance pending. No new settlement rules, producer or endpoint; no scope closure.
### Posted statement reads

The client reuses the existing portfolio, holding, progress, posted-returns, and posted-returns summary reads. No migration and no settlement posting were added. `ListingGroup.fromQuery('settled')` stays `all`. Settled investments are the posted statement at `/portfolio?statement=posted`.

`GET /api/v1/me/returns/summary` is the account statement. A history page without a snapshot, or a page that still has more rows, is partial and is not summed into the account totals. The same snapshot with different counts or sums is a conflict: the statement totals stay visible and the history rows are hidden. An account with zero posted allocations shows "No posted settlements" and does not show USD 0.00 posted lines.

Recorded milestones use the server stage number and `recordedAt`. An empty milestone list says none are recorded. An approved schedule change is the sentence shown when the original cycle and the effective cycle both exist and differ. The overdue callout remains the server `late` flag only. An operational estimate is not a payment date.

B07-09 and GAP-036/GAP-037 wait for Batch 10. B07-10 through B07-20 and B07-23 through B07-28 wait on POL-09 and POL-10. Findings stay Partial until exact-head acceptance. COMPLETION_PLAN checkboxes stay open.
