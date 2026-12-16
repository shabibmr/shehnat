# Investor information presentation — UI-01–UI-10

Baseline: manual-test e27e1a5acf23218d2e8287c20691a8737ac7b436. Scope is additive to Batch 12 and PR #188 (UX-01–UX-18), not a replacement. Preserve all original 71 logical screens, 18 parent tasks, 134 findings, backend residuals, authorization, exact amounts, review receipts, locks and release gates.

## Groups
| Group | Scope | Status |
|---|---|---|
| UI-01 | Typed display values, grouped metrics, details, financial rows, event/receipt presentation, layout modes, compatibility and tests | Candidate; exact-head CI and screenshots pending |
| UI-02 | Home and account-wide/loaded portfolio summaries | Pending |
| UI-03 | Shipments, detail, funding, participation review and outcome | Pending |
| UI-04 | Portfolio, investment details, posted settlements and historical versions | Pending |
| UI-05 | Wallet, statement, top-up, bank instructions, withdrawal and receipts | Pending |
| UI-06 | Equity, capital and Treasury distribution history | Pending |
| UI-07 | Profile, bank accounts, KYC and registration | Pending |
| UI-08 | Notifications, documents, account activity and support references | Pending |
| UI-09 | Welcome/login, shell, demo invitation/reset, parity | Pending |
| UI-10 | All screen/state screenshots, responsive/RTL/accessibility, exact-head engineering acceptance | Pending |

## Actual router inventory (21 routes; tabs/dialogs are not additional routes)
| Route | Widget | Group |
|---|---|---|
| /welcome | WelcomePage | UI-09 |
| /login | LoginPage | UI-09 |
| /register | RegisterPage | UI-07 |
| /kyc | KycPage | UI-07 |
| /kyc/status | KycStatusPage | UI-07 |
| /home | HomePage | UI-02 |
| /shipments | ShipmentsPage | UI-03 |
| /shipments/:id | ShipmentDetailPage | UI-03 |
| /shipments/:id/invest | InvestPage | UI-03 |
| /portfolio | PortfolioPage | UI-04 |
| /portfolio/:id | InvestmentDetailPage | UI-04 |
| /wallet | WalletPage | UI-05 |
| /wallet/add | AddFundsPage | UI-05 |
| /wallet/withdraw | WithdrawPage | UI-05 |
| /profile | ProfilePage | UI-07 |
| /profile/bank-accounts | BankAccountsPage | UI-07 |
| /profile/documents | DocumentInventoryPage | UI-08 |
| /profile/notifications | NotificationsPage | UI-08 |
| /profile/equity | EquityPage | UI-06 |
| /profile/equity/capital | EquityCapitalPage | UI-06 |
| /profile/equity/treasury | TreasuryProfitPage | UI-06 |

Also cover posted statement query, holding/version filters, wallet statements and journal details, activity panel, investment confirmation/recovery, payment/withdrawal history, legal review and registration validation, demo mode invitation/switch/reset, empty/loading/error/restricted/pending/stale states. Reconcile original 71 logical screens separately; route inventory is not proof of feature completeness.

## UI-01 contract
- Reuse Modern V2 tokens, typography, panel, KPI, money, status, timeline, artwork and material_ui; no new packages.
- Typed display values carry localized label/value and explicit numeric direction; no parsing, inferred currency/sign, arithmetic, synthetic date/status or permission.
- Legacy fact calls remain compatible; non-emphasis facts lose individual outlines; emphasized facts retain contrast treatment.
- Metric groups adapt to available space and large text, with no fixed-height or ellipsis of monetary information.
- Layout modes are opt-in; legacy max width remains 720; authentication 480, form 640, detailed form 800, detail 1000, dashboard/report 1440. Keep scroll and child identity.
- Later groups adopt components at their feature boundaries, preserving server scope, expected/realized distinction, source/date, exact sign and receipts. No destructive rewrite of PR #188.

## Evidence and acceptance
Baseline run 49780543571: analysis, widget tests, browser lock test, Web, Android and iOS passed; screenshot capture failed (mobile and desktop); prior evidence cannot accept this candidate. Flutter SDK unavailable in current local execution environment. New semantic component tests must pass on actual CI. Do not claim visual acceptance until candidate screenshots are generated, inspected and approved; do not overwrite approved goldens. Test 320/390/768/1440 widths, both themes, RTL, enlarged text, exact monetary strings, source/scope, focus/semantics and all states. No CI bypass, merge, deployment, staging writes or financial activation.
