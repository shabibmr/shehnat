# Batch 11 — isolated demo reconciliation

The product requirement is a demo entry inside the Investor app. The implementation that exists is this separate web package. The owner decision recorded on 2026-12-16 keeps a staff-issued demo inside the production app for Phase 2 and removes this package in that later sequence. This change does not add that entry, issue a demo account, or delete the package. Issuance, an approved expiry, native builds, and a hosted origin stay open.

Simulated registration, KYC, a sample payout account, deposits, participation, shipment milestones, settlement, withdrawals, a fixed equity distribution, a sample notice, and a session statement run only in memory. There is no API client, Firebase, credential, ledger write, or network call. Settlement returns the unsettled practice amount. Profit and loss stay zero. The copy says it is not a ledger posting. The distribution is excluded from the wallet closing. Reset, end, expiry, and a browser refresh discard the session. The 30-minute lifetime is an engineering default, not an approved retention policy.

`demoScreenParity` names the 19 production screens that exist and the demo surface that stands in for each one. It does not open the production app or reproduce production behavior. Google sign-in, document upload, and a live ledger stay absent on purpose.

Do not publish this package.
