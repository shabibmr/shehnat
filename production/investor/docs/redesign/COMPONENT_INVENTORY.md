# Investor reusable component inventory — PR #212

Audit baseline: `4c77f6a5fe839a81020af932af6257770e08dac5`. Full routed UI, not just PR diff: 52 selected Investor UI files and 8 shared package files. The 21 route definitions remain unchanged; all 71 logical screen IDs, the previous 88 tasks (now 94) and 118-IDs trace are still governed by the canonical task register and screen reconciliation.

## Source inventory — historical baseline
Each row lists its defining file and direct constructor invocation locations (filename and count) in the scanned Investor UI. This is a lexical static inventory, not a runtime instance count; constructors in the definition file are excluded once. Feature-specific widgets remain feature-owned. Paths relative to `production/`.

| Component | Definition | Direct usage in Investor UI (baseline) |
|---|---|---|
| `AccountActivityPanel` | `investor/lib/features/activity/presentation/account_activity_panel.dart` | `screens/investor_pages.dart (1)` |
| `AdaptiveInvestorShell` | `investor/lib/screens/shell.dart` | `screens/shell.dart (1)` |
| `AppShell` | `investor/lib/screens/shell.dart` | `router/app_router.dart (1)` |
| `AsyncBody` | `investor/lib/widgets/shared.dart` | No direct external call found; reconcile tests/intended use before removal |
| `BankHistoryPanel` | `investor/lib/features/withdrawal/presentation/bank_history_panel.dart` | `features/withdrawal/presentation/bank_accounts_page.dart (1)` |
| `CardQuantities` | `investor/lib/widgets/card_quantities.dart` | `participation/home_page.dart (2)`, `participation/portfolio_page.dart (1)`, `participation/shipments_page.dart (1)` |
| `DemoApp` | `investor/lib/demo/demo_app.dart` | No direct external call found; reconcile tests/intended use before removal |
| `DemoInvitationCard` | `investor/lib/widgets/trade_art.dart` | `participation/home_page.dart (1)` |
| `DemoRoot` | `investor/lib/demo/demo_app.dart` | No direct external call found; reconcile tests/intended use before removal |
| `DetailReadLease` | `investor/lib/participation/journey_page.dart` | `participation/home_page.dart (2)`, `router/app_router.dart (3)` |
| `EquityHistoryPanel` | `investor/lib/features/equity/presentation/equity_history_panel.dart` | `features/equity/presentation/equity_pages.dart (1)` |
| `FigureRow` | `investor/lib/widgets/shared.dart` | `widgets/shared.dart (1)` |
| `HoldingFilter` | `investor/lib/features/portfolio/presentation/holding_filter.dart` | `participation/portfolio_page.dart (1)` |
| `HomeNextAction` | `investor/lib/features/home/presentation/home_overview.dart` | `participation/home_page.dart (1)` |
| `HomeNotificationBell` | `investor/lib/features/home/presentation/home_overview.dart` | `participation/home_page.dart (1)` |
| `HomePostedOverview` | `investor/lib/features/home/presentation/home_overview.dart` | `participation/home_page.dart (1)` |
| `HomeWalletOverview` | `investor/lib/features/home/presentation/home_overview.dart` | `participation/home_page.dart (1)` |
| `InvestmentCalculator` | `investor/lib/features/participation/presentation/investment_calculator.dart` | `participation/shipment_detail_page.dart (1)` |
| `InvestorArtPanel` | `investor/lib/widgets/investor_art_panel.dart` | `features/activity/presentation/account_activity_panel.dart (1)`, `features/notifications/presentation/notifications_page.dart (1)`, `features/portfolio/presentation/posted_statement.dart (1)`, `features/profile/presentation/profile_details.dart (1)`, `features/top_up/presentation/top_up_page.dart (1)`, `features/wallet_statement/presentation/wallet_statement_view.dart (1)`, `features/withdrawal/presentation/withdrawal_page.dart (1)`, `participation/home_page.dart (1)`, `participation/invest_page.dart (1)`, `participation/investment_detail_page.dart (1)`, `widgets/investor_companion.dart (1)` |
| `InvestorCompactPanel` | `investor/lib/widgets/investor_art_panel.dart` | `features/documents/presentation/document_inventory_page.dart (2)`, `features/equity/presentation/equity_history_panel.dart (2)`, `features/equity/presentation/equity_pages.dart (1)`, `features/home/presentation/home_overview.dart (3)`, `features/kyc/presentation/kyc_page.dart (1)`, `features/notifications/presentation/notifications_page.dart (1)`, `features/participation/presentation/investment_calculator.dart (4)`, `features/portfolio/presentation/posted_statement.dart (1)`, `features/top_up/presentation/top_up_page.dart (1)`, `features/wallet_statement/presentation/statement_totals_panel.dart (1)`, `features/wallet_statement/presentation/wallet_statement_view.dart (2)`, `features/withdrawal/presentation/bank_accounts_page.dart (2)`, `features/withdrawal/presentation/bank_history_panel.dart (1)`, `features/withdrawal/presentation/withdrawal_page.dart (1)`, `participation/home_page.dart (1)`, `participation/journey_page.dart (1)`, `participation/shipment_detail_page.dart (3)`, `participation/shipments_page.dart (1)`, `screens/investor_pages.dart (4)` |
| `InvestorCompanionHeader` | `investor/lib/widgets/investor_companion.dart` | No direct external call found; reconcile tests/intended use before removal |
| `InvestorContent` | `investor/lib/widgets/investor_layout.dart` | `participation/journey_page.dart (1)`, `participation/shipment_detail_page.dart (1)`, `screens/scaffold_page.dart (1)` |
| `InvestorDisclosureList` | `investor/lib/widgets/investor_art_panel.dart` | No direct external call found; reconcile tests/intended use before removal |
| `InvestorHeroArt` | `investor/lib/widgets/investor_hero_art.dart` | `features/home/presentation/home_overview.dart (1)`, `participation/shipment_detail_page.dart (1)`, `widgets/opportunity_card.dart (1)` |
| `InvestorKycCard` | `investor/lib/widgets/kyc_required.dart` | `widgets/kyc_required.dart (1)` |
| `InvestorLedgerKpi` | `investor/lib/widgets/investor_financial.dart` | `participation/wallet_page.dart (1)` |
| `InvestorLedgerRow` | `investor/lib/widgets/investor_financial.dart` | `features/wallet_statement/presentation/wallet_statement_view.dart (1)`, `participation/wallet_page.dart (2)` |
| `InvestorLoading` | `investor/lib/widgets/investor_feedback.dart` | `features/documents/presentation/document_inventory_page.dart (1)`, `features/equity/presentation/equity_pages.dart (2)`, `features/kyc/presentation/kyc_page.dart (1)`, `features/kyc/presentation/kyc_review_comments.dart (2)`, `features/notifications/presentation/notifications_page.dart (1)`, `features/profile/presentation/profile_details.dart (1)`, `features/top_up/presentation/top_up_page.dart (2)`, `features/wallet_statement/presentation/wallet_statement_view.dart (3)`, `features/withdrawal/presentation/bank_accounts_page.dart (1)`, `features/withdrawal/presentation/bank_history_panel.dart (1)`, `features/withdrawal/presentation/withdrawal_page.dart (1)`, `participation/shipments_page.dart (2)`, `registration/legal_documents_view.dart (1)`, `screens/auth_pages.dart (2)`, `screens/investor_pages.dart (1)`, `widgets/investor_feedback.dart (2)` |
| `InvestorNotice` | `investor/lib/widgets/investor_feedback.dart` | `features/equity/presentation/equity_pages.dart (4)`, `features/home/presentation/home_overview.dart (2)`, `features/kyc/presentation/kyc_page.dart (2)`, `features/kyc/presentation/kyc_review_comments.dart (2)`, `features/notifications/presentation/notifications_page.dart (1)`, `features/top_up/presentation/top_up_page.dart (3)`, `features/wallet_statement/presentation/wallet_statement_view.dart (4)`, `features/withdrawal/presentation/bank_accounts_page.dart (5)`, `features/withdrawal/presentation/bank_history_panel.dart (2)`, `features/withdrawal/presentation/withdrawal_page.dart (1)`, `participation/invest_page.dart (1)`, `participation/shipments_page.dart (1)`, `registration/legal_documents_view.dart (1)`, `screens/investor_pages.dart (2)`, `widgets/investor_feedback.dart (2)` |
| `InvestorReadView` | `investor/lib/widgets/investor_feedback.dart` | `features/activity/presentation/account_activity_panel.dart (1)`, `features/home/presentation/home_overview.dart (4)`, `participation/home_page.dart (3)`, `participation/invest_page.dart (2)`, `participation/investment_detail_page.dart (2)`, `participation/journey_page.dart (1)`, `participation/portfolio_page.dart (3)`, `participation/shipment_detail_page.dart (4)`, `participation/wallet_page.dart (1)`, `widgets/opportunity_card.dart (1)` |
| `JourneyPage` | `investor/lib/participation/journey_page.dart` | `participation/home_page.dart (1)`, `participation/invest_page.dart (2)`, `participation/investment_detail_page.dart (1)`, `participation/portfolio_page.dart (1)`, `participation/shipments_page.dart (1)`, `participation/wallet_page.dart (1)` |
| `KycRequired` | `investor/lib/widgets/kyc_required.dart` | `features/home/presentation/home_overview.dart (1)`, `features/wallet_statement/presentation/wallet_statement_view.dart (2)`, `participation/shipments_page.dart (1)`, `widgets/investor_feedback.dart (1)` |
| `KycReviewComments` | `investor/lib/features/kyc/presentation/kyc_review_comments.dart` | `features/kyc/presentation/kyc_page.dart (1)` |
| `LegalDocumentsView` | `investor/lib/registration/legal_documents_view.dart` | No direct external call found; reconcile tests/intended use before removal |
| `ListingRow` | `investor/lib/widgets/shared.dart` | No direct external call found; reconcile tests/intended use before removal |
| `LoginSvgLogo` | `investor/lib/widgets/login_svg_logo.dart` | `screens/auth_pages.dart (1)` |
| `MoneyText` | `investor/lib/widgets/shared.dart` | `widgets/shared.dart (2)` |
| `OpportunityCard` | `investor/lib/widgets/opportunity_card.dart` | `participation/home_page.dart (1)`, `participation/shipments_page.dart (1)` |
| `PortfolioOverview` | `investor/lib/features/portfolio/presentation/portfolio_overview.dart` | `participation/portfolio_page.dart (1)` |
| `PostedSettlementView` | `investor/lib/features/portfolio/presentation/posted_statement.dart` | `features/home/presentation/home_overview.dart (1)`, `participation/portfolio_page.dart (1)` |
| `ProfileDetails` | `investor/lib/features/profile/presentation/profile_details.dart` | `screens/investor_pages.dart (1)` |
| `QuantityLines` | `investor/lib/participation/journey_page.dart` | `participation/invest_page.dart (1)` |
| `RecentWalletActivityView` | `investor/lib/features/wallet_statement/presentation/wallet_statement_view.dart` | `screens/investor_pages.dart (1)` |
| `RecordedNoticeCard` | `investor/lib/features/notifications/presentation/notifications_page.dart` | `features/notifications/presentation/notifications_page.dart (1)` |
| `ScaffoldPage` | `investor/lib/screens/scaffold_page.dart` | `features/documents/presentation/document_inventory_page.dart (2)`, `features/equity/presentation/equity_pages.dart (6)`, `features/kyc/presentation/kyc_page.dart (1)`, `features/notifications/presentation/notifications_page.dart (2)`, `features/top_up/presentation/top_up_page.dart (2)`, `features/withdrawal/presentation/bank_accounts_page.dart (2)`, `features/withdrawal/presentation/withdrawal_page.dart (2)`, `screens/auth_pages.dart (1)`, `screens/investor_pages.dart (2)` |
| `SceneArt` | `investor/lib/widgets/scene_art.dart` | No direct external call found; reconcile tests/intended use before removal |
| `ScreenButton` | `investor/lib/screens/scaffold_page.dart` | `features/documents/presentation/document_inventory_page.dart (2)`, `features/equity/presentation/equity_pages.dart (7)`, `features/kyc/presentation/kyc_page.dart (7)`, `features/notifications/presentation/notifications_page.dart (2)`, `features/profile/presentation/profile_details.dart (2)`, `features/top_up/presentation/top_up_page.dart (6)`, `features/withdrawal/presentation/bank_accounts_page.dart (5)`, `features/withdrawal/presentation/bank_history_panel.dart (3)`, `features/withdrawal/presentation/withdrawal_page.dart (8)`, `screens/auth_pages.dart (9)`, `screens/investor_pages.dart (12)` |
| `ShareholderTerms` | `investor/lib/participation/journey_page.dart` | `participation/invest_page.dart (1)`, `participation/shipment_detail_page.dart (1)` |
| `ShehnatButton` | `packages/shehnat_ui/lib/src/components.dart` | `features/home/presentation/home_overview.dart (2)`, `features/portfolio/presentation/posted_statement.dart (2)`, `features/wallet_statement/presentation/wallet_statement_view.dart (6)`, `participation/home_page.dart (1)`, `participation/invest_page.dart (4)`, `participation/investment_detail_page.dart (1)`, `participation/portfolio_page.dart (2)`, `participation/shipment_detail_page.dart (1)`, `participation/shipments_page.dart (2)`, `participation/wallet_page.dart (2)`, `screens/scaffold_page.dart (1)`, `widgets/investor_companion.dart (1)`, `widgets/investor_feedback.dart (2)`, `widgets/kyc_required.dart (1)`, `widgets/opportunity_card.dart (1)` |
| `ShehnatCallout` | `packages/shehnat_ui/lib/src/components.dart` | `features/documents/presentation/document_inventory_page.dart (1)`, `features/kyc/presentation/kyc_page.dart (1)`, `features/participation/presentation/investment_calculator.dart (1)`, `features/portfolio/presentation/posted_statement.dart (1)`, `features/top_up/presentation/top_up_page.dart (3)`, `features/wallet_statement/presentation/wallet_statement_view.dart (3)`, `features/withdrawal/presentation/withdrawal_page.dart (5)`, `participation/invest_page.dart (10)`, `participation/investment_detail_page.dart (2)`, `participation/shipment_detail_page.dart (2)`, `participation/shipments_page.dart (1)`, `participation/wallet_page.dart (1)`, `screens/auth_pages.dart (2)`, `widgets/investor_feedback.dart (1)`, `widgets/shared.dart (1)` |
| `ShehnatDataGrid` | `packages/shehnat_ui/lib/src/information.dart` | `features/withdrawal/presentation/withdrawal_page.dart (1)` |
| `ShehnatDataTable` | `packages/shehnat_ui/lib/src/components.dart` | No direct external call found; reconcile tests/intended use before removal |
| `ShehnatDetailSection` | `packages/shehnat_ui/lib/src/semantic_information.dart` | `features/kyc/presentation/kyc_page.dart (1)`, `features/profile/presentation/profile_details.dart (1)` |
| `ShehnatDisplayValue` | `packages/shehnat_ui/lib/src/semantic_information.dart` | `features/documents/presentation/document_inventory_page.dart (1)`, `features/equity/presentation/equity_history_panel.dart (2)`, `features/equity/presentation/equity_pages.dart (3)`, `features/home/presentation/home_overview.dart (9)`, `features/kyc/presentation/kyc_page.dart (1)`, `features/kyc/presentation/verification_stepper.dart (1)`, `features/notifications/presentation/notifications_page.dart (3)`, `features/portfolio/presentation/portfolio_overview.dart (6)`, `features/portfolio/presentation/posted_statement.dart (7)`, `features/profile/presentation/profile_details.dart (1)`, `features/top_up/presentation/top_up_page.dart (5)`, `features/wallet_statement/presentation/statement_totals_panel.dart (1)`, `features/wallet_statement/presentation/wallet_statement_view.dart (1)`, `features/withdrawal/presentation/bank_accounts_page.dart (3)`, `features/withdrawal/presentation/bank_history_panel.dart (4)`, `features/withdrawal/presentation/withdrawal_page.dart (3)`, `participation/home_page.dart (3)`, `participation/invest_page.dart (6)`, `participation/investment_detail_page.dart (6)`, `participation/journey_page.dart (5)`, `participation/portfolio_page.dart (4)`, `participation/shipment_detail_page.dart (9)` |
| `ShehnatDocHeader` | `packages/shehnat_ui/lib/src/components.dart` | No direct external call found; reconcile tests/intended use before removal |
| `ShehnatEmptyState` | `packages/shehnat_ui/lib/src/components.dart` | `features/activity/presentation/account_activity_panel.dart (1)`, `features/documents/presentation/document_inventory_page.dart (1)`, `features/equity/presentation/equity_pages.dart (3)`, `features/notifications/presentation/notifications_page.dart (1)`, `features/portfolio/presentation/holding_filter.dart (1)`, `features/portfolio/presentation/posted_statement.dart (1)`, `features/top_up/presentation/top_up_page.dart (1)`, `features/wallet_statement/presentation/wallet_statement_view.dart (2)`, `features/withdrawal/presentation/bank_accounts_page.dart (1)`, `features/withdrawal/presentation/withdrawal_page.dart (1)`, `participation/home_page.dart (1)`, `participation/investment_detail_page.dart (1)`, `participation/portfolio_page.dart (1)`, `participation/shipments_page.dart (1)`, `screens/investor_pages.dart (1)`, `widgets/shared.dart (1)` |
| `ShehnatFact` | `packages/shehnat_ui/lib/src/information.dart` | `features/withdrawal/presentation/withdrawal_page.dart (2)` |
| `ShehnatFinancialBreakdown` | `packages/shehnat_ui/lib/src/semantic_information.dart` | No direct external call found; reconcile tests/intended use before removal |
| `ShehnatFitText` | `packages/shehnat_ui/lib/src/fit_text.dart` | `features/home/presentation/home_overview.dart (6)`, `widgets/investor_art_panel.dart (2)`, `widgets/kyc_required.dart (1)`, `widgets/opportunity_card.dart (5)` |
| `ShehnatFundingProgress` | `packages/shehnat_ui/lib/src/components.dart` | `participation/shipment_detail_page.dart (1)`, `widgets/opportunity_card.dart (1)` |
| `ShehnatHeading` | `packages/shehnat_ui/lib/src/components.dart` | `features/portfolio/presentation/posted_statement.dart (1)`, `participation/invest_page.dart (1)` |
| `ShehnatIllustration` | `packages/shehnat_ui/lib/src/illustrations.dart` | `participation/journey_page.dart (1)`, `screens/auth_pages.dart (2)`, `screens/scaffold_page.dart (1)`, `screens/shell.dart (4)`, `widgets/investor_art_panel.dart (1)` |
| `ShehnatKpiCard` | `packages/shehnat_ui/lib/src/components.dart` | `widgets/investor_financial.dart (1)` |
| `ShehnatLogo` | `packages/shehnat_ui/lib/src/components.dart` | `screens/auth_pages.dart (1)` |
| `ShehnatMetricGroup` | `packages/shehnat_ui/lib/src/semantic_information.dart` | `features/documents/presentation/document_inventory_page.dart (1)`, `features/home/presentation/home_overview.dart (3)`, `features/kyc/presentation/verification_stepper.dart (1)`, `features/notifications/presentation/notifications_page.dart (1)`, `features/portfolio/presentation/portfolio_overview.dart (1)`, `features/portfolio/presentation/posted_statement.dart (4)`, `features/top_up/presentation/top_up_page.dart (1)`, `features/wallet_statement/presentation/statement_totals_panel.dart (1)`, `features/wallet_statement/presentation/wallet_statement_view.dart (1)`, `features/withdrawal/presentation/bank_accounts_page.dart (1)`, `features/withdrawal/presentation/bank_history_panel.dart (1)`, `features/withdrawal/presentation/withdrawal_page.dart (2)`, `participation/home_page.dart (1)`, `participation/invest_page.dart (3)`, `participation/investment_detail_page.dart (1)`, `participation/journey_page.dart (1)`, `participation/portfolio_page.dart (2)`, `participation/shipment_detail_page.dart (7)` |
| `ShehnatMoneyRow` | `packages/shehnat_ui/lib/src/components.dart` | `widgets/investor_financial.dart (1)` |
| `ShehnatPanel` | `packages/shehnat_ui/lib/src/components.dart` | `features/home/presentation/home_overview.dart (1)`, `features/kyc/presentation/kyc_review_comments.dart (1)`, `features/kyc/presentation/verification_stepper.dart (1)`, `features/portfolio/presentation/portfolio_overview.dart (1)`, `participation/invest_page.dart (1)`, `participation/investment_detail_page.dart (3)`, `participation/portfolio_page.dart (1)`, `participation/wallet_page.dart (1)`, `registration/legal_documents_view.dart (1)`, `screens/auth_pages.dart (1)` |
| `ShehnatPersonalHeader` | `investor/lib/widgets/investor_companion.dart` | `widgets/investor_companion.dart (1)` |
| `ShehnatQuickAction` | `packages/shehnat_ui/lib/src/components.dart` | No direct external call found; reconcile tests/intended use before removal |
| `ShehnatReceiptCard` | `packages/shehnat_ui/lib/src/semantic_information.dart` | `features/top_up/presentation/top_up_page.dart (2)`, `participation/invest_page.dart (1)` |
| `ShehnatSectionHeader` | `packages/shehnat_ui/lib/src/semantic_information.dart` | `features/activity/presentation/account_activity_panel.dart (1)`, `features/documents/presentation/document_inventory_page.dart (1)`, `features/equity/presentation/equity_pages.dart (1)`, `features/kyc/presentation/kyc_page.dart (2)`, `features/kyc/presentation/kyc_review_comments.dart (1)`, `features/portfolio/presentation/holding_filter.dart (2)`, `features/profile/presentation/profile_details.dart (1)`, `features/top_up/presentation/top_up_page.dart (1)`, `features/wallet_statement/presentation/wallet_statement_view.dart (1)`, `features/withdrawal/presentation/bank_accounts_page.dart (1)`, `features/withdrawal/presentation/bank_history_panel.dart (1)`, `features/withdrawal/presentation/withdrawal_page.dart (2)`, `participation/home_page.dart (1)`, `participation/investment_detail_page.dart (1)`, `participation/shipment_detail_page.dart (1)`, `participation/wallet_page.dart (1)`, `registration/legal_documents_view.dart (1)`, `screens/auth_pages.dart (2)` |
| `ShehnatShipmentCard` | `packages/shehnat_ui/lib/src/components.dart` | No direct external call found; reconcile tests/intended use before removal |
| `ShehnatSignatureBlock` | `packages/shehnat_ui/lib/src/components.dart` | No direct external call found; reconcile tests/intended use before removal |
| `ShehnatStatusChip` | `packages/shehnat_ui/lib/src/components.dart` | `participation/invest_page.dart (1)` |
| `ShehnatStepper` | `packages/shehnat_ui/lib/src/components.dart` | No direct external call found; reconcile tests/intended use before removal |
| `ShehnatSummaryCard` | `packages/shehnat_ui/lib/src/semantic_information.dart` | `features/equity/presentation/equity_history_panel.dart (1)`, `features/equity/presentation/equity_pages.dart (2)`, `features/portfolio/presentation/portfolio_overview.dart (1)`, `features/wallet_statement/presentation/statement_totals_panel.dart (1)`, `features/withdrawal/presentation/withdrawal_page.dart (1)`, `participation/investment_detail_page.dart (1)` |
| `ShehnatTextField` | `packages/shehnat_ui/lib/src/components.dart` | `participation/invest_page.dart (1)` |
| `ShehnatTimeline` | `packages/shehnat_ui/lib/src/components.dart` | No direct external call found; reconcile tests/intended use before removal |
| `ShehnatTransactionTile` | `packages/shehnat_ui/lib/src/semantic_information.dart` | `features/activity/presentation/account_activity_panel.dart (1)`, `features/equity/presentation/equity_history_panel.dart (1)`, `features/equity/presentation/equity_pages.dart (1)`, `features/top_up/presentation/top_up_page.dart (1)`, `features/withdrawal/presentation/withdrawal_page.dart (1)`, `participation/investment_detail_page.dart (1)` |
| `ShipmentCollectionView` | `investor/lib/participation/journey_page.dart` | `participation/investment_detail_page.dart (1)`, `participation/shipment_detail_page.dart (1)` |
| `ShipmentMilestoneTimeline` | `investor/lib/participation/shipment_timeline.dart` | `participation/investment_detail_page.dart (1)`, `participation/shipment_detail_page.dart (1)` |
| `ShipmentQuantitiesPanel` | `investor/lib/participation/journey_page.dart` | `participation/investment_detail_page.dart (1)`, `participation/shipment_detail_page.dart (1)` |
| `StatementTotalsPanel` | `investor/lib/features/wallet_statement/presentation/statement_totals_panel.dart` | `features/wallet_statement/presentation/wallet_statement_view.dart (1)` |
| `StatusLine` | `investor/lib/widgets/shared.dart` | `screens/investor_pages.dart (3)` |
| `TransactionRow` | `investor/lib/widgets/shared.dart` | No direct external call found; reconcile tests/intended use before removal |
| `VerificationStepper` | `investor/lib/features/kyc/presentation/verification_stepper.dart` | `features/kyc/presentation/kyc_page.dart (1)` |
| `WalletStatementView` | `investor/lib/features/wallet_statement/presentation/wallet_statement_view.dart` | `participation/wallet_page.dart (1)` |

## Duplicate families and extraction decisions

| Family | Existing implementations / actual usage | Decision / owner |
|---|---|---|
| Layout | ScaffoldPage in documents, KYC, notifications, equity, deposit, withdrawal; JourneyPage in Home, Explore, investment, portfolio, wallet | Keep shared InvestorContent; page wrappers retain route IDs and semantics. Investor foundation owner. |
| Card surfaces | ShehnatPanel, InvestorCompactPanel, InvestorArtPanel, ShehnatSummaryCard | Preserve supported variants; gallery compares them. Do not silently collapse different art/semantic layouts. Shared UI owner approves any package changes. |
| Opportunity | OpportunityCard used by home_page.dart and shipments_page.dart; _Journey and _Figures originally private | Extract OpportunityCardSurface; expose OpportunityJourney and OpportunityFigures for reuse without copying. Existing FinancialScope/route/query guards remain in OpportunityCard. |
| Financial rows | MoneyText, FigureRow, ShehnatMoneyRow, InvestorLedgerRow, ShehnatDisplayValue | Keep exact cents and authoritative values; prefer Investor ledger wrapper/semantic primitives. Avoid deleting legacy classes until test reconciliation. |
| Status and async | StatusLine, InvestorNotice, ShehnatCallout, AsyncBody, InvestorReadView | Preserve ReadBloc and KYC/refusal/unknown-result handling; shared review before replacement. |
| Forms | Native text/dropdown/checkbox fields in auth_pages, kyc_page, profile_details, top_up_page, withdrawal_page, invest_page, bank_accounts_page | Use ShehnatTextField where behavior matches; extract amount field and upload presentation only after owner review. Keep legal consent, validators, file selection and command guards feature-owned. |
| Filters | Discovery category tabs, wallet period/filter, HoldingFilter, activity chips | Candidate shared filter surface only; retain each Bloc and query contract. |
| Shipment | ShipmentMilestoneTimeline, ShipmentQuantitiesPanel, ShareholderTerms already public after IR-01.07 | Reuse; do not infer dates, position or returns. |
| Artwork/motion | InvestorHeroArt, ShehnatIllustration, SceneArt, LoginSvgLogo | Gallery reuses existing assets; new InvestorDecorativeMotion is a one-shot decorative entrance with reduced-motion bypass. Success effect and additional illustrations remain open. |

## Gallery and acceptance

Run from `production/investor` with the pinned Flutter SDK:
```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
flutter run -d chrome --debug -t tool/component_gallery.dart
flutter test --no-pub --update-goldens test/visual/modern_light_capture.dart
```
Separate debug target; never imported by main.dart, routes, Demo mode, or build configuration. No authenticated app state, API client, network command, storage, or actual money actions. Sample callbacks update only GalleryCubit. English/Arabic sample labels and RTL check the visual layout; production InvestorStrings remains English-only pending reviewed translations. Built-in components with hard-coded English remain visible for review. Light and dark Mint use the current approved package tokens, not a new dark palette. Width presets are maximum preview widths; use a sufficiently wide browser for tablet/desktop presets. 100%, 115%, 200% preview text scaling, reduced motion, local nav selection, state previews (ready/loading/empty/error/restricted/disabled/success), replay, and card variants.

Candidate captures are generated by the existing manual-test visual evidence runner, not approved goldens. The gallery is not proof of normal/demo route acceptance. No screen gate is closed by gallery creation. Exact-head supplemental execution at `6d1a4765` is now verified (see below); owner gallery visual approval and full accessibility/package checks remain required before bulk migration.

## Task reconciliation

- IR-01.07–08: screen and feature text splits are implemented; preserve compatibility imports, route IDs and existing test evidence. No task acceptance tick.
- IR-02.08–10: current full-tree inventory, shareable class isolation and isolated gallery have scoped verified evidence at `6d1a4765`. IR-02.11 owner visual/accessibility approval and IR-02.13 cross-app/shared package acceptance are open; IR-02.12 adoption baseline below is in progress.
- IR-02.02–.05: existing semantics, extracted opportunity surface and reuse of art/feedback are present; five additional illustrations, further consolidation, coverage and visual acceptance remain open. IR-02.07 grouping remains open; `money.dart` formats exact BigInt cents but has no thousands grouping.
- IR-03: gallery reuses AdaptiveInvestorShell with local selection; enlarged text at 1.15× and above still needs a production fix and independent accessibility coverage.
- IR-17: finite entrance helper and reduced-motion path are gallery-tested; real page integration and validated success effect remain open.
- CO-1/CO-2: component edits remain with the foundation owner; catalogue freeze is not accepted until owner approves C1B and required compatibility checks are recorded. No bulk migration before approval; C2 actual pilot review is separate. All previous 88 tasks and 118 historical IDs are retained, and six new tasks take the register to 94.

## Owner-directed widget file organization

Each public shareable widget class has its own named Dart file. The following classes were relocated without changing their declarations or bodies. Existing library files keep imports, private helpers/state and part directives; callers continue using the stable public library imports. These Dart part files are deliberately part of their owning library (not separate import targets); keep private helpers with the owner and do not create cross-feature dependencies. Route-only screen classes are outside this rule, unless they are reused page shells. New shareable widgets must have one public widget class per file. Existing singleton widget files remain unchanged.

| Class | Compatibility library | New class file |
|---|---|---|
| `HomeNextAction` | `investor/lib/features/home/presentation/home_overview.dart` | `investor/lib/features/home/presentation/widget_parts/home_next_action.dart` |
| `HomeWalletOverview` | `investor/lib/features/home/presentation/home_overview.dart` | `investor/lib/features/home/presentation/widget_parts/home_wallet_overview.dart` |
| `HomeNotificationBell` | `investor/lib/features/home/presentation/home_overview.dart` | `investor/lib/features/home/presentation/widget_parts/home_notification_bell.dart` |
| `HomePostedOverview` | `investor/lib/features/home/presentation/home_overview.dart` | `investor/lib/features/home/presentation/widget_parts/home_posted_overview.dart` |
| `RecordedNoticeCard` | `investor/lib/features/notifications/presentation/notifications_page.dart` | `investor/lib/features/notifications/presentation/widget_parts/recorded_notice_card.dart` |
| `WalletStatementView` | `investor/lib/features/wallet_statement/presentation/wallet_statement_view.dart` | `investor/lib/features/wallet_statement/presentation/widget_parts/wallet_statement_view.dart` |
| `RecentWalletActivityView` | `investor/lib/features/wallet_statement/presentation/wallet_statement_view.dart` | `investor/lib/features/wallet_statement/presentation/widget_parts/recent_wallet_activity_view.dart` |
| `DetailReadLease` | `investor/lib/participation/journey_page.dart` | `investor/lib/participation/widget_parts/detail_read_lease.dart` |
| `ShareholderTerms` | `investor/lib/participation/journey_page.dart` | `investor/lib/participation/widget_parts/shareholder_terms.dart` |
| `JourneyPage` | `investor/lib/participation/journey_page.dart` | `investor/lib/participation/widget_parts/journey_page.dart` |
| `ShipmentQuantitiesPanel` | `investor/lib/participation/journey_page.dart` | `investor/lib/participation/widget_parts/shipment_quantities_panel.dart` |
| `QuantityLines` | `investor/lib/participation/journey_page.dart` | `investor/lib/participation/widget_parts/quantity_lines.dart` |
| `ShipmentCollectionView` | `investor/lib/participation/journey_page.dart` | `investor/lib/participation/widget_parts/shipment_collection_view.dart` |
| `ScaffoldPage` | `investor/lib/screens/scaffold_page.dart` | `investor/lib/screens/widget_parts/scaffold_page.dart` |
| `ScreenButton` | `investor/lib/screens/scaffold_page.dart` | `investor/lib/screens/widget_parts/screen_button.dart` |
| `AppShell` | `investor/lib/screens/shell.dart` | `investor/lib/screens/widget_parts/app_shell.dart` |
| `AdaptiveInvestorShell` | `investor/lib/screens/shell.dart` | `investor/lib/screens/widget_parts/adaptive_investor_shell.dart` |
| `InvestorArtPanel` | `investor/lib/widgets/investor_art_panel.dart` | `investor/lib/widgets/widget_parts/investor_art_panel.dart` |
| `InvestorDisclosureList` | `investor/lib/widgets/investor_art_panel.dart` | `investor/lib/widgets/widget_parts/investor_disclosure_list.dart` |
| `InvestorCompactPanel` | `investor/lib/widgets/investor_art_panel.dart` | `investor/lib/widgets/widget_parts/investor_compact_panel.dart` |
| `InvestorCompanionHeader` | `investor/lib/widgets/investor_companion.dart` | `investor/lib/widgets/widget_parts/investor_companion_header.dart` |
| `ShehnatPersonalHeader` | `investor/lib/widgets/investor_companion.dart` | `investor/lib/widgets/widget_parts/shehnat_personal_header.dart` |
| `InvestorLoading` | `investor/lib/widgets/investor_feedback.dart` | `investor/lib/widgets/widget_parts/investor_loading.dart` |
| `InvestorNotice` | `investor/lib/widgets/investor_feedback.dart` | `investor/lib/widgets/widget_parts/investor_notice.dart` |
| `InvestorReadView` | `investor/lib/widgets/investor_feedback.dart` | `investor/lib/widgets/widget_parts/investor_read_view.dart` |
| `InvestorLedgerRow` | `investor/lib/widgets/investor_financial.dart` | `investor/lib/widgets/widget_parts/investor_ledger_row.dart` |
| `InvestorLedgerKpi` | `investor/lib/widgets/investor_financial.dart` | `investor/lib/widgets/widget_parts/investor_ledger_kpi.dart` |
| `KycRequired` | `investor/lib/widgets/kyc_required.dart` | `investor/lib/widgets/widget_parts/kyc_required.dart` |
| `InvestorKycCard` | `investor/lib/widgets/kyc_required.dart` | `investor/lib/widgets/widget_parts/investor_kyc_card.dart` |
| `OpportunityCard` | `investor/lib/widgets/opportunity_card.dart` | `investor/lib/widgets/widget_parts/opportunity_card.dart` |
| `OpportunityJourney` | `investor/lib/widgets/opportunity_card.dart` | `investor/lib/widgets/widget_parts/opportunity_journey.dart` |
| `OpportunityFigures` | `investor/lib/widgets/opportunity_card.dart` | `investor/lib/widgets/widget_parts/opportunity_figures.dart` |
| `StatusLine` | `investor/lib/widgets/shared.dart` | `investor/lib/widgets/widget_parts/status_line.dart` |
| `MoneyText` | `investor/lib/widgets/shared.dart` | `investor/lib/widgets/widget_parts/money_text.dart` |
| `FigureRow` | `investor/lib/widgets/shared.dart` | `investor/lib/widgets/widget_parts/figure_row.dart` |
| `ListingRow` | `investor/lib/widgets/shared.dart` | `investor/lib/widgets/widget_parts/listing_row.dart` |
| `TransactionRow` | `investor/lib/widgets/shared.dart` | `investor/lib/widgets/widget_parts/transaction_row.dart` |
| `AsyncBody` | `investor/lib/widgets/shared.dart` | `investor/lib/widgets/widget_parts/async_body.dart` |
| `ShehnatButton` | `packages/shehnat_ui/lib/src/components.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_button.dart` |
| `ShehnatStatusChip` | `packages/shehnat_ui/lib/src/components.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_status_chip.dart` |
| `ShehnatKpiCard` | `packages/shehnat_ui/lib/src/components.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_kpi_card.dart` |
| `ShehnatMoneyRow` | `packages/shehnat_ui/lib/src/components.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_money_row.dart` |
| `ShehnatPanel` | `packages/shehnat_ui/lib/src/components.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_panel.dart` |
| `ShehnatShipmentCard` | `packages/shehnat_ui/lib/src/components.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_shipment_card.dart` |
| `ShehnatTimeline` | `packages/shehnat_ui/lib/src/components.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_timeline.dart` |
| `ShehnatStepper` | `packages/shehnat_ui/lib/src/components.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_stepper.dart` |
| `ShehnatCallout` | `packages/shehnat_ui/lib/src/components.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_callout.dart` |
| `ShehnatEmptyState` | `packages/shehnat_ui/lib/src/components.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_empty_state.dart` |
| `ShehnatTextField` | `packages/shehnat_ui/lib/src/components.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_text_field.dart` |
| `ShehnatDocHeader` | `packages/shehnat_ui/lib/src/components.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_doc_header.dart` |
| `ShehnatDataTable` | `packages/shehnat_ui/lib/src/components.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_data_table.dart` |
| `ShehnatSignatureBlock` | `packages/shehnat_ui/lib/src/components.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_signature_block.dart` |
| `ShehnatLogo` | `packages/shehnat_ui/lib/src/components.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_logo.dart` |
| `ShehnatHeading` | `packages/shehnat_ui/lib/src/components.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_heading.dart` |
| `ShehnatFundingProgress` | `packages/shehnat_ui/lib/src/components.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_funding_progress.dart` |
| `ShehnatQuickAction` | `packages/shehnat_ui/lib/src/components.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_quick_action.dart` |
| `ShehnatFact` | `packages/shehnat_ui/lib/src/information.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_fact.dart` |
| `ShehnatDataGrid` | `packages/shehnat_ui/lib/src/information.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_data_grid.dart` |
| `ShehnatSectionHeader` | `packages/shehnat_ui/lib/src/semantic_information.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_section_header.dart` |
| `ShehnatMetricGroup` | `packages/shehnat_ui/lib/src/semantic_information.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_metric_group.dart` |
| `ShehnatSummaryCard` | `packages/shehnat_ui/lib/src/semantic_information.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_summary_card.dart` |
| `ShehnatDetailSection` | `packages/shehnat_ui/lib/src/semantic_information.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_detail_section.dart` |
| `ShehnatFinancialBreakdown` | `packages/shehnat_ui/lib/src/semantic_information.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_financial_breakdown.dart` |
| `ShehnatTransactionTile` | `packages/shehnat_ui/lib/src/semantic_information.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_transaction_tile.dart` |
| `ShehnatReceiptCard` | `packages/shehnat_ui/lib/src/semantic_information.dart` | `packages/shehnat_ui/lib/src/widget_parts/shehnat_receipt_card.dart` |

The table above is authoritative for current definition paths; the earlier baseline inventory is retained to trace original usage locations. The gallery capture also explicitly loads the existing bundled Arabic font to avoid missing glyphs in candidate PNGs; no production locale or assets were changed.


## Catalogue freeze (CO-2)

Frozen 24 December 2026. The owner approved the gallery at `a1072294`. Every item below still has the Git hash it had at `a1072294`, except the gallery tool. `redesign/pr212-gallery`, merged at the owner's request in `0e0f3c1d`, changed that tool and the side menu (see below).

| Frozen item | Git object |
| --- | --- |
| `production/packages/shehnat_ui/lib` | `73b921a0d07083b3f0495d19bc88623a77261b4e` |
| `production/investor/lib/widgets` | `49b425a759c6d833e9c674424650598d95292211` |
| `production/investor/assets/redesign` (nine illustrations) | `6912c2047b0435c14a7dc1229c2fbac32dad5fe1` |
| `production/investor/lib/router` (21 routes) | `4088ff509f8f570e569b68a1e93a70c6c7108c73` |
| `production/investor/lib/theme` | `19a6d254f34577e6400808dc79d3be21c74b717e` |
| `production/investor/tool/component_gallery.dart` (synthetic samples) | `ec95ee65cf7816b8840908474c90843dbba043f3`; was `e09eb1b732f502429f15473d036cf071c633fae7` at approval |

`common_strings.dart` and `investor_strings.dart` are also frozen. A change to any of these goes through the integration owner, and a visible change needs the owner's review again. Compare with `git rev-parse <commit>:<path>`.

**Known exceptions.** The freeze records these; it does not accept them. They keep IR-02.11 and gate C1B open. 
**Closed by `0e0f3c1d`:** menu labels breaking inside a word on tablet and desktop, the confirmation dialog ignoring the gallery's text size, and motion continuing with reduced motion on. The gallery acceptance tests went from 10 passed and 5 failed to 15 passed (Flutter 3.50.0).

**Visible change since approval:** the side menu widens when enlarged text or side insets need it. Of 257 app captures made before and after on one Mac, 228 are identical, including every phone screen and every normal-size desktop screen. The 29 that changed are desktop with enlarged text, right to left. The owner has not reviewed these yet.

**Closed by `bb023521`** (24 December 2026, on the owner's instruction): amounts breaking mid-number in `ShehnatKpiCard` and `ShehnatMoneyRow`, the selectable reference below 48 px, and `InvestorLoading` animating under reduced motion. The owner has not reviewed the visible changes. The frozen objects they touched are now:

| Frozen item | Git object |
| --- | --- |
| `production/packages/shehnat_ui/lib` | `7bfa02404dd6843a4e3e3e80a49cf0abc5e4a9e6` |
| `production/investor/lib/widgets` | `b01a59e7b1a8765966cf10cc23161cf04f096fe6` |

The hosted contrast failures were the pixel sampler reading outlines and soft letter edges, not low-contrast text. The gallery test now judges text fields (`00aa39c9`) and flagged text (`4f930e23`) by their real colours. **Not confirmed on the hosted runner:** the last completed run ([51542351561](https://github.com/shabibmr/shehnat/actions/runs/51542351561), before `4f930e23`) failed, and the run on `4f930e23` was cancelled at the owner's request.

**Recount at `97b8cd2f`:** 194 Investor and 35 `shehnat_ui` Dart files, 115 public widget classes, the same set as the audit below. The one new file, `read_errors.dart`, has no widget.

## Current head source audit and adoption matrix

**Reviewed commit:** `6d1a4765608328bb0587ec19bbe0d9838da43f16`, tree `cb327eebd5a6c6b71da54d566719f38ff31e7287`. **Scope:** the complete non-truncated Git trees of `production/investor/lib` and `production/packages/shehnat_ui/lib`, plus the standalone gallery under `production/investor/tool`. Read every one of the 193 Investor lib and 35 shared-package lib Dart blobs (228 total, exact blob SHAs matched, zero read failures), plus the gallery Dart file. This supersedes the historical 52/8-file source selection for current definitions/Investor usage, not its traceability. Scope excludes tests, other package implementations and Deal Broker consumer source; test/runtime and cross-app compatibility remain IR-02.13. No source edits were needed for the one-file audit.

### Declaration audit — IR-02.09 (static scope verified)

Method: enumerate every Dart blob at the pinned tree, scan public class declarations extending Flutter Widget/StatelessWidget/StatefulWidget (including subclasses reached via declared bases), excluding private class/state helpers and non-widget models; inspect every multi-public-widget file and router/main/app call sites. This is a lexical declaration/constructor audit, not Dart AST analysis or runtime profiling. All 115 public widget declarations were classified:

| Population | Count | Result |
| --- | ---: | --- |
| Investor lib Dart files | 193 | All read |
| shehnat_ui lib Dart files | 35 | All read |
| Public widget classes (Investor 86 + shared package 29) | 115 | 115 classified |
| Route-only screen widget classes | 21 | Outside shareable rule; all 21 GoRoute declarations retained |
| App/bootstrap composition widgets | 5 | Outside shareable rule; not shared page components |
| Reusable or feature-owned public widget classes | 89 | 60 Investor + 29 shared; all 89 occupy distinct files |
| Reusable/feature widget files with multiple public widget classes | 0 | No static scope violation found |
| Prior relocation table entries | 65 | All 65 class definitions found at the recorded exact paths |
| Public component constructors with a direct Investor lib call (declaration excluded) | 73 of 89 | Lexical usage only |
| Direct gallery constructor examples of inventoried public components | 29 of 89 | Direct only; not coverage of every component/variant |

The only five production files with multiple public widget **classes** are:

| File | Classes | Classification |
| --- | --- | --- |
| `I/demo/demo_app.dart` | `DemoRoot`, `DemoApp` | Demo composition roots (entrypoint/app only) |
| `I/features/equity/presentation/equity_pages.dart` | `EquityPage`, `TreasuryProfitPage`, `EquityCapitalPage` | Route-only screens (router constructs them) |
| `I/screens/auth_pages.dart` | `WelcomePage`, `LoginPage`, `RegisterPage` | Route-only screens (router constructs them) |
| `I/screens/investor_pages.dart` | `KycStatusPage`, `ProfilePage` | Route-only screens (router constructs them) |
| `I/startup.dart` | `InvestorStartup`, `InvestorConfigurationError` | Application startup/error entrypoint only |

The fifth app/root class, `ShehnatInvestorApp`, is already alone in `I/app.dart`. `AppShell`, `AdaptiveInvestorShell`, `ScaffoldPage`, `JourneyPage` and `DetailReadLease` are reusable/composition wrappers included in the 89, not exempt route classes. Route-only set: `WelcomePage`, `LoginPage`, `RegisterPage`, `KycPage`, `KycStatusPage`, `HomePage`, `ShipmentsPage`, `ShipmentDetailPage`, `InvestPage`, `PortfolioPage`, `InvestmentDetailPage`, `WalletPage`, `AddFundsPage`, `WithdrawPage`, `ProfilePage`, `BankAccountsPage`, `DocumentInventoryPage`, `NotificationsPage`, `EquityPage`, `EquityCapitalPage`, `TreasuryProfitPage`. Private state and helper declarations may remain with their widget; public data models/enums are not widget classes. The development-only target contains one public gallery widget and private preview UI, not a production shareable definition.

### Page/feature adoption baseline — IR-02.12 (in progress)

Each row represents direct lexical constructor occurrences in the routed screen's source file and related feature presentation files, not executable component instances or transitive inclusion. Shared multi-screen files (e.g. auth and account/KYC status) are counted at the file/feature group level, so rows can overlap and counts must not be summed; each component's actual call sites are in the exact-source matrix below. Counts include calls in private feature render helpers, exclude one own-class constructor declaration, and may include alternate branches. This is current source adoption, not proof that all screen states or Normal/Demo journeys work. Existing gallery design approval and pilot review are separate.

| Feature / route group | Stream | Distinct known component classes called | Representative current calls (count) | Required next adoption/validation |
| --- | --- | ---: | --- | --- |
| Shell / shared chrome | C1B / IR-03 | 4 | ShehnatIllustration (5), AdaptiveInvestorShell (1), InvestorContent (1), ShehnatButton (1) | Large text 1.15× label wrap; keyboard/focus matrix; unchanged route guards. |
| Home (`/home`) | C2 / IR-06 | 22 | ShehnatFitText (6), InvestorCompactPanel (4), ShehnatMetricGroup (4), InvestorReadView (3), ShehnatButton (3), CardQuantities (2), DetailReadLease (2) | Single next action, all privacy masks, empty/partial/error states and owner review. |
| Explore and Details (`/shipments`, `/shipments/:id`) | C2 / IR-07 | 25 | ShehnatMetricGroup (7), InvestorReadView (5), ShehnatFitText (5), InvestorCompactPanel (4), ShehnatButton (4), ShehnatCallout (3), InvestorHeroArt (2) | Compare filters, risk, authoritative progress, CTA ordering and disclosures; owner review. |
| Sign-in and registration (`/welcome`, `/login`, `/register`) | A / IR-04 | 11 | ScreenButton (9), InvestorLoading (5), ShehnatSectionHeader (4), InvestorNotice (3), ShehnatPanel (3), ShehnatCallout (2), ShehnatIllustration (2) | Reuse buttons/fields/error states; email/password and reset per POL-01, no bypass. |
| Verification (`/kyc`, `/kyc/status`) | A / IR-05 | 20 | ScreenButton (19), InvestorNotice (6), InvestorCompactPanel (5), InvestorLoading (4), ScaffoldPage (3), ShehnatSectionHeader (3), StatusLine (3) | Upload, stepper and feedback consolidation; ID-expiry authoritative backend dependency. |
| Account, bank, documents (`/profile`, `/profile/bank-accounts`, `/profile/documents`) | A / IR-12; C / IR-10 | 17 | ScreenButton (24), InvestorCompactPanel (9), InvestorNotice (9), ScaffoldPage (6), InvestorLoading (5), ShehnatSectionHeader (4), ShehnatEmptyState (3) | Profile grouping and owned documents/bank controls; one owner for bank files (C). |
| Calculator and Invest (`/shipments/:id/invest`, calculator on Details) | B / IR-08 | 15 | ShehnatCallout (11), InvestorCompactPanel (4), ShehnatButton (4), ShehnatMetricGroup (3), InvestorReadView (2), JourneyPage (2), InvestorArtPanel (1) | Shared amount/control presentation; preserve consent, exact-cent calculation and durable recovery. |
| Investments (`/portfolio`, `/portfolio/:id`) | B / IR-09 | 22 | ShehnatMetricGroup (9), InvestorReadView (6), ShehnatButton (5), ShehnatPanel (5), ShehnatEmptyState (4), ShehnatCallout (3), ShehnatSectionHeader (3) | Reuse #211 recorded timeline, figures, counts and status; never infer settlement or location. |
| Equity (`/profile/equity`, `/profile/equity/capital`, `/profile/equity/treasury`) | B / IR-13 | 10 | ScreenButton (7), ScaffoldPage (6), InvestorNotice (4), InvestorCompactPanel (3), ShehnatEmptyState (3), ShehnatSummaryCard (3), InvestorLoading (2) | Read-only; authoritative owned data and denial/unavailable states. |
| Wallet (`/wallet`, `/wallet/add`, `/wallet/withdraw`) | C / IR-10 | 24 | ScreenButton (14), ShehnatCallout (12), InvestorNotice (8), ShehnatButton (8), InvestorLoading (6), InvestorCompactPanel (5), ShehnatMetricGroup (5) | Owned bank, USD wire proof, exact ledger; shared upload UI only after preserving recovery. |
| Inbox and activity (`/profile/notifications`, Home/Profile panels) | C / IR-11 | 12 | InvestorArtPanel (2), ScaffoldPage (2), ScreenButton (2), ShehnatEmptyState (2), InvestorCompactPanel (1), InvestorLoading (1), InvestorNotice (1) | Shared recorded notices/status, safe links, counts and session isolation. |
| Guidance and Demo entry (Home/Profile; no separate login) | D / IR-14/15 | 3 | InvestorArtPanel (1), ShehnatButton (1), ShehnatPersonalHeader (1) | Same ShehnatInvestorApp with demo data; isolate synthetic receipts and never move real money. |

### Exact-source component-to-consumer matrix

`I/` = `production/investor/lib/`; `P/` = `production/packages/shehnat_ui/lib/`. A call count identifies literal class constructor invocations in the complete Investor lib text, excluding one constructor declaration in its own file; no direct call found does not authorize removal (private helpers, indirect use, tests and other apps may depend on it). Gallery column records direct constructor examples in `tool/component_gallery.dart`, not indirect or exhaustive component coverage and not live app usage. Maintain this matrix per feature migration and after changes to shared public shapes. An approved component must have a clear owner, one public shareable class per file, supported state/appearance variants, preview and test; use compatible existing patterns first, justify feature-owned exceptions, preserve exact data/guards and update the screen acceptance evidence.

| Public component | Current definition | Direct Investor lib call sites (counts) | Gallery direct sample |
| --- | --- | --- | --- |
| `AccountActivityPanel` | `I/features/activity/presentation/account_activity_panel.dart` | `I/screens/investor_pages.dart` (1) | — |
| `EquityHistoryPanel` | `I/features/equity/presentation/equity_history_panel.dart` | `I/features/equity/presentation/equity_pages.dart` (1) | — |
| `HomeGreeting` | `I/features/home/presentation/widget_parts/home_greeting.dart` | `I/participation/home_page.dart` (1) | — |
| `HomeNextAction` | `I/features/home/presentation/widget_parts/home_next_action.dart` | `I/participation/home_page.dart` (1) | — |
| `HomeNotificationBell` | `I/features/home/presentation/widget_parts/home_notification_bell.dart` | `I/participation/home_page.dart` (1) | — |
| `HomePostedOverview` | `I/features/home/presentation/widget_parts/home_posted_overview.dart` | `I/participation/home_page.dart` (1) | — |
| `HomeWalletOverview` | `I/features/home/presentation/widget_parts/home_wallet_overview.dart` | `I/participation/home_page.dart` (1) | — |
| `KycReviewComments` | `I/features/kyc/presentation/kyc_review_comments.dart` | `I/features/kyc/presentation/kyc_page.dart` (1) | — |
| `VerificationStepper` | `I/features/kyc/presentation/verification_stepper.dart` | `I/features/kyc/presentation/kyc_page.dart` (1) | Direct |
| `RecordedNoticeCard` | `I/features/notifications/presentation/widget_parts/recorded_notice_card.dart` | `I/features/notifications/presentation/notifications_page.dart` (1) | — |
| `InvestmentCalculator` | `I/features/participation/presentation/investment_calculator.dart` | `I/participation/shipment_detail_page.dart` (1) | — |
| `HoldingFilter` | `I/features/portfolio/presentation/holding_filter.dart` | `I/participation/portfolio_page.dart` (1) | — |
| `PortfolioOverview` | `I/features/portfolio/presentation/portfolio_overview.dart` | `I/participation/portfolio_page.dart` (1) | — |
| `PostedSettlementView` | `I/features/portfolio/presentation/posted_statement.dart` | `I/features/home/presentation/widget_parts/home_posted_overview.dart` (1); `I/participation/portfolio_page.dart` (1) | — |
| `ProfileDetails` | `I/features/profile/presentation/profile_details.dart` | `I/screens/investor_pages.dart` (1) | — |
| `StatementTotalsPanel` | `I/features/wallet_statement/presentation/statement_totals_panel.dart` | `I/features/wallet_statement/presentation/wallet_statement_view.dart` (1) | — |
| `RecentWalletActivityView` | `I/features/wallet_statement/presentation/widget_parts/recent_wallet_activity_view.dart` | `I/screens/investor_pages.dart` (1) | — |
| `WalletStatementView` | `I/features/wallet_statement/presentation/widget_parts/wallet_statement_view.dart` | `I/participation/wallet_page.dart` (1) | — |
| `BankHistoryPanel` | `I/features/withdrawal/presentation/bank_history_panel.dart` | `I/features/withdrawal/presentation/bank_accounts_page.dart` (1) | — |
| `ShipmentMilestoneTimeline` | `I/participation/shipment_timeline.dart` | `I/participation/investment_detail_page.dart` (1); `I/participation/shipment_detail_page.dart` (1) | Direct |
| `DetailReadLease` | `I/participation/widget_parts/detail_read_lease.dart` | `I/participation/home_page.dart` (2); `I/router/app_router.dart` (3) | — |
| `JourneyPage` | `I/participation/widget_parts/journey_page.dart` | `I/participation/home_page.dart` (1); `I/participation/invest_page.dart` (2); `I/participation/investment_detail_page.dart` (1); `I/participation/portfolio_page.dart` (1); `I/participation/shipments_page.dart` (1); `I/participation/wallet_page.dart` (1) | — |
| `QuantityLines` | `I/participation/widget_parts/quantity_lines.dart` | `I/participation/invest_page.dart` (1) | — |
| `ShareholderTerms` | `I/participation/widget_parts/shareholder_terms.dart` | `I/participation/invest_page.dart` (1); `I/participation/shipment_detail_page.dart` (1) | — |
| `ShipmentCollectionView` | `I/participation/widget_parts/shipment_collection_view.dart` | `I/participation/investment_detail_page.dart` (1); `I/participation/shipment_detail_page.dart` (1) | — |
| `ShipmentQuantitiesPanel` | `I/participation/widget_parts/shipment_quantities_panel.dart` | `I/participation/investment_detail_page.dart` (1); `I/participation/shipment_detail_page.dart` (1) | — |
| `LegalConsentHistoryView` | `I/registration/legal_consent_history.dart` | `I/features/documents/presentation/document_inventory_page.dart` (1); `I/registration/legal_documents_view.dart` (1) | — |
| `LegalDocumentsView` | `I/registration/legal_documents_view.dart` | None found in Investor lib | — |
| `AdaptiveInvestorShell` | `I/screens/widget_parts/adaptive_investor_shell.dart` | `I/screens/widget_parts/app_shell.dart` (1) | Direct |
| `AppShell` | `I/screens/widget_parts/app_shell.dart` | `I/router/app_router.dart` (1) | — |
| `ScaffoldPage` | `I/screens/widget_parts/scaffold_page.dart` | `I/features/documents/presentation/document_inventory_page.dart` (2); `I/features/equity/presentation/equity_pages.dart` (6); `I/features/kyc/presentation/kyc_page.dart` (1); `I/features/notifications/presentation/notifications_page.dart` (2); `I/features/top_up/presentation/top_up_page.dart` (2); `I/features/withdrawal/presentation/bank_accounts_page.dart` (2); `I/features/withdrawal/presentation/withdrawal_page.dart` (2); `I/screens/auth_pages.dart` (1); `I/screens/investor_pages.dart` (2) | — |
| `ScreenButton` | `I/screens/widget_parts/screen_button.dart` | `I/features/documents/presentation/document_inventory_page.dart` (2); `I/features/equity/presentation/equity_pages.dart` (7); `I/features/kyc/presentation/kyc_page.dart` (7); `I/features/notifications/presentation/notifications_page.dart` (2); `I/features/profile/presentation/profile_details.dart` (2); `I/features/top_up/presentation/top_up_page.dart` (6); `I/features/withdrawal/presentation/bank_accounts_page.dart` (5); `I/features/withdrawal/presentation/bank_history_panel.dart` (3); `I/features/withdrawal/presentation/withdrawal_page.dart` (8); `I/screens/auth_pages.dart` (9); `I/screens/investor_pages.dart` (12) | — |
| `CardQuantities` | `I/widgets/card_quantities.dart` | `I/participation/home_page.dart` (2); `I/participation/portfolio_page.dart` (1); `I/participation/shipments_page.dart` (1) | — |
| `InvestorDecorativeMotion` | `I/widgets/investor_decorative_motion.dart` | None found in Investor lib | Direct |
| `InvestorHeroArt` | `I/widgets/investor_hero_art.dart` | `I/features/home/presentation/home_overview.dart` (1); `I/participation/shipment_detail_page.dart` (1); `I/widgets/widget_parts/opportunity_card.dart` (1) | Direct |
| `InvestorContent` | `I/widgets/investor_layout.dart` | `I/participation/shipment_detail_page.dart` (1); `I/participation/widget_parts/journey_page.dart` (1); `I/screens/widget_parts/scaffold_page.dart` (1) | — |
| `LoginSvgLogo` | `I/widgets/login_svg_logo.dart` | `I/screens/auth_pages.dart` (1) | — |
| `OpportunityCardSurface` | `I/widgets/opportunity_card_surface.dart` | `I/widgets/widget_parts/opportunity_card.dart` (1) | Direct |
| `SceneArt` | `I/widgets/scene_art.dart` | None found in Investor lib | — |
| `DemoInvitationCard` | `I/widgets/trade_art.dart` | `I/participation/home_page.dart` (1) | — |
| `AsyncBody` | `I/widgets/widget_parts/async_body.dart` | None found in Investor lib | — |
| `FigureRow` | `I/widgets/widget_parts/figure_row.dart` | `I/widgets/widget_parts/listing_row.dart` (1) | — |
| `InvestorArtPanel` | `I/widgets/widget_parts/investor_art_panel.dart` | `I/features/activity/presentation/account_activity_panel.dart` (1); `I/features/notifications/presentation/notifications_page.dart` (1); `I/features/portfolio/presentation/posted_statement.dart` (1); `I/features/profile/presentation/profile_details.dart` (1); `I/features/top_up/presentation/top_up_page.dart` (1); `I/features/wallet_statement/presentation/widget_parts/recent_wallet_activity_view.dart` (1); `I/features/withdrawal/presentation/withdrawal_page.dart` (1); `I/participation/home_page.dart` (1); `I/participation/invest_page.dart` (1); `I/participation/investment_detail_page.dart` (1); `I/widgets/widget_parts/shehnat_personal_header.dart` (1) | Direct |
| `InvestorCompactPanel` | `I/widgets/widget_parts/investor_compact_panel.dart` | `I/features/documents/presentation/document_inventory_page.dart` (2); `I/features/equity/presentation/equity_history_panel.dart` (2); `I/features/equity/presentation/equity_pages.dart` (1); `I/features/home/presentation/home_overview.dart` (2); `I/features/home/presentation/widget_parts/home_next_action.dart` (1); `I/features/kyc/presentation/kyc_page.dart` (1); `I/features/notifications/presentation/widget_parts/recorded_notice_card.dart` (1); `I/features/participation/presentation/investment_calculator.dart` (4); `I/features/portfolio/presentation/posted_statement.dart` (1); `I/features/top_up/presentation/top_up_page.dart` (1); `I/features/wallet_statement/presentation/statement_totals_panel.dart` (1); `I/features/wallet_statement/presentation/wallet_statement_view.dart` (2); `I/features/withdrawal/presentation/bank_accounts_page.dart` (2); `I/features/withdrawal/presentation/bank_history_panel.dart` (1); `I/features/withdrawal/presentation/withdrawal_page.dart` (1); `I/participation/home_page.dart` (1); `I/participation/shipment_detail_page.dart` (3); `I/participation/shipments_page.dart` (1); `I/participation/widget_parts/shipment_quantities_panel.dart` (1); `I/screens/investor_pages.dart` (4) | Direct |
| `InvestorCompanionHeader` | `I/widgets/widget_parts/investor_companion_header.dart` | None found in Investor lib | — |
| `InvestorDisclosureList` | `I/widgets/widget_parts/investor_disclosure_list.dart` | None found in Investor lib | — |
| `InvestorKycCard` | `I/widgets/widget_parts/investor_kyc_card.dart` | `I/widgets/widget_parts/kyc_required.dart` (1) | Direct |
| `InvestorLedgerKpi` | `I/widgets/widget_parts/investor_ledger_kpi.dart` | `I/participation/wallet_page.dart` (1) | Direct |
| `InvestorLedgerRow` | `I/widgets/widget_parts/investor_ledger_row.dart` | `I/features/wallet_statement/presentation/wallet_statement_view.dart` (1); `I/participation/wallet_page.dart` (2) | Direct |
| `InvestorLoading` | `I/widgets/widget_parts/investor_loading.dart` | `I/features/documents/presentation/document_inventory_page.dart` (1); `I/features/equity/presentation/equity_pages.dart` (2); `I/features/kyc/presentation/kyc_page.dart` (1); `I/features/kyc/presentation/kyc_review_comments.dart` (2); `I/features/notifications/presentation/notifications_page.dart` (1); `I/features/profile/presentation/profile_details.dart` (1); `I/features/top_up/presentation/top_up_page.dart` (2); `I/features/wallet_statement/presentation/wallet_statement_view.dart` (2); `I/features/wallet_statement/presentation/widget_parts/recent_wallet_activity_view.dart` (1); `I/features/withdrawal/presentation/bank_accounts_page.dart` (1); `I/features/withdrawal/presentation/bank_history_panel.dart` (1); `I/features/withdrawal/presentation/withdrawal_page.dart` (1); `I/participation/shipments_page.dart` (2); `I/registration/legal_consent_history.dart` (2); `I/registration/legal_documents_view.dart` (1); `I/screens/auth_pages.dart` (2); `I/screens/investor_pages.dart` (1); `I/widgets/widget_parts/investor_read_view.dart` (2) | Direct |
| `InvestorNotice` | `I/widgets/widget_parts/investor_notice.dart` | `I/features/equity/presentation/equity_pages.dart` (4); `I/features/home/presentation/home_overview.dart` (2); `I/features/kyc/presentation/kyc_page.dart` (2); `I/features/kyc/presentation/kyc_review_comments.dart` (2); `I/features/notifications/presentation/notifications_page.dart` (1); `I/features/top_up/presentation/top_up_page.dart` (3); `I/features/wallet_statement/presentation/wallet_statement_view.dart` (3); `I/features/wallet_statement/presentation/widget_parts/recent_wallet_activity_view.dart` (1); `I/features/withdrawal/presentation/bank_accounts_page.dart` (5); `I/features/withdrawal/presentation/bank_history_panel.dart` (2); `I/features/withdrawal/presentation/withdrawal_page.dart` (1); `I/participation/invest_page.dart` (1); `I/participation/shipments_page.dart` (1); `I/registration/legal_consent_history.dart` (2); `I/registration/legal_documents_view.dart` (1); `I/screens/investor_pages.dart` (2); `I/widgets/widget_parts/investor_read_view.dart` (2) | Direct |
| `InvestorReadView` | `I/widgets/widget_parts/investor_read_view.dart` | `I/features/activity/presentation/account_activity_panel.dart` (1); `I/participation/home_page.dart` (3); `I/participation/invest_page.dart` (2); `I/participation/investment_detail_page.dart` (2); `I/participation/portfolio_page.dart` (3); `I/participation/shipment_detail_page.dart` (4); `I/participation/wallet_page.dart` (1); `I/participation/widget_parts/shipment_quantities_panel.dart` (1); `I/widgets/widget_parts/opportunity_card.dart` (1) | — |
| `KycRequired` | `I/widgets/widget_parts/kyc_required.dart` | `I/features/home/presentation/home_overview.dart` (1); `I/features/wallet_statement/presentation/wallet_statement_view.dart` (1); `I/features/wallet_statement/presentation/widget_parts/recent_wallet_activity_view.dart` (1); `I/participation/shipments_page.dart` (1); `I/widgets/widget_parts/investor_read_view.dart` (1) | — |
| `ListingRow` | `I/widgets/widget_parts/listing_row.dart` | None found in Investor lib | — |
| `MoneyText` | `I/widgets/widget_parts/money_text.dart` | `I/widgets/widget_parts/figure_row.dart` (1); `I/widgets/widget_parts/transaction_row.dart` (1) | — |
| `OpportunityCard` | `I/widgets/widget_parts/opportunity_card.dart` | `I/participation/home_page.dart` (1); `I/participation/shipments_page.dart` (1) | — |
| `OpportunityFigures` | `I/widgets/widget_parts/opportunity_figures.dart` | `I/widgets/widget_parts/opportunity_card.dart` (1) | Direct |
| `OpportunityJourney` | `I/widgets/widget_parts/opportunity_journey.dart` | `I/widgets/widget_parts/opportunity_card.dart` (1) | Direct |
| `ShehnatPersonalHeader` | `I/widgets/widget_parts/shehnat_personal_header.dart` | `I/widgets/widget_parts/investor_companion_header.dart` (1) | — |
| `StatusLine` | `I/widgets/widget_parts/status_line.dart` | `I/screens/investor_pages.dart` (3) | Direct |
| `TransactionRow` | `I/widgets/widget_parts/transaction_row.dart` | None found in Investor lib | — |
| `ShehnatFitText` | `P/src/fit_text.dart` | `I/features/home/presentation/home_overview.dart` (6); `I/widgets/widget_parts/investor_art_panel.dart` (1); `I/widgets/widget_parts/investor_compact_panel.dart` (1); `I/widgets/widget_parts/investor_kyc_card.dart` (1); `I/widgets/widget_parts/opportunity_card.dart` (1); `I/widgets/widget_parts/opportunity_figures.dart` (2); `I/widgets/widget_parts/opportunity_journey.dart` (2) | — |
| `ShehnatIllustration` | `P/src/illustrations.dart` | `I/participation/widget_parts/journey_page.dart` (1); `I/screens/auth_pages.dart` (2); `I/screens/widget_parts/adaptive_investor_shell.dart` (4); `I/screens/widget_parts/scaffold_page.dart` (1); `I/widgets/widget_parts/investor_art_panel.dart` (1) | Direct |
| `ShehnatButton` | `P/src/widget_parts/shehnat_button.dart` | `I/features/home/presentation/widget_parts/home_next_action.dart` (1); `I/features/home/presentation/widget_parts/home_posted_overview.dart` (1); `I/features/portfolio/presentation/posted_statement.dart` (2); `I/features/wallet_statement/presentation/wallet_statement_view.dart` (4); `I/features/wallet_statement/presentation/widget_parts/recent_wallet_activity_view.dart` (2); `I/participation/home_page.dart` (1); `I/participation/invest_page.dart` (4); `I/participation/investment_detail_page.dart` (1); `I/participation/portfolio_page.dart` (2); `I/participation/shipment_detail_page.dart` (1); `I/participation/shipments_page.dart` (2); `I/participation/wallet_page.dart` (2); `I/screens/widget_parts/screen_button.dart` (1); `I/widgets/widget_parts/investor_kyc_card.dart` (1); `I/widgets/widget_parts/investor_read_view.dart` (2); `I/widgets/widget_parts/opportunity_card.dart` (1); `I/widgets/widget_parts/shehnat_personal_header.dart` (1) | Direct |
| `ShehnatCallout` | `P/src/widget_parts/shehnat_callout.dart` | `I/features/documents/presentation/document_inventory_page.dart` (1); `I/features/kyc/presentation/kyc_page.dart` (1); `I/features/participation/presentation/investment_calculator.dart` (1); `I/features/portfolio/presentation/posted_statement.dart` (1); `I/features/top_up/presentation/top_up_page.dart` (3); `I/features/wallet_statement/presentation/wallet_statement_view.dart` (3); `I/features/withdrawal/presentation/withdrawal_page.dart` (5); `I/participation/invest_page.dart` (10); `I/participation/investment_detail_page.dart` (2); `I/participation/shipment_detail_page.dart` (2); `I/participation/shipments_page.dart` (1); `I/participation/wallet_page.dart` (1); `I/screens/auth_pages.dart` (2); `I/widgets/widget_parts/async_body.dart` (1); `I/widgets/widget_parts/investor_notice.dart` (1) | — |
| `ShehnatDataGrid` | `P/src/widget_parts/shehnat_data_grid.dart` | `I/features/withdrawal/presentation/withdrawal_page.dart` (1) | — |
| `ShehnatDataTable` | `P/src/widget_parts/shehnat_data_table.dart` | None found in Investor lib | — |
| `ShehnatDetailSection` | `P/src/widget_parts/shehnat_detail_section.dart` | `I/features/kyc/presentation/kyc_page.dart` (1); `I/features/profile/presentation/profile_details.dart` (1) | — |
| `ShehnatDocHeader` | `P/src/widget_parts/shehnat_doc_header.dart` | None found in Investor lib | — |
| `ShehnatEmptyState` | `P/src/widget_parts/shehnat_empty_state.dart` | `I/features/activity/presentation/account_activity_panel.dart` (1); `I/features/documents/presentation/document_inventory_page.dart` (1); `I/features/equity/presentation/equity_pages.dart` (3); `I/features/notifications/presentation/notifications_page.dart` (1); `I/features/portfolio/presentation/holding_filter.dart` (1); `I/features/portfolio/presentation/posted_statement.dart` (1); `I/features/top_up/presentation/top_up_page.dart` (1); `I/features/wallet_statement/presentation/wallet_statement_view.dart` (1); `I/features/wallet_statement/presentation/widget_parts/recent_wallet_activity_view.dart` (1); `I/features/withdrawal/presentation/bank_accounts_page.dart` (1); `I/features/withdrawal/presentation/withdrawal_page.dart` (1); `I/participation/home_page.dart` (1); `I/participation/investment_detail_page.dart` (1); `I/participation/portfolio_page.dart` (1); `I/participation/shipments_page.dart` (1); `I/screens/investor_pages.dart` (1); `I/widgets/widget_parts/async_body.dart` (1) | Direct |
| `ShehnatFact` | `P/src/widget_parts/shehnat_fact.dart` | `I/features/withdrawal/presentation/withdrawal_page.dart` (2) | — |
| `ShehnatFinancialBreakdown` | `P/src/widget_parts/shehnat_financial_breakdown.dart` | None found in Investor lib | Direct |
| `ShehnatFundingProgress` | `P/src/widget_parts/shehnat_funding_progress.dart` | `I/participation/shipment_detail_page.dart` (1); `I/widgets/widget_parts/opportunity_card.dart` (1) | Direct |
| `ShehnatHeading` | `P/src/widget_parts/shehnat_heading.dart` | `I/features/portfolio/presentation/posted_statement.dart` (1); `I/participation/invest_page.dart` (1) | — |
| `ShehnatKpiCard` | `P/src/widget_parts/shehnat_kpi_card.dart` | `I/widgets/widget_parts/investor_ledger_kpi.dart` (1) | — |
| `ShehnatLogo` | `P/src/widget_parts/shehnat_logo.dart` | `I/screens/auth_pages.dart` (1) | — |
| `ShehnatMetricGroup` | `P/src/widget_parts/shehnat_metric_group.dart` | `I/features/documents/presentation/document_inventory_page.dart` (1); `I/features/home/presentation/home_overview.dart` (1); `I/features/home/presentation/widget_parts/home_posted_overview.dart` (2); `I/features/kyc/presentation/verification_stepper.dart` (1); `I/features/notifications/presentation/widget_parts/recorded_notice_card.dart` (1); `I/features/portfolio/presentation/portfolio_overview.dart` (1); `I/features/portfolio/presentation/posted_statement.dart` (4); `I/features/top_up/presentation/top_up_page.dart` (1); `I/features/wallet_statement/presentation/statement_totals_panel.dart` (1); `I/features/wallet_statement/presentation/wallet_statement_view.dart` (1); `I/features/withdrawal/presentation/bank_accounts_page.dart` (1); `I/features/withdrawal/presentation/bank_history_panel.dart` (1); `I/features/withdrawal/presentation/withdrawal_page.dart` (2); `I/participation/home_page.dart` (1); `I/participation/invest_page.dart` (3); `I/participation/investment_detail_page.dart` (1); `I/participation/portfolio_page.dart` (2); `I/participation/shipment_detail_page.dart` (7); `I/participation/widget_parts/shipment_collection_view.dart` (1) | Direct |
| `ShehnatMoneyRow` | `P/src/widget_parts/shehnat_money_row.dart` | `I/widgets/widget_parts/investor_ledger_row.dart` (1) | — |
| `ShehnatPanel` | `P/src/widget_parts/shehnat_panel.dart` | `I/features/home/presentation/widget_parts/home_posted_overview.dart` (1); `I/features/kyc/presentation/kyc_review_comments.dart` (1); `I/features/kyc/presentation/verification_stepper.dart` (1); `I/features/portfolio/presentation/portfolio_overview.dart` (1); `I/participation/invest_page.dart` (1); `I/participation/investment_detail_page.dart` (3); `I/participation/portfolio_page.dart` (1); `I/participation/wallet_page.dart` (1); `I/registration/legal_consent_history.dart` (1); `I/registration/legal_documents_view.dart` (1); `I/screens/auth_pages.dart` (1) | — |
| `ShehnatQuickAction` | `P/src/widget_parts/shehnat_quick_action.dart` | None found in Investor lib | Direct |
| `ShehnatReceiptCard` | `P/src/widget_parts/shehnat_receipt_card.dart` | `I/features/top_up/presentation/top_up_page.dart` (2); `I/participation/invest_page.dart` (1) | Direct |
| `ShehnatSectionHeader` | `P/src/widget_parts/shehnat_section_header.dart` | `I/features/activity/presentation/account_activity_panel.dart` (1); `I/features/documents/presentation/document_inventory_page.dart` (1); `I/features/equity/presentation/equity_pages.dart` (1); `I/features/kyc/presentation/kyc_page.dart` (2); `I/features/kyc/presentation/kyc_review_comments.dart` (1); `I/features/portfolio/presentation/holding_filter.dart` (2); `I/features/profile/presentation/profile_details.dart` (1); `I/features/top_up/presentation/top_up_page.dart` (1); `I/features/wallet_statement/presentation/wallet_statement_view.dart` (1); `I/features/withdrawal/presentation/bank_accounts_page.dart` (1); `I/features/withdrawal/presentation/bank_history_panel.dart` (1); `I/features/withdrawal/presentation/withdrawal_page.dart` (2); `I/participation/home_page.dart` (1); `I/participation/investment_detail_page.dart` (1); `I/participation/shipment_detail_page.dart` (1); `I/participation/wallet_page.dart` (1); `I/registration/legal_consent_history.dart` (1); `I/registration/legal_documents_view.dart` (1); `I/screens/auth_pages.dart` (2) | Direct |
| `ShehnatShipmentCard` | `P/src/widget_parts/shehnat_shipment_card.dart` | None found in Investor lib | — |
| `ShehnatSignatureBlock` | `P/src/widget_parts/shehnat_signature_block.dart` | None found in Investor lib | — |
| `ShehnatStatusChip` | `P/src/widget_parts/shehnat_status_chip.dart` | `I/participation/invest_page.dart` (1) | Direct |
| `ShehnatStepper` | `P/src/widget_parts/shehnat_stepper.dart` | None found in Investor lib | — |
| `ShehnatSummaryCard` | `P/src/widget_parts/shehnat_summary_card.dart` | `I/features/equity/presentation/equity_history_panel.dart` (1); `I/features/equity/presentation/equity_pages.dart` (2); `I/features/portfolio/presentation/portfolio_overview.dart` (1); `I/features/wallet_statement/presentation/statement_totals_panel.dart` (1); `I/features/withdrawal/presentation/withdrawal_page.dart` (1); `I/participation/investment_detail_page.dart` (1) | Direct |
| `ShehnatTextField` | `P/src/widget_parts/shehnat_text_field.dart` | `I/participation/invest_page.dart` (1) | Direct |
| `ShehnatTimeline` | `P/src/widget_parts/shehnat_timeline.dart` | None found in Investor lib | — |
| `ShehnatTransactionTile` | `P/src/widget_parts/shehnat_transaction_tile.dart` | `I/features/activity/presentation/account_activity_panel.dart` (1); `I/features/equity/presentation/equity_history_panel.dart` (1); `I/features/equity/presentation/equity_pages.dart` (1); `I/features/top_up/presentation/top_up_page.dart` (1); `I/features/withdrawal/presentation/withdrawal_page.dart` (1); `I/participation/investment_detail_page.dart` (1) | Direct |

### Evidence and open acceptance

[Run 51436065998 / job 158941045836](https://github.com/shabibmr/shehnat/actions/runs/51436065998/job/158941045836) checked out the reviewed SHA, pinned Flutter 3.50.2, exact lockfile, 14 passed configuration tests, clean analysis, 714 passed Flutter tests (including the six gallery widget cases), plus two separate mobile/desktop gallery capture tests. [Artifact 17707350381](https://github.com/shabibmr/shehnat/actions/runs/51436065998/artifacts/17707350381) is candidate output, expires 30 December 2026; no owner visual approval inferred. Production source has no gallery imports; the target rejects non-debug mode. Gallery callbacks are local Cubit changes; production Normal/Demo both use the existing `ShehnatInvestorApp`, with mode-specific producers. No actual route/device or complete cross-mode matrix is established by the gallery checks.

- **IR-02.11:** the existing widget tests loop over 320/390/768/1200 with paired Light/LTR/100% and Dark Mint/RTL/200%, reduced motion enabled; the gallery controls also offer 115% but the paired matrix does not independently cover it. Add independent supported appearance/text/direction combinations, 150% and 115% fit including the adaptive threshold, portrait/landscape, width constraints, contrast, accessible names/focus, keyboard/touch, loading/restricted/retry states, first-use and reduced-motion checks. Gallery navigation reuses `AdaptiveInvestorShell`; actual production 1.15× label wrap is open. Existing RTL remains a regression concern, production English-only policy unchanged.
- **IR-02.12:** record each migrated screen(s), actual call sites, removed duplicate only when proven safe, and applicable G1–G7/KEEP evidence; owner approval of actual gallery then catalogue freeze before bulk adoption. Pilot owner approval remains separate. Maintain both UI variants and server-authoritative state; do not use a gallery fixture for real values.
- **IR-02.13:** the existing source split affects shared package compatibility, but the supplemental Investor job does not execute all `shehnat_ui` package/Deal Broker checks or platform acceptance. Validate exact shared package and both app consumers, import stability, widget behavior, analysis/lockfiles and applicable CI Policy V2 checks; separately coordinate any shared behavior change. No claim of cross-app verification.
- IR-17.01/.02: `InvestorDecorativeMotion` has one finite entrance and reduced-motion bypass; no direct normal production invocation found. Success motion and production integration with disposal/background/session constraints remain open. IR-02.03/.04: four bundled artwork choices; remaining five references still open. IR-02.07: exact-cent formatting exists but thousands grouping not implemented.


### Follow-on foundation implementation (24 December 2026)

The canonical production declaration inventory and component ownership remain unchanged. Existing `AdaptiveInvestorShell` now measures labels rather than assuming fixed widths; `money.dart` provides consistent grouped English display and separate editable decimals. The isolated gallery adds financial boundary, confirmation/receipt, stepper and shipment samples using existing components, independent theme/language/direction/mode/scale fixtures and expanded candidate capture cases. `test/shareable_widget_architecture_test.dart` protects direct public Flutter widget declarations across Investor and shared library files, with exact route/bootstrap exemptions. It does not replace the full inventory audit or detect all indirect widget subtypes. No public shared-package component was added or removed. Existing adoption matrix remains a source baseline; no bulk migration or owner acceptance occurred. Exact-head widget tests and actual renders are pending hosted execution.


### Implementation-first delta after 72446952

- Existing `InvestorHeroArt`: nine bundled choices rather than four, including calculator, tracking, verification, upload, and confirmation. All nine in the debug gallery; no new public widget declaration or changed shared package API. See [artwork manifest](ARTWORK_MANIFEST.md).
- Existing `InvestorDecorativeMotion`: two real pilot constructor sites in `features/home/presentation/home_overview.dart` (wallet artwork) and `participation/shipment_detail_page.dart` (commodity artwork). Existing gallery motion sample switches to the synthetic confirmed preview only in its synthetic success state. No success effect on an unconfirmed real command. This delta supplements the earlier exact-source audit; it does not relabel that audit as current-head verification.
- Route catalogue: explicit destination mapping and the existing live documents route, with no navigation/authorization behavior change.
- Regression sources changed only; no new runtime, analyzer or visual result. IR-02.11, IR-02.13, CO-2, C2 and later stream gates remain open.

### Pilot component adoption delta after 740ace1a

- Home: reuse existing ShehnatButton signature/secondary variants (no new class), retaining the feature-owned wallet hero and scoped signature theme; no command logic change.
- Opportunity Details: replace one-off decorated overview surface with existing InvestorCompactPanel, same heading, financial numbers, disclosures and artwork. Review/recovery remains a route, not a financial action.
- InvestorDecorativeMotion now suppresses replay following disabled motion, inactive ticker, or app background. Public constructor/export unchanged; only the private state class added. Gallery continues using explicitly keyed synthetic replay.
- Investor-only accessible theme overrides; shared package and Deal Broker unchanged. This is scoped source adoption, not a frozen catalogue or owner acceptance. Formal component counts and visual checks remain part of the consolidated checkpoint.

## IR-02.11 gallery checks (2026-12-24, branch `redesign/pr212-gallery` on `472b7d0f`)

Flutter 3.50.2, local macOS. Candidate evidence only: no owner approval, catalogue freeze, device or screen-reader run, or CI result is claimed.

Automated in `test/component_gallery_acceptance_test.dart`:

| Check | Scope | Result |
|---|---|---|
| Overflow, truncation, mid-word breaks | All ten sections; 320×640, 640×320, 390×844, 844×390, 768×1024, 1024×768, 1200×800, 800×1200; light and Mint; English LTR, English RTL, Arabic RTL; 100/115/150/200% | Pass, except the shared amount fault below |
| Text contrast, 48 px targets, labelled targets | Same sections, appearances, languages and scales at 390 wide, plus the confirmation dialog | Pass, except the selectable reference below |
| Keyboard | Tap actions are focusable; Tab and Enter operate a button; Escape closes the dialog | Pass |
| States and semantics | Error, empty, restricted, success are worded; error notice is a live region; loading is named; artwork adds no image nodes | Pass |
| Reduced motion | No running animation except loading indicators; appearance changes without a fade | Pass |

Navigation thresholds (`test/navigation_label_fit_test.dart`): no side-menu label breaks inside a word at 840, 1024, 1200 or with 44 px side insets (IR-03.07).

Fixed: side menu now widens to fit its longest label and side insets; gallery offers 150%; its dialog follows the chosen text size and motion setting; reduced motion removes the theme fade.

Open, owned by `shehnat_ui` (not changed here):

- `ShehnatKpiCard` and `ShehnatMoneyRow` break an amount mid-number (for example `$12,500.` / `00` at 390 px and 150%). The acceptance test lists both as known exceptions; remove them when fixed.
- Fixed: the selectable reference in `ShehnatTransactionTile` has a 48 px target. In `ShehnatReceiptCard` the owner chose the shorter card (24 December 2026); its reference is plain text that can be selected, not a separate touch target.

Review captures: `flutter test --update-goldens test/visual/gallery_review_capture.dart`, then open `test/visual/candidates/gallery-review/index.html` (PNGs are not committed).
