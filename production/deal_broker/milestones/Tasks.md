# Broker milestones

Base: `main` at `93cf8c11` (17 Dec 2026). Historical register: [TASKS.md](../TASKS.md). This file is the queue. The app in this branch is `production/deal_broker`. The old `production/deal-broker/` note is not a second app.

## How a milestone merges

- One milestone is one merge to `main`. Then stop.
- The next milestone starts from that updated `main`.
- Money switches stay off. No deploy. No live migration.
- v1 for this app is onboarding, listings, counter-offers, and deposit/wallet. Admin records shipment execution, expenses, and sales. Do not add that operations work here. See [OWNER_DECISIONS_20261216.md](../../../docs/production/OWNER_DECISIONS_20261216.md).

## Already on main — do not rebuild

`production/deal_broker/TASKS.md` still shows DBR-009 through DBR-015 open. That tracker is stale. Those slices merged in PR #197 and PR #198: Google sign-in, role selection, identity KYC, trader and company registration, evidence upload, and agreement-gated submission.

The Flutter app already has `access`, `onboarding`, `listings`, `planning`, `approvals`, `funding`, `bank_accounts`, `wallet`, `operations`, `expenses`, `sales`, and `settlement`. Batch 4 (expenses, sales, receipts, settlement) merged as PR #118, which is this base. New operations screens are admin work, not a reason to extend those folders.

## Wait for the shared backend

Milestone 1 of the investor branch extracts `production/backend/shared/`: sign-in, database access, countries, own-profile (GitHub #235 B1), bank accounts, idempotency, and listing country names. Do not copy that work here.

This branch does not start milestone 1 below until that shared merge is on `main`. Update from `main` first.

Of the 27 Dec 2026 investor issues, this branch owns the write side of [#237](https://github.com/shabibmr/shehnat/issues/237): broker-specified stage dates, and the listing documents an investor is later allowed to open. #235, #236, and #238 are not broker screens.

## Milestone 1 — Broker backend

Stand up `production/backend-broker`. It imports `production/backend/shared/` and serves only the v1 broker routes: registration and KYC, listing draft and submit, review replies (accept or decline revised terms), deposit, and wallet.

Staff review, treasury, investor portfolio, expenses, sales, and shipment-operation commands stay on the admin server even if this app still has old screens for them. Same `/api/v1` paths for the routes that move. One database.

Done when the broker server boots alone, a customer token cannot draft a listing, and the current deal-broker API tests pass. Merge to `main`.

## Milestone 2 — Returned registration

DBR-016, DBR-017, and DBR-018 are the first rows the stale tracker still has that #197 and #198 did not ship.

- A returned application can be corrected and submitted again.
- The broker can see the exposure limit and whether they are allowed to submit.
- A suspended or restricted account cannot create or submit a listing, and the screen says why.

Done when tests cover a returned application, a stale version, and a suspended actor. Merge to `main`.

## Milestone 3 — Listing, counter-offer, deposit, and wallet

Prove the v1 path on the broker server and build only the holes. Before writing a DBR-019 through DBR-048 row, check the code on `main`. The tracker still lists rows the app already implements. Skip those.

The path that must work:

- Create a draft, edit it, and delete an unsubmitted draft.
- Product, origin, destination, buyer, supplier, shipment plan, costs, and terms.
- Submit, read review comments, correct a return, and accept or decline revised terms.
- See the required deposit, pay it from the wallet, and see funding progress.
- Withdraw an offer that is still allowed to be withdrawn.

#237 write side, in this same milestone:

- The broker can store optional estimated dates for stages 0–6 on the listing.
- The investor read from the investor branch can return those dates. Do not invent a date the broker did not enter.
- Listing documents the investor is allowed to see are stored here and refused to anyone else. Staff-only trade files stay staff-only (ADR 0004).

Shareholder deposit waiver and treasury funding stay visible as status only. Do not turn those switches on.

Done when one broker identity can walk draft → submit → accept terms → deposit on the broker server, the stage dates round-trip to the investor read model, and a second broker cannot see the first broker's draft. Merge to `main`.

## Milestone 4 — Tracker and release check

Reconcile `production/deal_broker/TASKS.md` with this base so DBR-009 through DBR-015 are not listed as open, and so operations rows point at the admin milestones instead of this app.

Then run the deal-broker analyze, unit, and widget tests, plus the broker server tests, on the merged head. Web, Android, and iOS smoke follow the same ready-for-review rule as the other apps. No deploy.

Done when the tracker matches the code and the broker validation job is green on the merged commit.
