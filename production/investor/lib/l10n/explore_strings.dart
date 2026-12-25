
/// Copy used only by the explore screens.
mixin ExploreStrings {
  String demoCycleDays(int days) => '$days days';
  String get all => 'All';
  String get searchAndFilters => 'Search and filters';
  String get moreMatchingOpportunitiesAreAvailable =>
      'More matching opportunities are available.';
  String shipmentTitle(int number) => 'Shipment $number';
  String get viewOpportunity => 'View opportunity';
  String get searchOpportunities => 'Search opportunities';
  String get refreshToRetryShipmentDiscovery =>
      'Refresh to retry shipment discovery.';
  String opportunitiesShown(String p1) => '$p1 opportunities shown';
  String get unableToLoadMoreOpportunities =>
      'Unable to load more opportunities. Retry or refresh.';
  String get opportunityDetails => 'Opportunity details';
  String get fundingOverview => 'Funding overview';
  String get fundingProgressRoundedDown => 'Funded';
  String get fundingProgressUnavailable => 'Funding progress unavailable';
  String get participationTerms => 'Participation terms';
  String plannedCycleDaysAfterFull(String p1) =>
      'Planned cycle · $p1 days after full funding';
  String dealBrokerDepositOfThe(String p1) =>
      'Deal Broker deposit · $p1% of the funding target';
  String get understandTheRisk => 'Understand the risk';
  String get expectedFiguresAreProjectionsNot =>
      'Expected figures are projections, not guaranteed outcomes. Capital is at risk. Fees and profit or loss allocation follow the listing’s approved financial rules.';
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
      'New contributions require verified account eligibility. Existing review and recovery remain available.';
  String get category => 'Category';
  String get originCountry => 'Origin country';
  String get destinationCountry => 'Destination country';
  String get noMatchingOpportunities => 'No matching opportunities';
  String get refreshOrChangeYourFilters => 'Refresh or change your filters.';
  String get fundingUnavailable => 'Funding unavailable';
  String get fundingOpen => 'Funding open';
  String get opportunityRouteUnavailable => 'Trade route unavailable';
  String get opportunityCapitalAtRisk => 'Capital is at risk.';
  String get fundsRaised => 'Funds raised';
  String get retryMoreOpportunities => 'Retry more opportunities';
  String get loadMoreOpportunities => 'Load more opportunities';
  String productCategory(String a) => 'Product category · $a';
  String get shareholderListing2 => 'Shareholder Listing';
  String get depositWaived2 => 'Deposit waived';
  String get expectedSaleMinusExpectedCost =>
      'For the whole shipment, not your return.';
  String listingReference(String a) => 'Listing reference: $a';
  String get projectedSaleProceedsAreFor =>
      'Expected sale proceeds are for the whole shipment, not your payout.';
  String get brokerDepositRequirementWaived =>
      'Broker deposit requirement waived';
  String moreQuantities(int n) => '+$n more';
  String get currentOperationalShipmentPlan =>
      'Current operational shipment plan';
  String currentOperationalStage(String a) => 'Current operational stage · $a';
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
  String get overviewMinimum => 'Minimum';
  String get overviewProfitShare => 'Investor profit share';
  String get overviewCycle => 'Cycle';
  String get cardTarget => 'Target';
  String get cardMinimum => 'Minimum';
  String get cardMargin => 'Est. margin';
  String fundedOfDeal(String funded, String deal) => 'Funded: $funded/$deal';
  String tradeStartEta(int days) => switch (days) {
    0 => 'ETA today',
    1 => 'ETA 1 day',
    _ => 'ETA $days days',
  };
  String tradeStartsIn(int days) => switch (days) {
    0 => 'Trade starts today',
    1 => 'Trade starts in 1 day',
    _ => 'Trade starts in $days days',
  };
  String dealAmountShort(String amount) => 'Deal $amount';
  /// Shortens a long country name on small cards; screen readers get it whole.
  String shortCountry(String name) =>
      name == 'United Arab Emirates' ? 'UAE' : name;
  String cycleDaysValue(String days) => '$days days';
  String get cardFrom => 'From';
  String get cardTo => 'To';
}
