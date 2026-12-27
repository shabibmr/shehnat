import 'package:shehnat_investor/features/portfolio/domain/listing_group.dart';

import 'common_strings.dart';

/// Copy used only by the investment screens.
mixin InvestmentStrings on CommonStrings {
  String get holdingTabOverview => 'Overview';
  String get holdingTabTracking => 'Tracking';
  String get holdingTabFinancials => 'Financials';
  String get holdingTabPayouts => 'Payouts';
  String get calculatorTitle => 'Investment calculator';
  String get calculatorAmount => 'Your preferred investment';
  String get calculatorReturn => 'Your estimated total return';
  String get calculatorProfit => 'Your expected profit / loss';
  String get calculatorCapital => '01 · Deal capital';
  String get calculatorTrade => '02 · Trade calculation';
  String get calculatorDistribution => '03 · Profit distribution';
  String get calculatorDeal => 'Total deal amount';
  String get calculatorOffer => 'Offer · Broker : Investors (capital pool)';
  String get calculatorBrokerCapital => 'Broker capital';
  String get calculatorOtherCapital => 'Other / existing investor capital';
  String get calculatorYourCapital => 'Your investment';
  String get calculatorTreasuryCapital => 'Platform contribution';
  String get calculatorSale => 'Expected sales amount';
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
  String get calculatorDisclaimer => 'Illustration at full funding using approved expected costs and sales. Future amounts invested, Treasury funding, expenses and receipts may differ. Your margin covers only this new amount invested; other capital includes amounts already invested, including your own if any. Grouped estimates are rounded to cents; actual allocation depends on each amount invested at settlement. Capital is at risk; returns are not guaranteed.';
  String get calculatorRuleNote => 'This is an estimate, not a settlement quote. Your actual return is calculated when the shipment settles.';
  String calculatorRange(String min, String max) => 'Minimum $min · Remaining eligible capital $max';
  String calculatorCycle(int days) => 'Projected over $days days';
  String get calculatorNoBalancePromise => 'Your available wallet balance, eligibility and current terms will be checked before the amount is invested.';
  String get calculatorShareholderNote => 'Only positive Treasury profit is split under the disclosed shareholder terms. Beneficiaries are not identified in this view; no shareholder amount is added to your or the broker’s projected margin.';
  String get calculatorEnterAmount => 'Enter a preferred investment amount.';
  String calculatorShortRange(String min, String max) => '$min – $max';
  String get calculatorPresetMin => 'Min';
  String get calculatorPresetMax => 'Max';
  String get calculatorRoiSuffix => 'ROI';
  String get calculatorCapitalV2 => '01 · Capital pool';
  String calculatorTargetMeta(String target) => 'Target $target';
  String get calculatorTradeV2 => '02 · Trade profit';
  String get calculatorDistributionV2 => '03 · Profit split';
  String calculatorSplitMeta(String brokerPct, String poolPct) =>
      '$brokerPct Broker : $poolPct Pool';
  String get calculatorOtherInvestors => 'Other investors';
  String get calculatorDealCosts => 'Deal costs';
  String get calculatorServiceFeeShort => 'Service fee (up to 1%)';
  String get calculatorNetDistributable => 'Net distributable';
  String get calculatorBrokerTotalShare => 'Broker total share';
  String get calculatorYourProfitLoss => 'Your profit / loss';
  String journalTime(String time) => 'Posted · $time';
  String get viewHoldings => 'View holdings';
  String get netInvested => 'Net invested';
  String get investedLabel => 'Invested';
  String get refundedLabel => 'Refunded';
  String get resultsTitle => 'Results';
  String get postedStatementConflict =>
      'These records do not match your statement yet. Refresh before relying on them.';
  String get recordedMilestones => 'Recorded milestones';
  String get noMilestones => 'No milestones recorded for this shipment.';
  String get myShipments => 'My Shipments';
  String get shipmentTracking => 'Shipment tracking';
  String holdingEta(int days) => switch (days) {
    > 1 => 'ETA · $days days',
    1 => 'ETA · 1 day',
    0 => 'ETA · Today',
    -1 => 'Delayed · 1 day',
    _ => 'Delayed · ${-days} days',
  };
  String get noMatchingHoldings =>
      'No matching holdings in the loaded records.';
  String get noLiveShipments => 'You Don’t have any Live Shipments!';
  String listingGroup(ListingGroup group) => switch (group) {
    ListingGroup.ongoing => 'On-going',
    ListingGroup.completed => 'Completed',
  };
  String listingStatus(String status) {
    final name = switch (status) {
      'live' => 'Active',
      'completed' => 'Completed',
      'cancelled' => 'Cancelled',
      _ => 'Other',
    };
    return 'Listing status · $name';
  }
  String get portfolio => 'Portfolio';
  String get loadedPortfolioTitle => 'Holdings summary';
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
    'contribution' => 'Invested',
    'withdrawal' => 'Withdrawal',
    _ => 'Adjustment',
  };
  String equityCapitalEffective(String date) => 'Effective: $date';
  String get editAmount => 'Edit amount';
  String shipmentStage(String value) => 'Shipment stage · $value';
  String get shipmentProgress => 'Shipment progress';
  String get anotherContributionRequestIsBeing =>
      'Another investment request is being resolved. Refresh before retrying.';
  String get anotherTabIsResolvingThis =>
      'Another tab is resolving this investment. Refresh before retrying.';
  String get unableToSafelyLockThis =>
      'We couldn’t process this investment safely. Please refresh and try again.';
  String get approvedTermsChangedReviewThe =>
      'Approved terms changed. Review the investment again.';
  String get theSavedRequestIsNo =>
      'The saved request is no longer present. Refresh before making another investment.';
  String get anExistingContributionMustBe =>
      'An existing investment must be reviewed before retrying.';
  String get verificationOrPermissionsChangedRefresh =>
      'Verification or permissions changed. Refresh access before retrying.';
  String currentStageLabel(String milestone) => '$milestone, current stage';
  String currentShipmentStatus(String stage) => 'Current status: $stage';
  String get contributionConfirmed => 'Investment confirmed';
  String get fundsCommitted => 'Funds committed';
  String get theExistingContributionWasRecovered =>
      'The existing investment was recovered. It was not posted again.';
  String get viewInPortfolio => 'View in Investments';
  String get viewWallet => 'View wallet';
  String get participate => 'Invest';
  String get verificationRequired => 'Verification required';
  String get anActiveApprovedInvestorAccount =>
      'An active, approved investor account is required to invest.';
  String get participationIsNotAvailableYet =>
      'Investing is not available yet';
  String get youCanReviewTheOpportunity =>
      'You can review the opportunity. Confirmation is unavailable until investing is enabled.';
  String get unconfirmedSubmission => 'Unconfirmed submission';
  String get aPreviousRequestMayHave =>
      'A previous request may have reached the server. Retry the same investment to retrieve its result. Do not submit a different amount until it is resolved.';
  String get notConfirmed => 'Not confirmed';
  String get participationAmountUsd => 'Investment amount (\$)';
  String minimumUsdYouMayFund(String p1) =>
      'Minimum ${signedDollars(p1)}. You may fund the exact remainder if it is below the minimum.';
  String get reviewContribution => 'Review investment';
  String get approvedTermsChanged => 'Approved terms changed';
  String get editTheAmountAndReview =>
      'Edit the amount and review the current approved terms again.';
  String get savedRequest => 'Saved request';
  String get reviewYourContribution => 'Review your investment';
  String get noContributionsYet => 'Nothing invested yet';
  String get yourContribution => 'Your investment';
  String get totalContributed => 'Total invested';
  String get moreContributionReferencesAreAvailable =>
      'More investments are available.';
  String get viewListing => 'View listing';
  String get shipmentSchedule => 'Shipment schedule';
  String get theServerReportsThatThe => 'The shipment is overdue.';
  String get noShipmentProgressRecorded => 'No shipment progress recorded';
  String shipmentStageLine(String p1, String p2) => 'Shipment $p1 · $p2';
  String plannedStartDay(String p1) => 'Planned start · day $p1';
  String get remainingFunding => 'Remaining funding';
  String get legacyRequestRecoveryOnlyNo =>
      'This earlier investment request can only be checked for its status. You cannot submit a new investment with it.';
  String get yourRecordedContributions => 'Your recorded investments';
  String get yourContributionRecords => 'Your investment records';
  String currentApprovedListingStage(String p1) =>
      'Current approved listing stage · $p1';
  String get soldOrWrittenOff => 'Sold or written off';
  String get confirmedContribution => 'Confirmed investment';
  String get confirmContribution => 'Confirm investment';
  String get retrySameContribution => 'Retry same investment';
  String get quantitiesDoNotMatchTerms =>
      'These quantities are for a different version of the terms. Refresh before confirming.';
  String get walletUnavailableForParticipation => 'Your wallet is unavailable';
  String get refreshToObtainAValid =>
      'Refresh to obtain a valid dollar wallet balance before confirming.';
  String get currentFundingOrEligibilityChanged =>
      'Current funding or eligibility changed';
  String get retryUsesSavedRequest =>
      'Retrying sends your saved request unchanged.';
  String get investStepAmount => 'Step 1 of 2 · Choose your amount';
  String get investWalletBalance => 'Wallet balance';
  String get investProfitOffered => 'Profit offered';
  String get investEstStartDate => 'Est. start date';
  String get holdingInvested => 'Invested';
  String get holdingInvestedDate => 'Invested date';
  String get holdingContributionShare => 'Contribution';
  String get holdingCurrentStage => 'Current stage';
  String get holdingCostTillNow => 'Cost till now';
  String get holdingHealth => 'Health';
  String get holdingOnSchedule => 'On schedule';
  String get holdingOverdue => 'Overdue';
  String get holdingExpensesIncurred => 'Expenses incurred';
  String get holdingActualSales => 'Actual sales received';
  String get holdingActualNetProfit => 'Actual net profit';
  String get holdingEstimate => 'Estimate';
  String get holdingActual => 'Actual';
  String get holdingYourPayout => 'Your payout';
  String get holdingAwaitingSales =>
      'Actual profit is worked out once all sales are collected.';
  String get holdingBreakupUnavailable =>
      'The calculation is not available for this investment.';
  String get holdingBreakupDiffers =>
      'This working differs from your posted settlement. The posted amount is final.';
  String get scheduleCancelled => 'Cancelled';
  String get scheduleCompleted => 'Completed';
  String scheduleNow(int stage, {required bool funded}) => switch (stage) {
    0 => funded ? 'Funded · waiting to buy the goods' : 'Waiting for funding',
    1 => 'Goods purchased · waiting to be loaded',
    2 => 'Loaded · waiting to sail',
    3 => 'At sea',
    4 => 'Customs cleared · waiting to be sold',
    5 => 'Goods sold · waiting for settlement',
    _ => 'In progress',
  };
  String _days(int days) => days == 1 ? '1 day' : '$days days';
  String scheduleDelayedBy(int days) => 'Delayed by ${_days(days)}';
  String scheduleFunded(String date) => 'Funded on · $date';
  String scheduleCompletedOn(String date) => 'Completion date · $date';
  String scheduleCycle(int days) => 'Cycle · ${_days(days)}';
  String scheduleExpectedCycle(int days) => 'Expected cycle · ${_days(days)}';
  String scheduleLateBy(int days) => 'Completed ${_days(days)} late';
  String get scheduleOnTime => 'Completed on time';
  String scheduleCycleChanged(int from, int to) => to > from
      ? 'Cycle extended from $from to ${_days(to)}'
      : 'Cycle shortened from $from to ${_days(to)}';
  String scheduleOriginallyDue(String date) => 'Originally due · $date';
  String scheduleExpectedCompletion(String date) =>
      'Expected completion · $date';
  String scheduleRevisedCompletion(String date) => 'Revised completion · $date';
  String scheduleWasDue(String date) => 'Was due · $date';
  String scheduleDaysLeft(int days) => '${_days(days)} to go';
  String get scheduleDateAfterFunding =>
      'The completion date is set once funding is complete.';
  String get scheduleDatesUnavailable => 'Dates are not available.';
  String get investStepReview => 'Step 2 of 2 · Review and confirm';
  String get investResolveSaved => 'Resolve your saved request';
  String get investProcessing => 'Sending your investment';
  String get investProcessingDetail =>
      'Keep this page open. It is not confirmed until a receipt appears.';
  String get outcomeProfitLead => 'If the trade makes a profit';
  String outcomeProfit(String? pct) => pct == null
      ? 'You receive your share of the investors’ part of the net profit.'
      : 'You receive your share of the investors’ $pct% of the net profit.';
  String get outcomeLossLead => 'If the trade makes a loss';
  String get outcomeLoss =>
      'The loss is shared across the capital. You could get back less than you invested, or nothing.';
  String get calculatorCompareLoss => 'If sales are 20% below costs';
  String partialHoldings(int loaded, String? total) => total == null
      ? 'Showing $loaded investments.'
      : 'Showing $loaded of $total investments.';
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
