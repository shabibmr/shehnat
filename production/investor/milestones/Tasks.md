# Investor milestones

Base: `main` at `93cf8c11` (17 Dec 2026). Historical register: [TASKS.md](../TASKS.md) and [COMPLETION_PLAN.md](../COMPLETION_PLAN.md). This file is the queue. Do not tick the old boxes from here until the milestone is on `main`.

The older `production/investor/TASKS.md` is a different file. This one is the milestone list.

## How a milestone merges

- One milestone is one merge to `main`. Then stop.
- The next milestone starts from that updated `main`. Do not stack the next milestone on an unmerged branch.
- Money switches stay off. No deploy. No live migration.
- The standalone demo app stays deleted (PR #201). Do not restore `production/investor_demo`.

## Already on main — do not rebuild

Batches 01, the engineering half of 02, bank-account capture (04), posted-return summary, in-app inbox, and wallet statement files are already on `main`. Google sign-in and the customer API client exist. PR #197 / #198 and the deal-broker batch are on this same base and are not investor work.

## Not in these milestones

Phone OTP, PIN, biometrics, Arabic, a payment gateway, equity writes, and turning funding or payout switches on. Owner decisions: [OWNER_DECISIONS_20261216.md](../../../docs/production/OWNER_DECISIONS_20261216.md). v1 is Google plus email/password, manual USD bank wires, and a read-only Equity tab.

## Issues from the finished investor demo UI

The demo package was removed. The follow-up issues filed on 27 Dec 2026, against screens that exist on `ui-by-claude` (`02643c14`) and are not on this base, are:

| Issue | Where it lands |
|---|---|
| [#235](https://github.com/shabibmr/shehnat/issues/235) B1 and B3, own-profile fields | Milestone 1. Admin directory (B5, A1–A4) is the admin branch. B2 and B4 wait until someone asks for preference edits or verified-field corrections. |
| [#236](https://github.com/shabibmr/shehnat/issues/236) origin, destination, expected completion | Milestone 3 |
| [#237](https://github.com/shabibmr/shehnat/issues/237) open opportunities vs shipments, stage dates, documents | Milestone 3 for the investor read. The broker branch writes stage dates. |
| [#238](https://github.com/shabibmr/shehnat/issues/238) mark all notifications read | Milestone 3 |

Bring those screens across from `ui-by-claude`. Do not redraw them.

## Milestone 1 — Shared backend

Do this once, on this branch, and merge it before the admin or broker branch starts its own server. Those branches must not copy it.

Pull the functions all three apps already call into `production/backend/shared/`. The current server keeps the same routes by importing that folder.

Shared today:

- Sign-in check, actor, and permission helpers in `production/backend/src/auth.ts`
- Database transaction helper in `db.ts`
- Config, readiness, and request id
- Country and reference reads in `master-data.ts`
- Own-profile read: `kyc_read_own_profile` and `profileProjection` in `kyc-routes.ts`
- Bank-account commands in `bank-accounts.ts` (investor and broker write, admin reads)
- Idempotency and command-outcome lookup
- The listing identity both sides already store: `listing_versions.origin_country_id` and `destination_country_id` (`005_trade_management.sql`), joined in `listings.ts` and `investor-read.ts`

Done when:

- [ ] Those modules live in `production/backend/shared/` and the existing server still answers the same paths.
- [ ] `GET /api/v1/me/kyc/profile` returns the columns named in #235 B1: `email`, `email_verified_at`, `created_at`, `party_number`, `middle_name`, `preferred_timezone`, `kyc_verified_at`, and contact `verified_at`. Missing values are null. Password hashes and raw identity or bank secrets stay out.
- [ ] #235 B3: `iam_update_own_display_name` still requires an active user, `profile.own`, a trimmed name of 1–200 characters, and the version check. Display name stays off the historical KYC snapshot.
- [ ] Listing reads can return origin and destination country names from the existing country ids. No invented expected date. If no schedule column already stores it, the field is null until the broker milestone stores one.
- [ ] Current backend tests and the API drift check pass. No financial switch is turned on.

Merge this branch to `main`. Admin and broker then update from `main` before their milestone 2.

## Milestone 2 — Investor backend

Give the investor app its own server. It imports `production/backend/shared/` and serves only the customer routes: registration, own KYC, listing reads, `investor-read`, wallet, funding requests, bank accounts, customer notifications, equity read, and legal consent.

Staff, treasury, listing review, expenses, sales, and shipment-operation routes stay off this process. Same `/api/v1` paths, so the Flutter client does not change in this milestone. One PostgreSQL database.

Done when the investor server boots alone, rejects a staff-only route, and the existing investor API tests pass against it. Merge to `main`.

## Milestone 3 — Demo follow-up reads

Close #236, the investor half of #237, and #238. Show the profile fields from milestone 1 on Personal details.

- Portfolio holdings return `origin_country`, `destination_country`, and `expected_completion_at` only when a stored value exists (#236).
- Discovery returns open funding only (`remaining_cents > 0`). A contributor can still open an active or completed shipment from the portfolio (#237).
- Stage dates and investor documents appear on the shipment screen when the broker has stored them. Until then the screen shows nothing for that field.
- `POST /api/v1/me/notifications/read-all` marks every unread delivered notice for that investor in one transaction (#238). The inbox stops looping one POST per row. The demo package is not revived; the real client and `api_client.dart` call the new route.

Done when backend tests cover an empty inbox, a partial page, and a notice owned by someone else, and the Flutter tests cover one bulk call. Merge to `main`.

## Milestone 4 — Sign-in, KYC, and legal

Finish v1 access. Web, Android, and iOS Google sign-in use the real Firebase apps (B02-02, B02-03, B02-04). Add email/password because the owner decision includes it. Do not add phone OTP, PIN, or biometrics.

KYC still open on the completion plan: country-specific documents, expiry and renewal, extra evidence, and the legal text the investor actually accepts (B03). Use the signed owner decisions. Do not invent a field the decision does not name.

Done when a new customer can register, submit KYC, and accept the current legal revision on this server, and a returned application can be corrected. Merge to `main`.

## Milestone 5 — Bank details and money requests

Finish the remaining bank-account proof gap (B04-06) and the manual USD funding and withdrawal requests (B05, B08, issues #136 and #196).

The customer can ask for a transfer reference and upload one proof. That request does not credit the wallet. Staff record and a different person approves. Withdrawal places a hold only. Both switches stay off, and no receiving-account number is invented.

Done when tests show a zero balance after a customer request, and a refused proof download is logged (#196). Merge to `main`.

## Milestone 6 — Posted results, statements, and documents

Show only posted capital, profit, loss, and payout. No forecast and no expected return invented by the app.

Finish the still-open statement and document gaps (B07, B10): entry-level journal lines, investment and settlement documents the investor is allowed to open, and the shipment documents #237 asks for. Trade files stay staff-only where ADR 0004 already says so.

Done when the portfolio, the wallet statement, and a document download agree with the ledger for one posted test shipment, and an unpublished document is refused. Merge to `main`.

## Milestone 7 — Staging acceptance

Run the consolidated checks (batches 13–15) on the investor server: analyze, unit and widget tests, web and the two native release builds, and the API tests. Then staging UAT on synthetic data.

Equity stays read-only. The demo package stays deleted. A green local run is not this milestone. It is done when the pull request is ready, the investor validation and native smoke jobs are green on that commit, and the merge is on `main`. No deploy.
