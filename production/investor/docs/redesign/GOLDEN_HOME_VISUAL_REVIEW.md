# Golden Home transformation — owner visual review

Date: 25 December 2026. Status: DESIGN PROPOSAL ONLY; owner visual approval pending.
Scope: Investor Home (DASH-01); no production Flutter, shared package, business contract, database, CI, staging or release changes in this checkpoint.

## Reconciliation

- Source baseline: manual-test `c15cbec5cda9bfc0398b908d0758259b6c39a0ce`.
- PR #212 was merged into manual-test at `5507e745161a925b7d2e7ae4c0e2319f584b3e6d` (head `d4691764d7522e5657256b028f1fef5fda0ad57b`); manual-test is five commits ahead and contains #217/#227 combined ID-expiry work. Do not reopen or rewrite #212. #220 main sync remains open; #226 targets the prior #212 branch. Recheck overlap and sync before any implementation.
- #212 task register reports 94 tasks / 118 historical IDs, 65 implemented, 11 verified in named scope, 14 in progress, 4 pending, 0 owner-accepted. Do not alter counts or claim any new completion or CI evidence. Component catalogue acceptance was limited to the then-current candidate, not subsequent visual changes.
- Read AGENTS.md, CI_POLICY_V2.md, LIGHT_THEME_SCREEN_SPEC.md, ARTWORK_MANIFEST.md, COMPONENT_INVENTORY.md, TASK_REGISTER.md and current source. The approval contract explicitly retains deal amount and quantity on overview/card per product requirement; do not hide those facts in detail-only screens.
- Current Home composition: `lib/participation/home_page.dart`: current session and FinancialScope fence, scoped refresh, greeting, wallet, conditional Demo invitation, next-action notices, holdings partial/complete reads with refund/active progress, horizontal first-three opportunity previews with width capped at 272, full exploration route, posted outcome fallback and activity.
- `home_wallet_overview.dart`: authoritative exactly formatted wallet/active/posted amounts, privacy scope, conditional withdrawal and funding commands, restrictions, withdrawal/compliance holds, failure/loading and partial/unavailable conditions. Preserve them.
- `opportunity_card.dart` widget part: complete trade terms, share, category, countries, amount, quantities, risk, authoritative allocation status, shareholder/waiver terms and detail route. Preserve all terms, even when card grows for text scaling. Keep full Explore card unchanged.
- `AccountActivityPanel`: existing event data has kind, date and optional amount; cannot invent notification message content. Preserve three authentic rows and per-event routes; add no fabricated subjects or unapproved backend queries.
- `AdaptiveInvestorShell`: five destinations, original ShehnatArt, responsive rail, keyboard/label-fit logic; do not globally redesign other routes. Preserve existing expanded labels, focus, safe areas and accessibility.

## Design proposal (private visual previews supplied to owner)

Mobile: persistent Demo Mode strip and single greeting; compact signature wallet with existing artwork, privacy, separate financial fields and existing three actions. Compact empty holdings summary; View all holdings on same header line. Opportunity section header includes existing Explore navigation; one fully readable card (~88% of content width at standard phone scale), intentional next preview and responsive snapping. 3 aligned metrics: clearly labelled investor profit share (not ROI), minimum contribution, planned duration and the after-full-funding qualification. Compact secondary trade facts remain visible: category, exact deal amount (total planned trade cost), quantity/unit. Funding status and progress, visible capital risk and explicit details affordance. Posted settlements link and compact, timestamped recent event rows. Retain bottom nav art and labels.

Desktop alternative: adaptive rail, wallet at left, holdings and recent activity at right, a responsive opportunity grid below. Keep reading/focus order predictable; use shared components, not a parallel UI system. Dynamic content and restrictions may expand layout. Mobile/desktop mockups are static design candidates, not running Flutter/screenshots or proven acceptance. Values are synthetic demo examples. No asset replacement proposed.

Use repository palette/tokens (#F7F8F5, #FFFFFF, #043B2B, #06503A, #BD9E41, #202923, #58655D, #E7EDE8, #DCE3DD), Manrope/Inter and original ShehnatArt vector geometry. Original ship and wallet WEBP checked against manifest hashes. Keep full lockup unchanged; existing compact product title retained per spec. No artificial gradients, nonessential badges or investment-promotion animation.

## G01–G12 implementation queue (only after explicit owner approval)

| Step | Proposed ownership / implementation surface | Acceptance |
| --- | --- | --- |
| G01, G07, G08 | existing ShehnatTokens/Space/Radius, investor theme; use local composition with no incompatible shared changes | 4/8-point groups, consistent accessible roles, 16 gutter, 20 panel, exact cent numbers, 320+ and 200% text reflow |
| G02 | HomeGreeting, home title and HomeNotificationBell; home-specific header only | one greeting from verified current account; persistent Demo identification; refresh/inbox remain accessible |
| G03 | HomeWalletOverview, ShehnatMetricGroup, existing hero art | compact hierarchy and original actions, all gates, privacy, holds, loading/error and partial reads preserved |
| G04 | extract one Home-only holdings summary widget if warranted; use InvestorCompactPanel and ShehnatMetricGroup | empty, partial, populated, live previews, gross/refund/hidden/not loaded states preserved |
| G05 | compact Home opportunity composition in own Dart file; OpportunityCardSurface, OpportunityJourney, ShehnatFundingProgress reused; preserve noncompact Explore code | all disclosures including shareholder/waiver qualifiers, exact amount/quantity, share semantics, funding qualification and status; no unsupported calculation |
| G06 | Home-only responsive carousel wrapper, adaptive wide grid | indexed first-three leases maintained, stable keys, keyboard, touch, scroll snapping, no clipping at large text; equal row alignment where feasible |
| G09 | reuse InvestorHeroArt, InvestorDecorativeMotion, ShehnatIllustration | actual assets unchanged; art shrinks/reflows instead of shrinking financial amounts |
| G10 | compact presentation of AccountActivityPanel, preserve domain and routes | authoritative event copy/time, amount privacy, failure/empty, event routes; no invented labels or deduplication |
| G11 | existing AdaptiveInvestorShell; inspect only and coordinate any shared change explicitly | all five destinations, accessible labels, existing label-fit, keyboard rail/RTL, safe areas |
| G12 | existing feedback and motion wrappers | focus, skeleton, retry, no false success or duplicate commands; reduced-motion; no new performance target |

## Implementation and acceptance gate

1. Owner reviews visual candidate and any proposed label/placement changes. No design acceptance or implementation implied by this document.
2. Before production edits, re-resolve latest manual-test and overlap (#220 and related open branches), check CI policy and owner instructions. Use this isolated draft branch or a fresh reconciled branch if needed; no merge or deployment.
3. Implement Home-only components in dependency order, one shareable Dart widget class per file, preserving Clean Architecture, flutter_bloc, go_router, dependencies and localisation; preserve all 94 tasks, 118 historical IDs, 71 logical screens, 134 historic findings and KEEP gates.
4. Cover normal/demo, empty/populated/current session/partial/unavailable/error/loading, huge values, privacy, blocked financial actions, holds, next action, Demo invitation, shareholder/waiver and funding states, long names and translations. Existing Arabic/RTL behavior regression coverage; do not expand the separately deferred Phase 2 Arabic/performance scope without owner decision.
5. Existing tests: home_presentation_test.dart, redesign_batch_c_home_states_test.dart, deal_amount_test.dart, discovery_widget_test.dart, shipment_quantities_test.dart, account_activity_test.dart, investor_navigation_test.dart, navigation_label_fit_test.dart, investor_theme_contrast_test.dart, responsive_accessibility_test.dart, shareable_widget_architecture_test.dart. Extend fixtures not duplicative tests. Preserve required CI; follow authorised discretionary validation cadence without skip CI or treating skipped evidence as pass.
6. Capture actual Flutter before/after at 320/390/430 phone, tablet and 1280 desktop plus large text; review light and existing Mint, real/native devices and keyboard/assistive tech as applicable. Record exact-head tests, artifacts, remaining gaps and owner approval. No financial or backend behavior changes.

Design references: [Figma](https://www.figma.com/resource-library/ui-design-principles/), [Apple HIG](https://developer.apple.com/design/human-interface-guidelines/design-principles), [Dribbble](https://dribbble.com/resources/education/ui-design-principles). Apply hierarchy, grouping, progressive disclosure, clarity, responsibility, familiarity, agency, accessibility and feedback.

No merge, deployment, live migration, staging write, CI bypass or financial activation. No Flutter or device tests executed for this design-only proposal.