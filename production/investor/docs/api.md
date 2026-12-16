# Investor API in the current application

The Flutter client calls `production/backend` under `/api/v1`. Firebase Google sign-in supplies a Firebase ID token as `Authorization: Bearer`. The backend verifies issuer, audience and account eligibility. Firebase owns authentication and token refresh. Server errors carry `code` and optionally `requestId`; the app shows a bounded support reference where available.

The paths below are relative to `/api/v1`. The client inventory is [endpoints.dart](../lib/api/endpoints.dart).

| Workflow | Method and path | Current contract |
|---|---|---|
| Sign-in, registration | GET `/auth/registration-eligibility`, POST `/auth/register`, GET `/me` | Registration uses a verified identity and server eligibility. `/me` supplies the account, party and permissions. |
| Profile | GET, PATCH `/me/party` | Own profile, access status and eligible equity flag. Profile updates are versioned. |
| Reference data | GET `/meta/countries`, `/meta/categories`, `/meta/listing-options` | Countries and categories are public. Listing options require an authorized session. |
| KYC | GET, POST `/me/applications`, POST `/me/applications/:id/submit` | Own applications and versioned submission, including configured legal-document IDs and evidence references. |
| KYC evidence and policy | GET `/me/kyc/evidence`, `/me/kyc/profile`, `/me/kyc/legal-documents`; GET, POST `/me/documents` | Own recoverable evidence, profile and active legal documents. Upload accepts PDF/JPEG/PNG up to 5 MiB and requires configured scanning. Separate generic consent APIs exist in the backend; the Investor KYC UI uses its submission contract. |
| KYC review comments | GET `/applications/:id/comments?limit=50&before=<comment UUID>` | Own application only; participant-visible body, own-author flag, time and bounded descending cursor. Read-only UI; internal staff notes and identities excluded. |
| Legal consent history | GET `/me/consents?limit=50&before=<receipt UUID>` | Own immutable acceptance receipts (document ID, code, locale, revision, content hash, server acceptance timestamp). Read only; historical document bodies and separate agreement/signature policy remain outstanding. |
| Discovery | GET `/listings`, `/listings/:id`, `/listings/:id/funding` | Authorized listing, approved terms and figures; no uploaded counterparty evidence. |
| Participation | POST `/listings/:id/contributions` | Exact `amountCents` string, immutable approval version/rule and risk acknowledgment for new writes, with `Idempotency-Key`. The server enforces funding capability, eligibility and exact posting. |
| Portfolio, progress and returns | GET `/me/portfolio`, `/me/portfolio/:listingId`, `/listings/:id/progress`, `/me/returns`, `/me/returns/summary` | Own data. The app pins historical holdings to `versionId` and uses `snapshot` fingerprints on additional portfolio/holding/return pages. Changed projections require refresh. Posted returns expose recorded outcomes. Account posted totals come from `/me/returns/summary`. The app does not sum a partial history page into those totals. |
| Wallet | GET `/me/wallet`, `/me/wallet/transactions` | Exact cent strings, holds and restrictions. Transactions support `before`, `limit`, `kind` and `direction`. Wallet rows are net signed totals per journal. |
| Add funds | GET `/me/wallet/top-ups` | Own history with a `before` keyset cursor. A provider-backed deposit request and verified production credit remain outstanding. |
| Withdrawals | GET `/me/withdrawals/options`, GET `/me/withdrawals`, POST `/me/withdrawals/reviewed` | Owned verified bank options, offset history, and reviewed request with exact cents, bank ID/version and `Idempotency-Key`. An internal hold and staff approval are distinct from verified external payout. The application uses the reviewed command. |
| Inbox | GET `/me/notifications`, POST `/me/notifications/:id/read` | Recipient-only paginated list and mark-read receipt. Preserves loaded pages and consumes the authoritative unread count. |
| Equity | GET `/me/equity`, `/me/equity/treasury` | Server-authorized equity and own posted distributions. The app reads posted amounts. |

The backend remains authoritative for restrictions, command authorization and execution gates. See [release acceptance](RELEASE_ACCEPTANCE.md) for exact evidence and remaining operational checks.

### Recent account activity

GET /api/v1/me/activity returns at most 20 events for the authenticated customer. The server orders by event time, ID and kind descending. Wallet journals are netted per actor and journal. Top-up and withdrawal request timestamps describe creation only. Delivered in-app notifications expose no message, token or payload. No external payment or settlement state is inferred. Requires migration 151. Older deployments must surface an unavailable panel.

### Posted wallet date filter

GET /api/v1/me/wallet/transactions accepts paired from and through dates in YYYY-MM-DD. Both UTC calendar days are inclusive. Filtering occurs before the existing journal grouping and cursor limit. Missing pairs, impossible dates and reversed ranges are invalid. A filtered page contains net journal values only. No opening balance, closing balance or receipt is derived from the page.

### Wallet period balances (B10-15)

Dated transaction reads include a USD summary across the authenticated party's posted wallet journals. Opening includes postings before the first UTC day. Closing includes postings through the selected last UTC day, limited to records available at asOf. Credits and debits are positive magnitudes after netting each journal. Withdrawal and compliance hold balances at the cutoff are separate. Type, direction and cursor affect rows only.

The SHA-256 snapshot covers the party, dates, immutable period journal identities and totals. It detects changes between pages. It does not grant access or certify a receipt. The client clears changed pages and checks journal counts and sums on unfiltered completion. Legacy responses without a summary display no inferred totals.
