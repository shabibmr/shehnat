# Component and screen contracts

Reuse [production components](../../../production/packages/shehnat_ui/lib/src/components.dart). This is a visual-only handoff; preserve all authorization, review receipts, command locks, validation, idempotency and recovery.

| Component | Implementation basis | Treatment and states |
|---|---|---|
| Logo | ShehnatLogo | Original PNG >=160px, no effects |
| Button | ShehnatButton | Emerald primary, outlined secondary, ghost, red danger; signature variant exceptional only; focus/pressed/loading/disabled, 48px height, 8px radius |
| Input | ShehnatTextField | Persistent label, strong border, focus/error/helper/read-only/disabled; named password visibility control |
| Status | ShehnatStatusChip | Canonical label plus icon and outline, 8px radius; warning label in ink |
| KPI | ShehnatKpiCard | Currency, source, as-of date; 36px tabular number, 12px card, 24px padding; deep-emerald signature wallet |
| Money row | ShehnatMoneyRow | Source/date, signed deductions, stronger net separator; stack narrow or large text |
| Panel | ShehnatPanel | 20px radius, 24px padding, flat |
| Shipment | ShehnatShipmentCard | Reference, commodity, route, canonical status, target, participation, as-of; approved photo optional |
| Timeline | ShehnatTimeline / ShehnatStepper | Done/current/upcoming with label, date and icon; no implied completion |
| Feedback | ShehnatCallout / ShehnatEmptyState | Distinguish error, pending, restricted, empty and loading; meaningful action |
| Documents | ShehnatDataTable / ShehnatDocHeader / ShehnatSignatureBlock | Aligned figures, period, source, responsive fallback |
| Navigation | AdaptiveInvestorShell | Home, Shipments, Portfolio, Wallet, Profile; outlined icons, selected sage indicator; respect text scale |
| Quick actions | Proposed composition of existing routes | Add funds, Withdraw, Shipments, Portfolio; no new permissions |
| Funding progress | Proposed composition of existing server reads | Accessible label, percent and exact target/funded/remaining amounts |

## Screen patterns

Welcome: original logo, neutral message, approved authentication methods, recovery and policies. Home: greeting, available wallet and separate holds, quick actions, portfolio summary, active shipments and posted settlement activity. Shipments: commodity, route, funding, terms, documents, milestones, review-first participation. Portfolio: separate gross contributions, refunds, net contributed, realised results and neutral expected amounts. Wallet: available, held, committed, escrow and settled clearly distinguished; dated journal rows. Profile: identity, KYC, bank accounts, legal documents and support. All controls are server-authorized in production; gallery controls are inert examples.

## Financial rules

Never display expected returns as realised, gross proceeds as profit, or held funds as spendable. Use currency, date and source. Sign deductions and label gains/losses. Never rely on color alone. Confirm irreversible commands and display actual references only after verified execution. No new guaranteed-return or certification claims. All examples synthetic. Financial gates remain unchanged.
