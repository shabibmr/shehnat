Shehnat is a modern fintech brand for halal trade and investment participation: the investor app, the trade participation platform and corporate communications. Build it as a clear financial workspace, never as a promotional page. Do not present Shehnat as a speculative trading app or a crypto product.

## Content fundamentals

- Write in a voice that is clear, confident, transparent, respectful and evidence-led. Use short sentences, active voice and concrete labels. No hype, no urgency, no ambiguous financial promises.
- Write UI labels in sentence case, as the brand's own examples do.
- Prefer these terms: "Explore an opportunity", "Participation amount", "Funds committed", "Held in escrow", "Profit allocation", "Realised profit", "Settlement completed". Explain a specialist term the first time it appears.
- Never write "guaranteed returns", "risk-free", "double your money" or "instant profit". Never make an unqualified claim of Sharia compliance or certification. Do not imply a return is guaranteed unless the approved legal structure and disclosures say so.
- Investment terms, profit-sharing descriptions, risk statements, fees, escrow descriptions and certification claims need legal, compliance and Sharia adviser approval before publication. Design does not replace that review.
- Model all message copy on this: "Review the shipment details, participation terms and applicable fees before confirming. You can track funding, shipment milestones and settlement updates from your dashboard."
- Core message: "Participate with clarity. Track every step. Understand how funds move and how outcomes are calculated."

## Visual foundations

- Colour: set pages on `ivory` and cards on `white`. Use `emerald` for navigation, primary buttons and key brand moments, with `on-emerald` text. Use `gold` only as a restrained accent, never for body or small text on a light ground. Use `deep-emerald` for dark brand surfaces, with `on-deep-emerald` text.
- Text: `charcoal` for primary text, `muted` for secondary text on `white` or `ivory` only. Do not put `muted` text on `sage`.
- Status: `success`, `warning`, `danger` carry icon and border, and always sit beside a word. Never signal status by colour alone. Set `warning` labels in `charcoal`.
- Type: set page and section titles in `page-title` and `section-title` (Manrope). Set body, forms and all financial data in `body`, `body-sm` and `label` (Inter). Set KPIs in `kpi` with tabular figures. Set Arabic in `body-ar` (IBM Plex Sans Arabic).
- Spacing and shape: use the 8px grid (`space-1` to `space-6`). Controls take `radius-sm`, cards `radius-md`, large containers `radius-lg`. Every tappable target is at least `touch-target-min`. Prefer aligned edges, generous whitespace and clear grouping.
- Borders and depth: outline cards with 1px `border`. The brand defines no shadows; do not add any.
- Focus: draw a 2px solid `focus-ring` outline with a 2px offset on every focusable element.
- Motion: use 150 to 250ms transitions for navigation, confirmation and state changes. Never animate in a way that obscures a balance, a transaction status or a critical action.
- Imagery: use authentic trade, logistics, goods, ports, warehouses and people at work, in natural light with restrained editing. Avoid generic luxury imagery, stacks of cash, rockets, coins and speculative-market clichés.
- Dark mode is not defined. Do not invent dark values; validate them in the product first.

## Logo

- Place `assets/Logos/shehnat-logo-original.png` as supplied: the full lockup, transparent PNG, 1254 × 1254. It is the primary corporate signature.
- Keep clear space on all sides at least the height of the "S" in the wordmark. Never show the full lockup below 160px wide.
- Do not redraw, retype, stretch, crop, rotate or recolour it. No shadows, bevels, gradients or outlines. Do not recreate the wordmark in a substitute font. Do not place it on busy photography or low-contrast surfaces; check contrast before using it on a dark ground.
- No symbol-only file was supplied, so do not crop one out. Ask the logo designer for the symbol-only and vector (SVG/PDF) masters before app icons, avatars or large-format print.

## Iconography

- Use simple outline icons with one consistent stroke weight, drawn from familiar finance and logistics metaphors. Never mix filled, outlined, 3D and emoji styles in one interface.
- The brand supplied no icon set. The components draw a few minimal 1.75px outline glyphs inline; choose one outline icon family before the product needs more.

## Financial UX rules

- Always show currency and date context on an amount. `KpiCard` and `MoneyRow` take both.
- Keep wallet balance, funds committed, funds held in escrow, realised profit and pending settlements as separate, precisely labelled figures.
- Separate projected, accrued and realised profit. Show gross amount, fees, deductions and net amount where they apply, as `MoneyRow` lines.
- Say where a rate or calculation comes from (`source` on `MoneyRow`, `source` on `KpiCard`).
- Use only these states, via `StatusChip`: Draft, Pending, In Review, Approved, Funded, In Transit, Completed, Settled, Failed, Cancelled.
- Confirm every irreversible action and show a transaction reference afterwards. Use the `danger` `Button` for destructive confirmations.

## Components

Use `Button`, `StatusChip`, `KpiCard`, `MoneyRow`, `ShipmentCard`, `Timeline` and `EmptyState` from `window.Shehnat`; read each component's README for props. Screen patterns to build from them: Dashboard (portfolio summary, wallet breakdown, active participations, recent activity); Opportunity list (origin, destination, commodity, target amount, status, key terms); Shipment detail (timeline, documents, milestones, parties, financial breakdown); Wallet (available, committed, escrow, settled); Transaction history (date, reference, direction, status, downloadable detail); Investor statements (period, opening balance, movements, closing balance, profit allocation).

For Flutter, start from `assets/Flutter/shehnat_theme.dart` (Material 3). Keep tokens centralised, use semantic colour roles and never hardcode colours in widgets. Build reusable KPI cards, status chips, money rows, shipment cards, timelines and empty states.

## Investor app: sign-in and home

The sign-in screen (`production/investor/lib/screens/auth_pages.dart`) is built. The home screen is a proposal (`assets/Screens/home-proposal.png`, sample data), not built.

- Header: radial gradient from `emerald-bright` through `emerald` to `deep-emerald`, with white headings and `gold-light` accents.
- Content: on `ivory`, in `white` cards with a 1px `border` and a 20px radius.
- Actions and steps: round icon holders in `sage` (emerald icon) or `gold-tint` (`gold-ink` icon).
- Shipment progress: Fund, Ship, Earn.

The home proposal also shows a greeting, a notification bell, quick actions and a featured shipment with its funding percentage. The app's home screen has none of these today.

### Open differences from this system

| Difference | Where | Rule |
|---|---|---|
| Full lockup shown below 160px wide | Sign-in (104px tile), home proposal | Logo: needs a symbol-only master |
| Shadows on the logo tile and buttons | Sign-in | No shadows |
| Filled icons | Home proposal | Outline icons |
| Gold `#B39144` and sand surfaces instead of `#BD9E41` and ivory | `docs/design-system.md` (web spec, ADR 0005) | The two specifications disagree; not yet decided |

## Modern Light v2 candidate (manual-test)

See [the versioned modern design system](modern-v2/README.md) and [component gallery](modern-v2/preview.html). This additive candidate preserves the production Light palette and original logo; it does not replace this system until explicitly adopted.
