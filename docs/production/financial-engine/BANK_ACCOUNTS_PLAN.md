# Party bank accounts — implementation plan (MB-10 to MB-13)

Decision: [ADR 0025](../../adr/0025-manual-bank-money-movement.md). Tasks: [MANUAL_BANK_TASKS.md](MANUAL_BANK_TASKS.md). Written 2026-12-14 against `main` at `174b49d`.

## Goal

An approved Investor or Deal Broker adds a bank account with proof, finance verifies it, and only then can it be used for a Withdrawal. An operator can register the company's receiving account. No money moves and no financial switch changes.

## What already exists

| Piece | Where |
|---|---|
| `party_bank_accounts` (encrypted numbers, last four, fingerprint, status, version) | migration 002 |
| Withdrawal requires an active, verified account at the reviewed version | migrations 055, 070, 148 |
| `bank.verify` permission, held by `finance` and `owner` | seed 001 |
| Encrypted, scanned evidence storage and party upload | `kyc-evidence.ts`, `kyc_upload_evidence` (147) |
| `sale_receiving_accounts` (operator-only table) | migration 060 |
| Investor screen listing eligible verified accounts | `investor/lib/features/withdrawal/` |

Missing: any way to create, verify, view or remove a party bank account, or to register a receiving account.

## Rules

1. Only an active customer whose party is active, KYC-approved and not suspended can add an account.
2. Required: bank country, bank name, account holder name, SWIFT/BIC, an account number or IBAN (checksum verified), and one clean `bank_proof` document owned by the party.
3. Banking-restricted countries are refused when added and again when verified.
4. Numbers are encrypted with the existing evidence key. The party sees the last four only.
5. Staff with `bank.verify` see the full number on one account at a time, because it must be compared with the proof and later used to send money. Every view and proof download is audited.
6. A keyed fingerprint refuses the same account twice for one party. Submitting a removed or rejected account again reopens it as `pending` with a new version.
7. Accounts are never edited. Changing details means remove and add, so verification is always cleared.
8. Verify and reject need the current version and a reason, and apply only to `pending`.
9. An account with an open Withdrawal (`pending`, `review`, `approved`) cannot be removed.
10. The company receiving account is registered only from an operator database connection, with a reason, and audited.

## MB-10 and MB-11 — database and API

Migration `152_party_bank_accounts.sql` (149 and 150 belong to PR #124):

- Add `proof_document_version_id`, `decision_reason`, `submitted_at` to `party_bank_accounts`.
- Extend `kyc_upload_evidence` with type `bank_proof`.
- `SECURITY DEFINER` functions; no direct table grants:
  - party: `bank_account_add`, `bank_account_list`, `bank_account_remove`
  - staff: `bank_account_queue`, `bank_account_detail`, `bank_account_proof`, `bank_account_decide`
  - operator: `operator_receiving_account` (no runtime grant)
- Add `party_bank_accounts` to the protected relations in `assertRestrictedRuntime`.

`production/backend/src/bank-accounts.ts`, registered in `app.ts`:

| Route | Who |
|---|---|
| `GET /api/v1/me/bank-accounts?after=` | party |
| `POST /api/v1/me/bank-accounts` | party |
| `POST /api/v1/me/bank-accounts/:id/remove` | party |
| `GET /api/v1/staff/bank-accounts?status=&after=` | `bank.verify` |
| `GET /api/v1/staff/bank-accounts/:id` | `bank.verify` |
| `GET /api/v1/staff/bank-accounts/:id/proof` | `bank.verify` |
| `POST /api/v1/staff/bank-accounts/:id/decision` | `bank.verify` |

All responses are `no-store` with explicit response schemas. Lists use 50-row keyset pages.

## MB-12 — receiving account script

`database/receiving-account.sh register|deactivate`, following `staff-admin.sh`: needs `DATABASE_URL` (operator login), `OWNER_ID`, `ACCOUNT_REF`, `REASON`.

## MB-13 — screens

- **Admin:** "Bank accounts" page and navigation item for `bank.verify`: queue by status, detail, open proof, verify or reject with reason and confirmation.
- **Investor:** extend the bank accounts page: all own accounts with status, add form with proof upload, remove.
- **Deal Broker:** the same, as a new `bank_accounts` feature.

## Steps and checks

| # | Step | Check |
|---|---|---|
| 1 | Migration 152 and SQL smoke test | `database/validate.sh` on a fresh local PostgreSQL 17 |
| 2 | Backend routes and tests | `npm test` with a restricted runtime login |
| 3 | Operator script | Exercised in the SQL smoke test and run once locally |
| 4 | Admin page, regenerated `schema.d.ts` | `npm run typecheck`, `npm test`, `npm run build` |
| 5 | Investor screens | `flutter analyze`, `flutter test` |
| 6 | Deal Broker screens | `flutter analyze`, `flutter test` |

Tests must cover: wrong actor and permission, KYC not approved, restricted country, bad IBAN, duplicate, resubmission, stale version, removal with an open Withdrawal, another party's account or proof, no full number in party responses, and a verified account appearing in Withdrawal options.

## Risks and limits

- The fingerprint is keyed from the evidence encryption key, so rotating that key needs a re-fingerprint step.
- Name matching between the account holder and the party is a human check by finance.
- Existing migration-upgrade CI jobs pin accepted migration sets and may need the new file accounted for.
- Applying migration 152 to staging still waits on the migration history reconciliation. Nothing here is deployed.
