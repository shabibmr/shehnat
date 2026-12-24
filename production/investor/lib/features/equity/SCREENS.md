# Equity screens and who may see them

Every screen is read only (POL-11, POL-18). Any other person is sent to `/profile`.

| Screen | Path | Server endpoint | Shows |
|---|---|---|---|
| EQ-01 Overview | `/profile/equity` | `GET /api/v1/me/equity` | Recorded capital balance, posted distributions, what is not available |
| EQ-04 Capital | `/profile/equity/capital` | `GET /api/v1/me/equity/capital` | Recorded balance and every signed entry |
| EQ-07 Distributions | `/profile/equity/treasury` | `GET /api/v1/me/equity/treasury` | The person's own posted distributions |

**Who:** the server decides with `investor_equity_eligible` (migrations 072 and 059):
an active customer account and party, KYC approved, an active investor or manager
role, an active `shareholder` role, and no suspension, listing, investment or wallet
restriction. Anyone else gets 403 `equity_forbidden`. The app mirrors the result with
`AccessState.canAccessEquity`, using `equity_eligible` from `GET /api/v1/me/party`;
the server still checks each request.

**No screen or data in the app:** EQ-02, 03, 05, 06, 08, 10, 11. The overview says so
in words and shows no estimated value. EQ-09 and EQ-12 have no screen of their own;
posted distributions are on EQ-07.
