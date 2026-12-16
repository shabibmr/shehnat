# Manual bank Top-up and Withdrawal — task list

Decision: [ADR 0025](../../adr/0025-manual-bank-money-movement.md). Created 2026-12-14. Plan for section 1: [BANK_ACCOUNTS_PLAN.md](BANK_ACCOUNTS_PLAN.md).

Migration numbers: 149 and 150 are reserved by PR #124. Start at 152 and recheck open branches before writing SQL.

## 0. Decisions

- [x] MB-01 — Owner threshold, bank charges, third-party payers, currency and spent credits decided (2026-12-14).
- [x] MB-02 — Legal confirmation on holding client funds. *(2026-12-16 owner decision: handled outside the system; does not block engineering, staging, or PR #166 — see [Owner Decisions Register](../OWNER_DECISIONS_20261216.md).)*
- [x] MB-03 — Company receiving USD bank account and staff roles. *(2026-12-16 owner decision: keep the corporate receiving account configurable as needed rather than mandated upfront; seed a synthetic receiving account + Finance/Owner test logins on staging.)*
- [x] MB-04 — Update the Top-up and Withdrawal entries in `GLOSSARY.md`.
- [x] MB-05 — Owner policy clarification (`IBD-M2`, 2026-12-16): exact `bank_reference` may be reused if the prior entry was reversed, and **no minimum or maximum deposit limit** applies (`$0` floor / uncapped).

## 1. Bank accounts (needed first) — in progress on `feat/manual-bank-accounts`

- [x] MB-10 — Party adds a bank account; numbers stored encrypted, only last four shown. Done when a duplicate or restricted-country account is refused.
- [x] MB-11 — Finance verifies or rejects it with proof. Done when only verified accounts can be used and any change clears verification.
- [x] MB-12 — Audited operator script to register a company receiving account.
- [x] MB-13 — Screens: add and view in Investor and Deal Broker apps; verification queue in Admin.

## 2. Database and backend

- [x] MB-20 — Migration: manual entry table, setting `finance.manual_bank_enabled` (false), proof document type, restricted grants.
- [x] MB-21 — Record, approve and reject a Top-up. Approval posts `external` → Wallet, writes the payment records (`manual_bank`), claims the bank reference, audits and notifies, all in one transaction.
- [x] MB-22 — Migration and commands for Withdrawals: `approved` → `processing` (claimed, then sent recorded) → `paid` or `failed`. Replaces the guard that blocks these states. Holds become `consumed` or `released`; reject is blocked once claimed.
- [x] MB-23 — Reversal of a posted Top-up, two-person.
- [x] MB-24 — Staff queue and detail endpoints; regenerate Admin API types.
- [x] MB-25 — Confirm Top-up and Withdrawal history reads correctly for both Investors and Deal Brokers, including `paid` and `failed`. Checked through the API for both roles and in the Investor app.
- [x] MB-36 — Deal Broker app: Wallet history and Withdrawal request screens.

## 3. Admin screens

- [x] MB-30 — Record a Top-up: find party, enter details, upload proof.
- [x] MB-31 — Approval queue; approve is unavailable to the person who recorded it.
- [x] MB-32 — On an approved Withdrawal: claim, record sent or failed, and confirm.
- [x] MB-33 — History with reversal request and approval.

## 4. Acceptance

- [x] MB-40 — The recorder cannot approve or confirm, tested against the database directly.
- [x] MB-41 — Same bank reference twice is refused, including against a Shipment receipt.
- [x] MB-42 — Concurrent approvals and replayed requests post once.
- [x] MB-43 — Restricted, unapproved or blocked-country party is refused at record and at approval.
- [x] MB-44 — Switch off means every write is refused.
- [x] MB-45 — Ledger sums to zero and no Wallet goes negative after every scenario, including reversal and failed payout.
- [ ] MB-46 — Staging run with synthetic money and two staff accounts, plus a daily bank-to-ledger reconciliation procedure written down. The procedure is written: [MANUAL_BANK_RECONCILIATION.md](MANUAL_BANK_RECONCILIATION.md). The staging run is outstanding. The Admin flows were rehearsed in a browser on the disposable local stack (`production/local`), which is not the staging run.

## Order

MB-01 → 10–12 → 20–21 → 30–31 (money in usable) → 22, 32 (money out) → 23, 33 → 40–46.

## Not included

Payment gateway, settlement and profit distribution, turning on investing, Treasury or Reserve fund funding, non-USD receipts.
