# Investor app API

Client: `production/investor`. Server: `production/backend`, prefix `/api/v1`.

Sign-in is an OIDC access token sent as `Authorization: Bearer`. The provider is not selected. There is no Shehnat password or OTP route.

Money fields are integer cent strings. Contribution calls send `Idempotency-Key`. Errors are `{ "code", "requestId" }`.

Staff, Deal Broker and treasury-admin routes are not used by this app.

## Live

These routes exist on the server today.

| Method | Path | Screen | Notes |
|---|---|---|---|
| GET | `/api/v1/meta/countries` | Register, KYC | Public |
| GET | `/api/v1/meta/categories` | Shipments | Public |
| GET | `/api/v1/meta/listing-options` | Shipment detail | Signed-in customer. Stage names and rule versions |
| POST | `/api/v1/auth/register` | Register | Body `firstName`, `displayName`. Requires a verified OIDC email |
| GET | `/api/v1/me` | Session | Account, party id, permissions |
| GET | `/api/v1/me/party` | Profile, KYC | Includes `kyc_status` and `version` |
| PATCH | `/api/v1/me/party` | Profile | Body `displayName`, `version` |
| GET | `/api/v1/me/applications` | KYC status | Own applications |
| POST | `/api/v1/me/applications` | KYC | Body `applicationType`: `identity_kyc` |
| POST | `/api/v1/me/applications/:id/submit` | KYC | Identity fields plus two document version ids |
| GET | `/api/v1/me/documents` | KYC | Own document metadata |
| POST | `/api/v1/me/documents` | KYC | PDF, JPEG or PNG, max 5 MiB, base64. Fails closed without the scanner |
| GET | `/api/v1/listings` | Home, Shipments | Approved investors only. Live listings, summary fields |
| GET | `/api/v1/listings/:id/funding` | Shipment detail, Invest | Target, raised, remaining, manager deposit |
| POST | `/api/v1/listings/:id/contributions` | Invest | Body `amountCents`. `Idempotency-Key` required. `503 financial_execution_disabled` while the gate is closed |
| GET | `/api/v1/me/wallet` | Wallet | `walletBalanceCents`, holds, `withdrawalRestricted` |
| GET | `/api/v1/me/wallet/transactions` | Wallet | Query `limit`, `before`. `Cache-Control: no-store` |

### Participation read endpoints

| Method | Path | Contract |
|---|---|---|
| GET | `/api/v1/listings/:id` | Approved listing fields, country labels, immutable version/rule references, funding raised/remaining. Eligible investors may view live listings; existing investor contributors may view their approved terms. No uploaded evidence or counterpart identity. |
| GET | `/api/v1/me/portfolio` | Own investor contributions grouped by listing/version. `items`, `hasMore`; latest 100 positions. Values are cent strings, not account-wide return figures. |
| GET | `/api/v1/me/portfolio/:id` | Own aggregate, `contributions` (latest 100), own journal references and `hasMore`. Other users' positions return 404. |

All three are authenticated and `Cache-Control: no-store`. The wallet execution capability reflects the existing funding gate; no API enables the gate. The manager detail endpoint remains separate.

## Proposed

These names are for the client scaffold. The server does not implement them. Do not call them.

| Method | Path | Screen | Why it is missing |
|---|---|---|---|



| POST | `/api/v1/me/wallet/top-ups` | Add funds | Payment provider is not chosen. No manual credit |
| POST | `/api/v1/me/withdrawals` | Withdraw | Withdrawal request, bank snapshot and the USD 10,000 owner threshold are open |
| GET | `/api/v1/me/withdrawals/:id` | Withdraw | No withdrawal status read |
| GET | `/api/v1/me/notifications` | Profile | Inbox and read status are open |
| GET | `/api/v1/me/bank-accounts` | Withdraw | Bank account CRUD is open |
| POST | `/api/v1/me/consents` | Register | Legal consent acceptance is open |
| GET | `/api/v1/me/equity` | Equity | No equity-investor flag or capital read |
| GET | `/api/v1/me/equity/treasury` | Treasury profit | Shareholder share and reserve rules are not signed off. Production gates stay closed |

Login, refresh, logout and OTP are the OIDC provider's job, not extra Shehnat routes, until a provider is selected.

The same list is `lib/api/endpoints.dart`.
