import 'package:shehnat_investor/features/portfolio/domain/listing_group.dart';

import 'common_strings.dart';

/// Copy used only by the investment screens.
mixin InvestmentStrings on CommonStrings {
  String get calculatorTitle => 'Investment calculator';
  String get calculatePossibleReturn => 'Calculate my possible return';
  String get calculatorAmount => 'Your preferred investment';
  String get calculatorExpected => 'Expected trade';
  String get calculatorLoss => '20% trading loss';
  String get calculatorLossNote => 'Stress example: sales equal 80% of approved expected costs. Not a revised offer.';
  String get calculatorReturn => 'Your estimated total return';
  String get calculatorProfit => 'Your expected profit / loss';
  String get calculatorRoi => 'Expected net ROI';
  String get calculatorCapital => '01 · Deal capital';
  String get calculatorTrade => '02 · Trade calculation';
  String get calculatorDistribution => '03 · Profit distribution';
  String get calculatorDeal => 'Total deal amount';
  String get calculatorOffer => 'Offer · Broker : Investors (capital pool)';
  String get calculatorBrokerCapital => 'Broker capital';
  String get calculatorOtherCapital => 'Other / existing investor capital';
  String get calculatorYourCapital => 'Your investment';
  String get calculatorTreasuryCapital => 'Treasury stand-in capital';
  String get calculatorSale => 'Expected sales amount';
  String get calculatorScenarioSale => 'Scenario sales amount';
  String get calculatorCosts => 'Expected total costs';
  String get calculatorGross => 'Gross trading profit / loss';
  String get calculatorFee => 'Service charge · up to 1% of sales';
  String get calculatorNet => 'Net distributable profit / loss';
  String get calculatorManagement => 'Broker management profit';
  String get calculatorBrokerCapitalResult => 'Broker capital profit / loss';
  String get calculatorBrokerMargin => 'Broker margin (excluding shareholder benefit)';
  String get calculatorOtherMargin => 'Other / existing investors’ margin';
  String get calculatorYourMargin => 'Your margin';
  String get calculatorTreasuryMargin => 'Treasury capital profit / loss';
  String get calculatorShareholder => 'Shareholder distribution (aggregate)';
  String get calculatorReserve => 'Reserve Fund distribution';
  String get calculatorTreasuryRetained => 'Treasury net profit / loss after split';
  String get calculatorUnavailable => 'Projection unavailable. Refresh the approved opportunity and funding details.';
  String get calculatorExceptional => 'Loss exceeds projected capital. Independent review is required; no payout is projected.';
  String get calculatorDisclaimer => 'Illustration at full funding using approved expected costs and sales. Future contributions, Treasury funding, expenses and receipts may differ. Your margin covers only this new contribution; other capital includes prior contributions, including your own if any. Grouped estimates are rounded to cents; actual allocation depends on individual contributions at settlement. Capital is at risk; returns are not guaranteed.';
  String get calculatorRuleNote => 'Reference calculation: Financial Policy V1.1. The listing rule revision is shown for transparency; its calculation parameters are not exposed by the read API. This is not a pinned settlement quote.';
  String calculatorPinnedRule(String code, int revision) => 'Listing rule: $code · revision $revision';
  String calculatorRange(String min, String max) => 'Minimum $min · Remaining eligible capital $max';
  String calculatorCycle(int days) => 'Projected over $days days · Not annualised';
  String get calculatorNoBalancePromise => 'Your available wallet balance, eligibility and current terms will be checked at contribution review.';
  String get calculatorShareholderNote => 'Only positive Treasury profit is split under the disclosed shareholder terms. Beneficiaries are not identified in this view; no shareholder amount is added to your or the broker’s projected margin.';
  String get calculatorEnterAmount => 'Enter a preferred investment amount.';
  String journalTime(String time) => 'Posted · $time';
  String get listingFilter => 'Filter by listing status';
  String get viewHoldings => 'View holdings';
  String get postedStatementConflict =>
      'These records do not match your statement yet. Refresh before relying on them.';
  String get approvedScheduleChange => 'The shipment schedule was updated.';
  String get recordedMilestones => 'Recorded milestones';
  String get noMilestones => 'No milestones recorded for this shipment.';
  String get noMatchingHoldings =>
      'No matching holdings in the loaded records.';
  String listingGroup(ListingGroup group) => switch (group) {
    ListingGroup.all => 'All',
    ListingGroup.active => 'Active',
    ListingGroup.completed => 'Completed',
    ListingGroup.cancelled => 'Cancelled',
    ListingGroup.other => 'Other',
  };
  String listingStatus(String status) =>
      'Listing status · ${listingGroup(ListingGroup.fromStatus(status))}';
  String get portfolio => 'Portfolio';
  String get accountPortfolioTitle => 'Account-wide portfolio summary';
  String get loadedPortfolioTitle => 'Loaded holdings summary';
  String accountHoldingCount(String count) => 'Account holdings: $count';
  String loadedHoldingCount(int count) => 'Holdings shown: $count';
  String get equityHistoryAnyDate => 'Any date';
  String equityHistoryFrom(String date) => 'From: $date';
  String equityHistoryThrough(String date) => 'Through: $date';
  String get equityHistoryClear => 'Clear dates';
  String get equityHistoryNoMatches =>
      'No matching records. Load more to search older ones.';
  String get equityTitle => 'Equity';
  String get equityAccessRequired => 'Shareholder access required.';
  String get equityAccountPurpose => 'Your shareholder account.';
  String get equityAccessFailed => 'Unable to verify shareholder access.';
  String get equityPostedDistributions => 'Posted treasury distributions';
  String get equityRefreshAccess => 'Refresh access';
  String get equityTreasuryTitle => 'Treasury profit';
  String get equityTreasuryPurpose => 'Your profit distributions.';
  String get equityStatementFailed =>
      'Unable to verify or load the statement. Refresh to retry.';
  String get equityNoDistributions => 'No posted shareholder distributions';
  String get equityHistoryLoadMore => 'Load more distributions';
  String get equityRefreshStatement => 'Refresh statement';
  String get equityHistoryReferenceSearch => 'Search distributions';
  String get equityHistorySort => 'Newest first';
  String get equityDashboardPartial => 'Load more to see older distributions.';
  String get equityCapitalBalance => 'Capital balance and history';
  String get equityCapitalTitle => 'Equity capital';
  String get equityCapitalPurpose => 'Your capital with Shehnat.';
  String get equityCapitalNone =>
      'No capital has been recorded for your account.';
  String get equityCapitalFailed =>
      'Unable to verify or load your capital record. Refresh to retry.';
  String get equityCapitalLoadMore => 'Load more entries';
  String get equityCapitalRefresh => 'Refresh capital record';
  String equityCapitalKind(String kind) => switch (kind) {
    'opening_balance' => 'Opening balance',
    'contribution' => 'Contribution',
    'withdrawal' => 'Withdrawal',
    _ => 'Adjustment',
  };
  String equityCapitalEffective(String date) => 'Effective: $date';
  String get editAmount => 'Edit amount';
  String get fundingBasedForecastUnavailable =>
      'Funding-based forecast unavailable.';
  String shipmentStage(String value) => 'Shipment stage · $value';
  String recordedFundingTime(String value) => 'Recorded funding time · $value';
  String get shipmentProgress => 'Shipment progress';
  String get postedSettlement => 'Posted settlement';
  String get viewContribution => 'View contribution';
  String get anotherContributionRequestIsBeing =>
      'Another contribution request is being resolved. Refresh before retrying.';
  String get anotherTabIsResolvingThis =>
      'Another tab is resolving this contribution. Refresh before retrying.';
  String get unableToSafelyLockThis =>
      'Unable to safely lock this contribution. Refresh or use a supported secure browser.';
  String get approvedTermsChangedReviewThe =>
      'Approved terms changed. Review the contribution again.';
  String get theSavedRequestIsNo =>
      'The saved request is no longer present. Refresh before making another contribution.';
  String get anExistingContributionMustBe =>
      'An existing contribution must be reviewed before retrying.';
  String get verificationOrPermissionsChangedRefresh =>
      'Verification or permissions changed. Refresh access before retrying.';
  String currentStageLabel(String milestone) => '$milestone, current stage';
  String currentShipmentStatus(String stage) => 'Current status: $stage';
  String get contributionConfirmed => 'Contribution confirmed';
  String get fundsCommitted => 'Funds committed';
  String get theExistingContributionWasRecovered =>
      'The existing contribution was recovered. It was not posted again.';
  String get viewInPortfolio => 'View in portfolio';
  String get viewWallet => 'View wallet';
  String get participate => 'Participate';
  String get verificationRequired => 'Verification required';
  String get anActiveApprovedInvestorAccount =>
      'An active, approved investor account is required to participate.';
  String get participationIsNotAvailableYet =>
      'Participation is not available yet';
  String get youCanReviewTheOpportunity =>
      'You can review the opportunity. Confirmation is unavailable until participation is enabled.';
  String get unconfirmedSubmission => 'Unconfirmed submission';
  String get aPreviousRequestMayHave =>
      'A previous request may have reached the server. Retry the same contribution to retrieve its result. Do not submit a different amount until it is resolved.';
  String get notConfirmed => 'Not confirmed';
  String get participationAmountUsd => 'Participation amount (\$)';
  String minimumUsdYouMayFund(String p1) =>
      'Minimum ${signedDollars(p1)}. You may fund the exact remainder if it is below the minimum.';
  String get reviewContribution => 'Review contribution';
  String get approvedTermsChanged => 'Approved terms changed';
  String get editTheAmountAndReview =>
      'Edit the amount and review the current approved terms again.';
  String get savedRequest => 'Saved request';
  String get reviewYourContribution => 'Review your contribution';
  String get noProjectedPayoutIsPromised =>
      'No projected payout is promised. Settlement fees and profit or loss follow the approved terms.';
  String get noContributionsYet => 'No contributions yet';
  String get yourContribution => 'Your contribution';
  String get totalContributed => 'Total contributed';
  String get moreContributionReferencesAreAvailable =>
      'More contributions are available.';
  String get viewListing => 'View listing';
  String get shipmentSchedule => 'Shipment schedule';
  String originalPlannedCycleDays(String p1) =>
      'Original planned cycle · $p1 days';
  String effectivePlannedCycleDays(String p1) =>
      'Effective planned cycle · $p1 days';
  String get fundingBasedScheduleUnavailableFor =>
      'Funding-based schedule unavailable for this revision.';
  String revisedExpectedShipmentCompletion(String p1) =>
      'Revised expected shipment completion · $p1';
  String get theServerReportsThatThe => 'The shipment is overdue.';
  String get noShipmentProgressRecorded => 'No shipment progress recorded';
  String shipmentStageLine(String p1, String p2) => 'Shipment $p1 · $p2';
  String plannedStartDay(String p1) => 'Planned start · day $p1';
  String get remainingFunding => 'Remaining funding';
  String get legacyRequestRecoveryOnlyNo =>
      'Legacy request: recovery only; no new contribution can be posted.';
  String get lastContribution => 'Last contribution';
  String get yourRecordedContributions => 'Your recorded contributions';
  String get yourContributionRecords => 'Your contribution records';
  String currentApprovedListingStage(String p1) =>
      'Current approved listing stage · $p1';
  String get soldOrWrittenOff => 'Sold or written off';
  String get postedSettlementReturns => 'Posted settlement returns';
  String get confirmedContribution => 'Confirmed contribution';
  String get confirmContribution => 'Confirm contribution';
  String get retrySameContribution => 'Retry same contribution';
  String get yourConfirmedContributionsWillAppear =>
      'Your confirmed contributions will appear here.';
  String get quantitiesDoNotMatchTerms =>
      'These quantities are for a different version of the terms. Refresh before confirming.';
  String get walletUnavailableForParticipation => 'Your wallet is unavailable';
  String get refreshToObtainAValid =>
      'Refresh to obtain a valid dollar wallet balance before confirming.';
  String get currentFundingOrEligibilityChanged =>
      'Current funding or eligibility changed';
  String get originalTermsAreNotAvailable =>
      'The original terms are not available.';
  String get retryUsesSavedRequest =>
      'Retrying sends your saved request unchanged.';
  String get investStepAmount => 'Step 1 of 3 · Choose your amount';
  String get investStepReview => 'Step 2 of 3 · Review and confirm';
  String get investStepRecorded => 'Step 3 of 3 · Recorded';
  String get investResolveSaved => 'Resolve your saved request';
  String get investProcessing => 'Sending your contribution';
  String get investProcessingDetail =>
      'Keep this page open. It is not confirmed until a receipt appears.';
  String get outcomeProfitLead => 'If the trade makes a profit';
  String outcomeProfit(String? pct) => pct == null
      ? 'You receive your share of the investors’ part of the net profit.'
      : 'You receive your share of the investors’ $pct% of the net profit.';
  String get outcomeLossLead => 'If the trade makes a loss';
  String get outcomeLoss =>
      'The loss is shared across the capital. You could get back less than you invested, or nothing.';
  String get calculatorCompare => 'Your profit or loss in each case';
  String get calculatorCompareExpected => 'If sales go as expected';
  String get calculatorCompareLoss => 'If sales are 20% below costs';
  String holdingsShownOfTotal(int shown, String total) =>
      'Showing $shown of $total';
  String holdingsInFilter(int shown) => 'Showing $shown';
  String partialHoldings(int loaded, String? total) => total == null
      ? 'This list is only partly loaded: $loaded so far. Load more to see the rest.'
      : 'This list is only partly loaded: $loaded of $total. Load more to see the rest.';
  String get payoutMakeup => 'Capital plus profit or loss';
  String profitOrLossWord(String cents) {
    final value = BigInt.parse(cents);
    if (value == BigInt.zero) return 'No profit or loss';
    return value.isNegative ? 'Loss' : 'Profit';
  }

  String get holdingSettlementTitle => 'Settled to you';
  String get holdingPendingLead => 'Pending settlement';
  String get holdingPending =>
      'Not settled yet. An amount appears here only after it is posted.';
  String get holdingNoSettlement =>
      'No settlement has been posted for this investment.';
  String get holdingSettlementPartial =>
      'Not found in the settlement records loaded so far. Load more to check older ones.';
  String get holdingSettlementUnconfirmed =>
      'We can’t confirm whether this investment has been settled. Refresh to check again.';
  String get milestonesRecordedOnly =>
      'Only recorded milestones are shown. This is not a live location.';
  String get equityAccessChecking => 'Checking your shareholder access.';
  String get equityAccessUnknown =>
      'We couldn’t check your shareholder access. Try again.';
  String get equityNoAccess =>
      'Equity records are shown only to shareholders confirmed by Shehnat.';
  String get equityRecordScope =>
      'Read only. Shehnat records this capital. It is not part of your wallet balance.';
  String get equityCapitalEntriesMissing =>
      'The entries behind this balance were not provided. Refresh to check again.';
  String get equityNotAvailableTitle => 'Not available in the app';
  List<String> get equityNotAvailable => const [
    'Current value of your equity, or your ownership share',
    'Adding or withdrawing equity capital',
    'Treasury investments and how Treasury profit is worked out',
    'Company information, equity agreements and certificates',
  ];
}
