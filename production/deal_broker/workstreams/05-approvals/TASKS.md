# SHEHNAT Deal Broker — 05-approvals: Listing review and revised terms

Status: 0/8 accepted at branch creation. Base: a925bd20eb8a1facbf4803882fff325f503047d1 (feat/deal-broker-app). This is a parallel work package, not a second master backlog. [Canonical tracker](../../TASKS.md).

## Assigned tasks (implementation order)

- [ ] DBR-034 — Listing review status and progress
- [ ] DBR-035 — Review comments and reasons
- [ ] DBR-036 — Returned listing correction and resubmission
- [ ] DBR-037 — Revised financial terms review
- [ ] DBR-038 — Accept or decline revised terms
- [ ] DBR-039 — Listing revision and approval history
- [ ] DBR-040 — Withdrawal and offer expiry handling
- [ ] DBR-041 — Approved terms and locked listing view

## Dependencies and ownership

Depends on submission and Admin lifecycle contracts; returned vs final rejected and immutable revision.

Own the feature module or test scope for `approvals` under the Deal Broker app. Coordinate shared app/router/config/API changes through the integration branch; do not overwrite other workstreams. Begin independent work against stable contracts and synthetic fixtures; do not bypass dependencies for actual integration or acceptance. Base predates current main: synchronize with main via the integration branch and reverify CI before merging; do not merge directly into main.

## Applicable legacy requirements (cross-reference only)

- **DB-024 — Listing review and details** → DBR-034–036,039,041. (P0; 15 Dec). History, return reason, editable returned draft, final rejection, approval and frozen revision.
- **DB-026 — Revised terms** → DBR-037–038,040. (P1; 31 Dec). Immutable offer and diff, accept/decline with version and recovery; acceptance requires fresh approval, decline returns listing; expiry.
- **DB-027 — Withdrawal before live** → DBR-040. (P1; 31 Dec). Authorized withdrawal, reason/deadline and final state; no money movement; distinguish staff cancellation.

## Completion evidence

For each ID record PR/commit, CI runs, applicable unit/widget/API tests, negative authorization and error/retry cases; record unresolved backend, policy, signing and staging/device UAT separately. Preserve server-authoritative amounts and permissions, integer minor units, private evidence and idempotency where relevant. No production financial activation, live migration or deployment without authorization. Update only this checklist for assigned IDs; integration owner reconciles the canonical tracker upon accepted merge.

## Implementation checkpoint

Partial code authored for DBR-034–041: owned lifecycle/status history, offer reasons and exact financial terms, version/expiry/decision guards, accept/decline and confirmed response, returned reopen, withdrawal with reason, approved revision display and shared-design review page. Regression tests authored. No acceptance boxes changed.

Remaining: reviewer comments and complete immutable revision history backend read contracts, side-by-side terms diff, history pagination UI, expiry refresh timer, BLoC and router/session integration, complete locked detail view, withdrawal contribution eligibility read model, localization and CI/staging verification. Server retains authorization. No PR or merge.

## Corrective checkpoint

APR-01/02/05/06 partial: fresh permission preflight, session-keyed view and correction callback; Group 03/04 integration and new-revision resubmission end-to-end pending. APR-03/07/09/10/11/12/13/16/18/19/20: timeline, exact current/proposed comparison, confirmation, timer expiry, read-after-error no replay, fresh version checks, history pagination, withdrawal confirmation, deadline and BLoC/session guards authored. APR-08 indicative capital arithmetic only (not authoritative deposit/return). APR-04/14/15 blocked detailed reviewer comments, historical revisions and withdrawal eligibility API. APR-17/21/22/23 partial approved read-only shipment/item/step/evidence view, shared design, bilingual labels and additional unit tests. APR-24 compile/CI pending. No acceptance boxes changed. No merge or deployment.

## Consolidated PR #95 evidence — 2026-12-12
49005620366 at 7a59dc369ba44a39014a6f1f94d6d4b10a2204f0: validation 150732467761 exact lockfile, zero analyzer issues, 83/83 tests and web passed; iOS 150732467754 and presence 150732391217 passed; Android 150732467730 running at inspection. Five draft creation, seven revised terms and extended positive save/review/submission widget cases passed.
DBR-034 lifecycle status/history integrated; DBR-035 reasons present, detailed reviewer comments absent. DBR-036 versioned reopen and resubmit implemented, full returned-to-correction widget scenario pending. DBR-037 exact comparison, DBR-038 accept/decline exact +3/+1 versions and accepted revision binding regression verified, UI acceptance pending. DBR-039 timeline pagination supported; complete immutable revision detail absent. DBR-040 explicit expiry, withdrawal remains disabled without contribution eligibility read contract. DBR-041 approved locked view integrated, full detail/visual acceptance pending. All eight remain unchecked.

## Approved deposit read-only checkpoint — 2026-12-12
49006321520 at c57f148479fc61d282a6cbb118a68eba4cc558ae: all four jobs passed, presence 150734651183, validation 150734694208 exact lockfile, strict analysis zero issues, 92/92 tests (nine evidence scenarios) and web, Android 150734694221, iOS 150734694255.
DBR-041 partial: supported own funding endpoint supplies approved manager deposit/waiver; exact target/status/id and unchanged lifecycle binding, unavailable on missing/invalid data; no inference of withdrawal eligibility from net raised. Eight regression cases authored. DBR-035/039 listing-specific reviewer comments/historical revisions remain absent; registration comments and staff reads are not substitutes. DBR-040 any historical contribution blocks withdrawal, keep disabled. No checklist closure.
