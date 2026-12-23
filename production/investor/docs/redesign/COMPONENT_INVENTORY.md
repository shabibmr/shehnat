# Investor reusable component inventory — PR #212

Audit baseline: `4c77f6a5fe839a81020af932af6257770e08dac5`. Full routed UI, not just PR diff: 52 selected Investor UI files and 8 shared package files. The 21 route definitions remain unchanged; all 71 logical screen IDs, 88 tasks and 118-IDs trace are still governed by the canonical task register and screen reconciliation.

## Source inventory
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

Candidate captures are generated by the existing manual-test visual evidence runner, not approved goldens. The gallery is not proof of normal/demo route acceptance. No screen gate is closed by gallery creation. Exact-head execution and owner visual approval remain required before bulk migration.

## Task reconciliation
- IR-01.07: page split already present at baseline; preserve it and existing exports/route IDs. No acceptance tick.
- IR-02: inventory, gallery, extracted opportunity surface and existing art/feedback reuse are implementation candidates; further consolidation and visual acceptance pending.
- IR-03: gallery reuses AdaptiveInvestorShell with local selection; existing production navigation unchanged. Existing large-text label issue remains separately tracked.
- IR-17: finite entrance helper and reduced-motion test candidate; success motion, broader integration and full accessibility acceptance remain open.
- CO-1/CO-2: shared component edits owned by foundation; gallery under tool/ only. No bulk migration before approval. No task IDs changed or dropped.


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
