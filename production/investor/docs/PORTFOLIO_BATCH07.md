# Investor Batch 07 — portfolio, progress and settlement

Baseline main `17cae58b20253b10eaba3f4e90ce0c01356dfeab`. Issue #93 and COMPLETION_PLAN.md. Reuse existing migration 065 and version-pinned migration 143, restricted actor-owned holding progress and existing ReadBloc/FinancialScope. Current schedule SQL returns null for historical revisions not currently approved; unfunded current schedules have null fundedAt and revisedExpectedAt. No forecast is calculated on the client. Display UTC timestamps; server late=false is labeled not flagged, not a guarantee of on-time completion. No settlement payout estimate.

| Requirement | Candidate disposition |
|---|---|
| B07-01,05 | Existing version-aware portfolio/holding/progress with identity and session fences; integrated historical route UAT remains. |
| B07-02–04 | Existing full-account totals and fingerprint/change rejection; representative performance, concurrency and browser recovery remain open. |
| B07-06 | Existing portfolio and posted return reads, account-wide live/completed/other counts (#114); complete cancellation/settlement views remain partial. |
| B07-07–08 | Candidate existing authorized cycle and revised schedule/late presentation, null schedule and no funding date handling; existing milestones preserved. Collection and full milestone/delay journey remain partial; CI pending. |
| B07-09 | Policy-bound authorized document contract and historical retrieval remain open. |
| B07-10–20 | Gated backend draft/preflight and financial reference foundations; POL-09/14, trusted source, independent approval, exact allocation, fee/loss rules, atomic posting, concurrency and immutable receipts remain unresolved. No activation. |
| B07-21–23 | Existing owned posted allocation reads and shared refresh; complete authorized P/L statements, export, actual posting-trigger refresh and reconciliation remain open. |
| B07-24–27 | POL-10 and BE-20-R1–R5 recovery/replacement-sale and post-settlement disposition remain open. |
| B07-28 | Restricted reconciliation of real approved posting remains blocked. Existing engineering tests are not posting evidence. |

Five targeted regressions authored: schedule model positive, historical/unfunded/legacy, malformed response, actual holding route delay, actual historical route unavailable schedule. Full exact-head CI pending. All 134 findings and 25 backend residuals preserved. Consolidated browser acceptance and staging UAT remain mandatory. No changes to backend, migrations, financial execution or release settings.
