# SHEHNAT Deal Broker — 11-wallet: Wallet and withdrawals

Status: 0/7 accepted at branch creation. Base: a925bd20eb8a1facbf4803882fff325f503047d1 (feat/deal-broker-app). This is a parallel work package, not a second master backlog. [Canonical tracker](../../TASKS.md).

## Assigned tasks (implementation order)

- [ ] DBR-086 — Wallet balance and held balance
- [ ] DBR-087 — Wallet transaction history
- [ ] DBR-088 — Wallet top-up
- [ ] DBR-089 — Bank account management
- [ ] DBR-090 — Withdrawal request
- [ ] DBR-091 — Withdrawal approval and payout tracking
- [ ] DBR-092 — Wallet statements

## Dependencies and ownership

Depends on auth and verified bank/payment contracts; provider approval and exact reconciliation required.

Own the feature module or test scope for this workstream under the Deal Broker app. Coordinate shared app/router/config/API changes through the integration branch; do not overwrite other workstreams. Begin independent work against stable contracts and synthetic fixtures; do not bypass dependencies for actual integration or acceptance. Base predates current main: synchronize with main via the integration branch and reverify CI before merging; do not merge directly into main.

## Applicable legacy requirements (cross-reference only)

- **DB-032 — Wallet and statement** → DBR-086–087,092. (P1; 31 Dec). Shared dual-role wallet, balance/holds, paginated history and filters.
- **DB-033 — Top-up** → DBR-088. (P1; 31 Dec). Verified gateway and server-confirmed credit, pending/failure/reconciliation; provider approval prerequisite; no fake credit.
- **DB-034 — Bank destinations** → DBR-089. (P1; 31 Dec). Verified beneficiary and destination selection, masking, ownership and blocked-country checks; confirm contract.
- **DB-035 — Withdrawals** → DBR-090–091. (P1; 31 Dec). Request, history, holds, approvals, payout status, failed/uncertain recovery; provider and authorization required.

## Completion evidence

For each ID record PR/commit, CI runs, applicable unit/widget/API tests, negative authorization and error/retry cases; record unresolved backend, policy, signing and staging/device UAT separately. Preserve server-authoritative amounts and permissions, integer minor units, private evidence and idempotency where relevant. No production financial activation, live migration or deployment without authorization. Update only this checklist for assigned IDs; integration owner reconciles the canonical tracker upon accepted merge.

## Implementation checkpoint

DBR-086/087/090/091/092 partial: server wallet/hold balances, exact signed cents, paginated filtered posted transactions, verified-destination withdrawal contract, durable actor/party intent interface and same-key retry, masked withdrawal history and hold/approval tracking, shared-design wallet and online statement screens. Regression tests authored. DBR-088/089 blocked: no broker top-up/payment gateway or verified bank-account management API. No fake credit, account provisioning or external payout action.

Remaining: verified bank selector and withdrawal form, concrete encrypted atomic intent store, dedicated withdrawal gate/read model, withdrawal pagination UI, official statement export/date filters, provider payout and top-up integration, BLoC/router/session integration, localization, compile/CI/staging. No acceptance boxes changed. No PR/merge or financial gate changes.
