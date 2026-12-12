# SHEHNAT Deal Broker — 06-funding: Capital deposit and funding

Status: 0/8 accepted at branch creation. Base: a925bd20eb8a1facbf4803882fff325f503047d1 (feat/deal-broker-app). This is a parallel work package, not a second master backlog. [Canonical tracker](../../TASKS.md).

## Assigned tasks (implementation order)

- [ ] DBR-042 — Display required capital deposit
- [ ] DBR-043 — Pay deposit using internal wallet
- [ ] DBR-044 — Shareholder deposit waiver status
- [ ] DBR-045 — Listing activation and publication
- [ ] DBR-046 — Funding progress dashboard
- [ ] DBR-047 — Funding completion and overdue status
- [ ] DBR-048 — Treasury funding visibility
- [ ] DBR-049 — Listing cancellation and refund status

## Dependencies and ownership

Depends on approved listing and wallet contracts; waiver staging due 15 Dec; financial gates remain closed.

Own the feature module or test scope for `funding` under the Deal Broker app. Coordinate shared app/router/config/API changes through the integration branch; do not overwrite other workstreams. Begin independent work against stable contracts and synthetic fixtures; do not bypass dependencies for actual integration or acceptance. Base predates current main: synchronize with main via the integration branch and reverify CI before merging; do not merge directly into main.

## Applicable legacy requirements (cross-reference only)

- **DB-028 — Deposit payment** → DBR-042–043. (P1; 31 Dec). Exact server amount, balance/shortfall, confirmation, durable idempotency and uncertain-result recovery; gated.
- **DB-029 — Shareholder deposit waiver** → DBR-044. (P0; 15 Dec staging / 31 Dec complete). Staff-approved locked waiver, treasury stand-in status; no broker override; staging only until authorized.
- **DB-030 — Funding progress** → DBR-045–048. (P1; 31 Dec). Target, contributions, overdue, funding completion and planned start; no premature purchase.
- **DB-047 — Cancellation and refund status** → DBR-049. (P1; 31 Dec). Staff cancellation before goods purchased, refund status, holds and reconciliation; no broker cancellation after live.

## Completion evidence

For each ID record PR/commit, CI runs, applicable unit/widget/API tests, negative authorization and error/retry cases; record unresolved backend, policy, signing and staging/device UAT separately. Preserve server-authoritative amounts and permissions, integer minor units, private evidence and idempotency where relevant. No production financial activation, live migration or deployment without authorization. Update only this checklist for assigned IDs; integration owner reconciles the canonical tracker upon accepted merge.

## Implementation checkpoint

Initial code authored for DBR-042–049: exact server funding and wallet models, deadline/waiver/financial-gate validation, confirmation UI, versioned deposit review, actor-scoped durable intent interface and same-key retry, server receipt parsing, raised/remaining progress and status display using shared SHEHNAT components. No manual publication, treasury posting, cancellation or refund command exposed. Tests authored; acceptance boxes unchanged.

Remaining: concrete encrypted durable intent store and atomic reservation/reconciliation tests (no production fallback), auth/Group 11 wallet integration, BLoC/router and localization, waiver staging verification, listing activation and overdue/funding completion read models, broker-safe treasury and refund detail APIs, full CI/staging. Existing financial execution gates remain unchanged. No PR or merge.

## Corrective checkpoint

FND-01/04/05/06/07/08/09/10: actor preflight, cryptographic key, exact intent comparison, durable same-key replay, receipt record, duplicate guards and confirmation authored. FND-02/03 partial: encrypted platform storage adapter and single-isolate serialization, native persistence/crash and cross-process verification pending; web writes deliberately unavailable. FND-11/12/14/15/16/20: live deadline indicator, waiver disclosure, live status, net funding and readiness distinction, separate BLoC. FND-13/17/18 partial or blocked: no broker Treasury/refund breakdown. FND-19/21/22/23 partial: integration contract, bilingual UI, synthetic storage concurrency tests. FND-24 lockfile and SDK/CI verification pending. No acceptance checkboxes changed; no financial gates changed.

## Consolidated funding checkpoint — 2026-12-13
125/125 tests and all four jobs passed in 49018504765. Fresh candidate adds funding eligibility, exact disclosures and synthetic deposit intent store/receipt tests; payment UI and transport remain disabled. Backend manager deposit lacks approved-version precondition; durable native crash/cross-process and web storage acceptance outstanding. Treasury actual payment/refund detail still unavailable. No task checkbox closed.

## Engineering scope and residual register — 2026-12-13
49019553553 at 117335bf04107e105020217c6f288fe8dfca7624 passed all four jobs: presence 150777651134, validation 150777698520 exact lockfile, zero analysis issues, 142/142 tests and web, Android 150777698414, iOS 150777698498.
| ID | Included | Retained residual |
|---|---|---|
| DBR-042 | exact server required deposit and wallet shortfall, protected read UI | staging/waiver validation |
| DBR-043 | gated deposit repository, same-key intent, synthetic store tests | approved revision command binding, native crash/cross-process and web durability, independent financial approval; disabled |
| DBR-044 | approved locked waiver and stand-in disclosure | waiver policy/staging UAT |
| DBR-045 | server listing publication status | automatic activation acceptance, no broker publication command |
| DBR-046 | exact net raised/target/remaining | full contribution detail and staged dashboard acceptance |
| DBR-047 | deadline and target-reached distinction | authoritative initial capital/release eligibility, overdue and planned-start acceptance |
| DBR-048 | approved Treasury stand-in disclosure | actual Treasury contribution/release breakdown |
| DBR-049 | cancellation/withdrawn status | authoritative refund/holds/reconciliation, no broker cancellation |
All eight remain unchecked; scope not release acceptance.
