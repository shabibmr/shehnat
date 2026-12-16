import 'investor_strings.dart';

/// Structured information labels share the Investor locale boundary.
/// English only, consistent with InvestorStrings' supported locale policy.
extension InvestorInformationStrings on InvestorStrings {
  String get infoNetCapital => 'Net contributed capital';
  String get infoContributions => 'Recorded contributions';
  String get infoActiveHoldings => 'Active holdings';
  String get infoCompletedHoldings => 'Completed holdings';
  String get infoOtherHoldings => 'Holdings with other listing statuses';
  String get infoCompletionWarning => 'Operational completion below is not a settlement or payment date.';
  String get infoCompletionUnavailable => 'Operational completion date unavailable.';
  String get infoExpectedMargin => 'Expected listing margin';
  String get infoApprovedOrigin => 'Approved origin country';
  String get infoApprovedDestination => 'Approved destination country';
  String get infoInvestorProfitShare => 'Investor share of net profit';
  String get infoProfitShareScope => 'Allocated across contributions';
  String get infoPlannedCycle => 'Planned cycle after full funding';
  String get infoExpectedProceeds => 'Expected sale proceeds';
  String get infoCurrentTarget => 'Current target';
  String get infoCurrentRaised => 'Current net raised';
  String get infoCurrentRemaining => 'Current remaining';
  String get infoTreasuryStandIn => 'Required Treasury stand-in';
  String get infoBrokerDeposit => 'Required broker deposit';
  String get infoProductCategory => 'Product category reference';
  String get infoExpectedCost => 'Expected cost';
  String get infoExpectedSale => 'Expected sale';
  String get infoPaidExpenses => 'Recorded paid expenses';
  String get infoReceivedSales => 'Recorded received sales';
  String get infoContributionReference => 'Contribution reference';
  String get infoWalletDebit => 'Wallet debit';
  String get infoRequestedWalletDebit => 'Requested wallet debit';
  String get infoRecordedPayout => 'Recorded payout';
  String get infoPostedCapital => 'Posted capital';
  String get infoPostedProfitLoss => 'Posted profit / loss';
  String get infoPostedAllocations => 'Posted allocations';
  String infoOperationalCompletion(String date) => 'Operational completion · $date';
  String get infoAccountHoldings => 'Account holdings';
  String get infoLoadedHoldings => 'Holdings shown';
  String get infoCancelledOtherHoldings => 'Cancelled and other listing statuses';
  String get infoCapital => 'Capital';
  String get infoProfitLoss => 'Profit / loss';
  String get infoContributed => 'Contributed';
  String get infoExpectedShipmentSale => 'Expected shipment sale';
  String get infoConfirmedShipmentInvoice => 'Confirmed shipment invoice';
  String get infoRecordedShipmentReceipts => 'Recorded shipment receipts';
  String get infoApprovedShipmentShortfall => 'Approved shipment shortfall';
  String get infoOutstandingShipmentCollection => 'Outstanding shipment collection';
  String get infoShipmentCollection => 'Shipment collection';
  String get infoOperationalAmounts => 'Shipment-wide recorded amounts';
  String get infoVisibleHoldings => 'Holdings matching this filter';
  String infoVisibleCount(int visible, int loaded) => '$visible of $loaded loaded holdings';
}
