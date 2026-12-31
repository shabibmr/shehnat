# Admin milestones

Base: `main` at `93cf8c11` (17 Dec 2026). Historical register: [TASKS.md](../TASKS.md) and [COMPLETION_PLAN.md](../COMPLETION_PLAN.md). This file is the queue. The React app stays (decision D5). Do not start a Flutter rewrite (ADM-102).

## How a milestone merges

- One milestone is one merge to `main`. Then stop.
- The next milestone starts from that updated `main`.
- Money switches stay off. No deploy. No live migration.
- Do not invent an AML vendor, a receiving-account number, or a compliance window. The signed rules are in [OWNER_DECISIONS_20261216.md](../../../docs/production/OWNER_DECISIONS_20261216.md).

## Already on main — do not rebuild

Sign-in, the review queue, KYC preview, staff inbox, deal-broker directory, listings, manual top-up and payout screens, sales proceeds, treasury, and shareholders already exist under `production/admin/src/pages/`. Groups 01 and the merged engineering slices are not this queue. ADM-037, ADM-038, ADM-048, and ADM-065 stay blocked until a signed rule exists. ADM-098 (Arabic) and ADM-099 (shortcuts) are out of v1.

## Wait for the shared backend

Milestone 1 of the investor branch extracts `production/backend/shared/` and extends the own-profile read (GitHub #235 B1 and B3). Do not copy that work here.

This branch does not start milestone 1 below until that shared merge is on `main`. Update this branch from `main` first.

Investor follow-up issues from 27 Dec 2026: #236, #237, and #238 are investor and broker work. This branch takes only the admin half of [#235](https://github.com/shabibmr/shehnat/issues/235).

## Milestone 1 — Admin backend

Stand up `production/backend-admin`. It imports `production/backend/shared/` and serves only staff routes: IAM, the review queue, KYC review, deal-broker directory, listing review, manual top-ups and payouts, treasury, configuration, shipment operations, expenses, sales, and audit.

Customer registration, investor funding, and broker draft editing stay off this process. Same `/api/v1` paths. One database.

Done when the admin server boots alone, a customer token cannot call a staff route, and the current admin API tests pass. Merge to `main`.

## Milestone 2 — Investor directory

Close the admin half of #235.

- `GET /api/v1/staff/investors` with a bounded cursor, status and KYC filters, and search by party number, display name, or email.
- `GET /api/v1/staff/investors/:partyId` returns the non-secret profile #235 lists. Never return a password hash or a raw identity or bank field.
- An Investors page and a read-only detail page, grouped like Personal details: account, identity, contact and address, financial background.
- Links to the existing KYC history, bank accounts, and audit log.
- Audit and KYC review show display name apart from the legal name (A3).
- Regenerated `schema.d.ts` and tests for loading, 403, 404, empty search, and a sparse unverified profile.

Done when those two routes and both pages pass the API drift check and the page tests. Merge to `main`.

## Milestone 3 — Review desks that are still open

Build only the rows whose backend or screen is still missing. Staging-only checks wait for milestone 7.

- ADM-040 registration history on the review screen.
- ADM-049 exposure changes with history, and suspend or reactivate a deal broker.
- ADM-058 revised terms: the three financial terms the backend already supports, plus the broker accept or decline. No free-form term editor.
- ADM-059 buyer and supplier verification. The backend for this row is missing.
- ADM-046 and ADM-055 need the broker client from the broker branch before an end-to-end check. Do not fake that client here.

Leave ADM-037, ADM-038, and ADM-048 as labels of "not signed" if the policy is still unsigned. Do not store a made-up sanctions result.

Done when each built row has an API test and a page test, and the unsigned rows are still visibly blocked. Merge to `main`.

## Milestone 4 — Operations desk

Owner decision: admin records shipment execution, expenses, and sales. The broker app does not grow a second operations tool.

- ADM-082 step assignment, state, documents, and skip approval. No in-place edit of an approved plan.
- ADM-083 a live plan change goes through review, and a cost change goes through finance.
- ADM-086 late and overdue flags and the operations timeline.
- The sales and expense screens that already exist stay the place a staff member records those facts.

Done when one synthetic shipment can move a step, take an expense, and take a sale, each by a staff member whose role is allowed, and a second person is required where the rule already says so. Merge to `main`.

## Milestone 5 — Treasury and settlement screens

The commands are largely merged and gated off. This milestone is the staff screen and the maker-checker, not a switch.

- ADM-076 overdue funding queue.
- ADM-077 treasury decision with a second person and idempotency.
- ADM-079 treasury and reserve balances and history.
- ADM-080 withdrawal decisions and cancelled-listing refunds.
- ADM-081 settlement review: one person proposes, a different person approves or sends it back.
- ADM-064 shareholder funding stays gated. ADM-065 stays closed until the share, reserve, stand-in, and Sharia sign-off exist. ADM-072 (editing money rules) waits on ADM-065. ADM-066 resale stays out until that policy exists.

Done when the screens refuse to post while the switch is off, and two different staff identities are required for an approval test. Merge to `main`.

## Milestone 6 — Staff roles and audit export

- ADM-075 owner management of existing staff: role, status, and name, with the version check. New staff still come from the operator command, not a self-serve form.
- ADM-087 owner audit search and a bounded export with a reason.

Done when an owner can change a role and export a bounded slice, and a non-owner receives 403. Merge to `main`.

## Milestone 7 — Staging acceptance

This is the open "verify on staging" set and GitHub [#125](https://github.com/shabibmr/shehnat/issues/125): ADM-017 MFA enforcement, ADM-019 token age, ADM-025 assignment, ADM-032 and ADM-034 and ADM-036 KYC with a synthetic applicant, ADM-043 listing approval, ADM-056 final approval, ADM-089 through ADM-095 environment, synthetic data, accessibility, browsers, and signed UAT. ADM-100 is that acceptance. ADM-090 stays synthetic data only. ADM-097 production deploy is not this milestone and is not authorized here.

Done when the UAT scenarios in `production/admin/docs/uat-scenarios.md` have been run on staging against this admin server and the result is recorded on the merge. No production deploy.
