
/// Copy used only by the explore screens.
mixin ExploreStrings {
  String demoCycleDays(int days) => '$days days';
  String get all => 'All';
  String get searchAndFilters => 'Search and filters';
  String shipmentTitle(int number) => 'Shipment $number';
  String get viewOpportunity => 'View opportunity';
  String get searchOpportunities => 'Search opportunities';
  String get refreshToRetryShipmentDiscovery =>
      'Refresh to retry shipment discovery.';
  String get unableToLoadMoreOpportunities =>
      'Unable to load more opportunities. Retry or refresh.';
  String get opportunityDetails => 'Opportunity Details';
  String get dealAmountTitle => 'Deal Amount';
  String get dealStructure => 'Deal structure';
  String get estSales => 'Est Sales';
  String get estMargin => 'Est Margin';
  String get financialsTradeEstimate => 'Trade Estimate';
  String get financialsEstimatedSales => 'Estimated Sales';
  String get financialsEstimatedNetProfit => 'Estimated Net Profit';
  String get financialsProfitBreakdown => 'Profit Breakdown';
  String get financialsGrossProfit => 'Gross Profit';
  String get financialsEstimatedServiceFee => 'Estimated Service Fee';
  String get financialsNetProfit => 'Net Profit';
  String get financialsProfitSharing => 'Profit Share Offered';
  String get financialsInvestorShare => 'Investor Share';
  String get financialsBrokerShare => 'Broker Share';
  String get financialsFundingAndSettlement => 'Funding & Settlement';
  String get financialsBrokersContribution => "Broker's Contribution";
  String get financialsInvestorsContribution => 'Investors contribution';
  String get financialsInvestmentReceived => 'Investment Received';
  String financialsDuration(int days) => '(Duration : $days days)';
  String get financialsSettlement => 'Settlement';
  String get financialsSettlementTerms =>
      'After confirmed receipts and reconciliation';
  String get opportunityTabOverview => 'Overview';
  String get opportunityTabStages => 'Stages';
  String get opportunityTabFinancials => 'Financials';
  String get opportunityTabCalculator => 'Calculator';
  String get shipmentStagesTitle => 'Shipment stages';
  String estimatedStageDate(String date) => 'Est. $date';
  String get stageDatePending => 'Est. pending';
  String get fundingProgressRoundedDown => 'Funded';
  String get fundingProgressUnavailable => 'Funding progress unavailable';
  String get howItsWorkedOut => 'How it’s worked out';
  String fundedOfTotal(String funded, String total) =>
      '$funded of $total funded';
  String brokerDepositShare(String percent) =>
      'Required broker deposit ($percent%)';
  String get discoveryRefreshFailed =>
      'Refresh failed. Previously loaded opportunities may be out of date.';
  String get invest => 'Invest';
  String get fundingFull => 'Funding is full.';
  String get fundingExpired => 'The funding period has expired.';
  String get fundingCancelled => 'This opportunity was cancelled.';
  String get fundingSold => 'Goods have been sold; funding is closed.';
  String get fundingClosed => 'Funding is closed.';
  String get investmentReviewOnly => 'Review or recover investment';
  String get investmentReviewOnlyHint =>
      'A new amount can be invested only with a verified account. Existing review and recovery remain available.';
  String get category => 'Category';
  String get originCountry => 'Origin country';
  String get destinationCountry => 'Destination country';
  String get noMatchingOpportunities => 'No matching opportunities';
  String get refreshOrChangeYourFilters => 'Refresh or change your filters.';
  String get fundingUnavailable => 'Funding unavailable';
  String get fundingOpen => 'Funding open';
  String get opportunityRouteUnavailable => 'Trade route unavailable';
  String get fundsRaised => 'Funds raised';
  String get retryMoreOpportunities => 'Retry more opportunities';
  String get loadMoreOpportunities => 'Load more opportunities';
  String get shareholderListing2 => 'Shareholder Listing';
  String get depositWaived2 => 'Deposit waived';
  String get brokerDepositRequirementWaived =>
      'Broker deposit requirement waived';
  String moreQuantities(int n) => '+$n more';
  String originalPlannedCycleDays2(String a) =>
      'Original planned cycle · $a days';
  String effectivePlannedCycleDays2(String a) =>
      'Effective planned cycle · $a days';
  String get fundingBasedShipmentForecastUnavailable =>
      'Funding-based shipment forecast unavailable.';
  String recordedFundingTime2(String a) => 'Recorded funding time · $a';
  String expectedOperationalCompletion(String a) =>
      'Expected operational completion · $a';
  String get theServerReportsTheOperational => 'The shipment is overdue.';
  String get noShipmentMilestonesReturned => 'No shipment milestones returned.';
  String shipmentStage2(String a, String b) => 'Shipment $a · $b';
  String plannedStartDay2(String a) => 'Planned start · day $a';
  String get noRecordedMilestonesForThis =>
      'No recorded milestones for this shipment.';
  String get overviewRemaining => 'Remaining';
  String get overviewProduct => 'Product';
  String get overviewQuantity => 'Quantity';
  String get overviewSource => 'Source';
  String get overviewDestination => 'Destination';
  String get overviewStartDate => 'Start date';
  String get overviewCompletionDate => 'Completion date';
  String get overviewDateNotSet => 'Not set';
  String get overviewDealAmount => 'Deal amount';
  String get overviewSalesAmount => 'Sales amount';
  String get overviewRemainingFunding => 'Remaining funding';
  String get overviewProfitShareOffer => 'Profit share offer';
  String get overviewProfitShare => 'Investor profit share';
  String fundedOfDeal(String funded, String deal) => 'Funded: $funded/$deal';
  String tradeStartEta(int days) => switch (days) {
    0 => 'Funding ETA today',
    1 => 'Funding ETA 1 day',
    _ => 'Funding ETA $days days',
  };
  String tradeStartsIn(int days) => switch (days) {
    0 => 'Funding ETA today',
    1 => 'Funding ETA in 1 day',
    _ => 'Funding ETA in $days days',
  };
  String get sortOpportunities => 'Sort';
  String get sortNewest => 'Newest';
  String get sortByCycle => 'Cycle';
  String dealAmountShort(String amount) => 'Deal $amount';
  /// Shortens a long country name on small cards; screen readers get it whole.
  String shortCountry(String name) =>
      name == 'United Arab Emirates' ? 'UAE' : name;
  String cycleDaysValue(String days) => '$days days';
  String get cardFrom => 'From';
  String get cardTo => 'To';
}
