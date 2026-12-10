# Investor app tasks

Filtered from the repo `TASKS.md` on 2026-12-10 for the Investor App only. Section numbers point at that file. Deal Broker, staff, Admin and database migration work is left out unless the investor app is blocked on it.

The scaffold on this branch covers navigation, the Shehnat theme, an API client for the live routes, secure token storage, and placeholder pages for the 15 + 2 screens. It does not complete the P0 app.

## App

- [ ] P0 · §12 · Flutter foundation still open beyond this scaffold: real OIDC, localization, and production error and loading states on live data.
- [ ] P0 · §12 · Investor App: login, profile and KYC, upload, review status, discovery and detail, wallet, investment, portfolio, shipment progress, returns, notifications.
- [ ] P0 · §12 · Client integration against staging, accessibility, responsive layout, and the device matrix.
- [ ] P0 · §12 · User acceptance, demo data kept apart from real data, store signing and web hosting.
- [ ] P0 · § Delivery · Acceptance of the Investor App. The 15 December 2026 target was not met.

## Screens this scaffold is standing in for

- [ ] AUTH-03 Login against a real OIDC provider. The debug token field is not the product login.
- [ ] REG-01 Register, including terms acceptance, once consent and OIDC exist.
- [ ] REG-04 and REG-12 KYC upload and status, including returned and rejected resubmission.
- [ ] DASH-01 and SHP-01 Home and shipment discovery from `GET /api/v1/listings`.
- [ ] SHP-03 Shipment detail. Blocked on an investor listing-detail API.
- [ ] SHP-11 Invest. The contribution route exists and the financial gate is closed.
- [ ] INV-01 and INV-03 Portfolio, progress and returns. No read API yet.
- [ ] WAL-01 Wallet balance and statement from the live wallet routes.
- [ ] WAL-02 Add funds. No provider.
- [ ] WAL-05 Withdraw, including the USD 10,000 owner threshold.
- [ ] PROF-01 Profile and notifications.
- [ ] EQ-01 and EQ-07 Equity and treasury profit. Hidden until administration activates equity. The split among investors is not approved.

## Backend the app is blocked on

- [ ] P0 · §3 · OIDC provider, refresh, logout and session revocation.
- [ ] P0 · §4 · KYC address, contact and consent checks. Scanner on staging, or every upload fails closed.
- [ ] P0 · §4 · Rejected and returned resubmission, and cross-party document access.
- [ ] P1 · §6 · Investor listing detail, stage and progress, search, filter, and expected versus actual figures.
- [ ] P0 · §7 · Funding replay, idempotency and API-level contribution tests. The execution gate stays closed until authorized.
- [ ] P0 · §7 · Verified wallet top-up. No manual credit.
- [ ] P1 · §7 · Portfolio, contribution detail, wallet filters and statements.
- [ ] P0 · §9 · Withdrawal request, bank snapshot, hold, finance approval, and the owner threshold at USD 10,000.
- [ ] P1 · §9 · Withdrawal history and notifications in the app.
- [ ] P1 · §11 · Investor return statements. Settlement posting itself is staff work.
- [ ] P1 · §3 · Notification inbox, legal consent, and bank-account APIs.
- [ ] P0 · §12b · Equity and deposit-waiver rules stay gated. Production stays closed until the shareholder share, reserve fund and Sharia view are signed off.

## Already available to this client

- [x] Identity KYC submission and document upload routes, failing closed without the scanner.
- [x] Live listing summary discovery for an approved investor.
- [x] Investor contribution and funding-progress routes, behind the execution gate.
- [x] Own wallet balance and paginated transaction history.
- [x] Own profile read and display-name update.

## Not this app

Deal Broker registration and listings, staff review, treasury administration, settlement posting, the Admin web app, and database migrations. Those stay in the root `TASKS.md`.
