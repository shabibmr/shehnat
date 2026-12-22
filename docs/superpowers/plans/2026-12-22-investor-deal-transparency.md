# Implementation Plan: Investor deal transparency on `manual-test`

Source policy: `production/investor/docs/POLICY_DECISIONS.md`, INV-TRANSPARENCY-20261217 (arrives with Task 1).
Source design for the quantity endpoint: B01 R009 comment on PR #204.
Replaces PR #204 for `manual-test`. PR #204 targets `main` and is left as it is.

## Overview

Show investors the Deal Amount and the exact quantity and unit of each shipment item on
opportunity cards, opportunity detail, investment review, portfolio and the demo account.
PR #204 delivered the amount on the older screens and a backend quantity reader with no route.

## Decisions already made

- Deal Amount is the approved total planned trade cost: `funding_target_cents`, or
  `expectedCostCents` for a holding's version. No new stored value and no new calculation.
- The funding target is still shown separately, even though the number is the same.
- Quantities are decimal strings with their unit. Never add them across units, and never show
  zero for missing data.
- No migration. The reader uses existing grants (038) and authorization (065, 143) in one
  read-only repeatable-read snapshot.
- Endpoint: `GET /api/v1/listings/:id/quantities`, optional `versionId`, registered in
  `investor-read.ts`. A historical holding must pass its own version.
- Keep the redesigned screens. Place the new lines in them; do not restore #204's layout.

## Tasks

### Phase 1: Deal Amount

- [x] **Task 1: Bring over PR #204's commits** (M)
  - Cherry-pick `6c91543e`, `506ad060`, `f8d06659`, `bef64872`, `20a20ba2` with `-x`.
  - `TASKS.md`: keep both sides. `data.dart`: keep both `expectedMarginCents` and
    `dealAmountCents`. `pages.dart`: resolve to the `manual-test` side; Task 2 places the lines.
  - Verify: backend builds, `investor-shipment-quantities.test.mjs` passes, app analyzes clean.
- [x] **Task 2: Deal Amount on the redesigned screens** (M), after 1
  - `OpportunityCard` (full and Home compact), `_OpportunityOverview`, the investment review
    under `showReviewedTerms`, and `InvestmentDetailPage`.
  - The review shows the amount only for the version being confirmed.
  - All text goes through `InvestorStrings`.
  - Verify: `deal_amount_test.dart` covers each screen; layout and accessibility tests still pass
    at large text sizes.
- [x] **Task 3: Deal Amount on portfolio cards** (M), after 1
  - `/api/v1/me/portfolio` items gain `deal_amount_cents` for the holding's own version
    (additive). Update `Holding`, the portfolio card and the demo backend.
  - Verify: a holding on an older version shows that version's amount, not the current one;
    `investor-read` tests and portfolio pagination tests pass.

**Checkpoint 1:** amount visible on every screen the policy names; tests green; owner looks at it.

### Phase 2: Quantity on detail, review and holding

- [x] **Task 4: Quantity endpoint** (M), after 1
  - Route with a closed response schema: `listingId`, `listingVersionId`, `currency: USD`,
    `dealAmountCents`, `shipments` (max 20; strictly increasing `number`; max 100 `items` each
    with `quantity` and `unit`).
  - `Cache-Control: no-store`; 400, 403, 404; safe 503 for an invalid stored record. Oversized
    data is rejected, not truncated.
  - Add the 20/100 bounds to the reader. Regenerate `production/admin/src/api/schema.d.ts` with
    `npm run gen:api`.
  - Verify: HTTP tests for eligible non-holder, contributor, owned old version, non-owner and
    wrong version, on PostgreSQL 17 and 18 with the restricted login; `gen:api:check` passes.
- [x] **Task 5: App data and detail screen** (M), after 4
  - Endpoint entry, API call, model that rejects a mismatched listing or version, and a
    per-shipment quantity panel on the detail screen.
  - Loading, error and "no quantities recorded" states. Cleared on sign-out like other reads.
  - Verify: repository and widget tests, including mixed units and six decimal places.
- [x] **Task 6: Review and holding screens** (S), after 5
  - Review: fetch without `versionId` (a non-holder has no holding) and block confirmation if the
    returned version differs from the reviewed `approvedVersionId`, or if the fetch fails.
  - Holding: fetch with the holding's `versionId`.
  - Verify: widget tests for match, mismatch, failure and an older holding.
- [x] **Task 7: Demo account** (S), after 5
  - `demo_backend` serves quantities from each demo deal's existing lot count and tonnes per lot.
    (Done with Task 5, which could not pass the demo tests without it.)
  - Legacy `Demo/frontend` keeps #204's amount lines and gets the same label as the app.
  - Verify: demo backend and widget tests; demo isolation test still passes.

**Checkpoint 2:** quantity visible on detail, review and holding, for real and demo accounts.

### Phase 3: Quantity on cards and portfolio

- [x] **Task 8: Design the batched read** (S), after 4
  - B01 R009 rules out one request per card and asks for a bounded batched design first.
  - Proposal to put to B01: one request for up to 100 (listing, version) pairs, with the same
    authorization per pair and short per-item totals by shipment.
  - Verify: design agreed on the PR before any code.
  - **Design (approved by the owner, 22 December 2026):**
    - `POST /api/v1/listings/quantities`, a read with a body so 100 pairs fit. Body:
      `items`, 1 to 100 of `{listingId, versionId?}`. Without `versionId` it means the current
      approved version, as the single route does.
    - Response: `items` of `{listingId, listingVersionId, lines, moreLines}`. `lines` holds the
      first three items in shipment then item order, each `{quantity, unit}`; `moreLines` counts
      the rest. Nothing is added together.
    - One read-only repeatable-read snapshot. Each pair goes through the same authorizer as the
      single route, under a savepoint so a refused pair is left out without ending the read.
      Refused and unknown pairs look the same: absent.
    - `no-store`, closed schema, customers only. An invalid stored record is left out, not guessed.
    - Cards and portfolio send one request per page and show nothing for an absent pair.
- [x] **Task 9: Batched read, cards and portfolio** (L, split once Task 8 is agreed), after 8
  - Verify: one request per page of cards; a pair the investor may not see returns nothing for
    that pair; pagination tests pass.

### Phase 4: Close out

- [x] **Task 10: Full verification and trackers** (M), after 1 to 9
  - Full backend and Investor test runs; web, Android and iOS builds; a browser pass on real and
    demo accounts.
  - Update `TASKS.md` and `COMPLETION_PLAN.md`. Close B06-09, GAP-028 and SHP-04 only if the
    evidence covers them.

## Risks

| Risk | Impact | Mitigation |
|------|--------|------------|
| Pull requests into `manual-test` run no checks; only a supplemental Investor job runs after merge | High | Run backend, contract and Flutter checks locally and record the results on the PR |
| #188 (and #193) also change these screens on `manual-test` | Medium | Keep UI edits small; whichever merges second re-places its lines |
| Admin `schema.d.ts` already differs between `main` and `manual-test` | Low | Regenerate on this branch; never edit by hand |
| #204's restricted-login test may rely on fixtures that differ here | Medium | Run it in Task 1, before building on it |

## Open questions

- Task 8's design was approved by the owner; B01 has not reviewed it separately.
- Deal Amount and funding target show the same number under two labels. This follows the recorded
  decision; say so if you want it shown differently.
