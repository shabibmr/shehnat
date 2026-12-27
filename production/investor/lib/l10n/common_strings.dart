
/// A recorded amount with its sign ahead of the dollar mark.
String signedDollars(String amount) =>
    amount.startsWith('-') ? r'-$' + amount.substring(1) : r'$' + amount;

/// Copy used by more than one stream, or by shared screens.
mixin CommonStrings {
  /// A recorded code such as `photo_id` as a readable label: "Photo ID".
  String recordLabel(String code) => switch (code) {
    'photo_id' => 'Photo ID',
    'proof_of_address' => 'Proof of address',
    'topup' => 'Top-up',
    'contribution' => 'Invested',
    'approved' => 'Approved',
    'pending' => 'Pending',
    'rejected' => 'Rejected',
    'returned_for_correction' => 'Returned for correction',
    'individual' => 'Individual',
    'corporate' => 'Corporate',
    _ => () {
      final words = [
        for (final word in code.split('_'))
          switch (word) { 'id' => 'ID', 'topup' => 'top-up', 'contribution' => 'invested', _ => word },
      ].join(' ');
      return words.isEmpty ? words : words[0].toUpperCase() + words.substring(1);
    }(),
  };

  String get withdrawalBalance => 'Withdrawal holds';
  String get complianceBalance => 'Compliance holds';
  String get viewActiveHoldings => 'View active holdings';
  String get viewCompletedHoldings => 'View completed holdings';
  String get viewCancelledHoldings => 'View cancelled holdings';
  String get viewPostedSettlements => 'View posted settlements';
  String postedAllocationCount(String count) => 'Posted allocations: $count';
  String milestone(int stage, String recordedAt) =>
      'Stage $stage recorded $recordedAt';
  String get home => 'Home';
  String get navAccount => 'Account';
  String get shipments => 'Shipments';
  String get wallet => 'Wallet';
  String get profile => 'Profile';
  String get refresh => 'Refresh';
  String get loading => 'Loading';
  String get retry => 'Try again';
  String get navigation => 'Main navigation';
  String get unableToLoad => 'Unable to load';
  String get loadingMore => 'Loading more records';
  String get loadMore => 'Load more';
  String get retryMore => 'Retry loading more';
  String get olderRecordsFailed =>
      'Unable to load more records. Existing records are retained. Retry or refresh.';
  String get verification => 'View verification status';
  String get amountUnavailable => 'Amount unavailable';
  String portfolioGross(String amount) =>
      'Invested · ${signedDollars(amount)}';
  String portfolioRefunded(String amount) =>
      'Recorded refunds · ${signedDollars(amount)}';
  String portfolioNet(String amount) =>
      'Net invested capital · ${signedDollars(amount)}';
  String activeHoldingCount(String count) => 'Active holdings: $count';
  String completedHoldingCount(String count) => 'Completed holdings: $count';
  String remainingStatusCount(String count) =>
      'Cancelled and other listing statuses: $count';
  String equityHistoryCount(int count) => 'Matching records: $count';
  String equityHistoryAmount(String amount) => 'Matching amount: $amount';
  String get tryTheDemo => 'Try Demo';
  String get demoInvitationTitle => 'Your first trade awaits.';
  String get demoInvitationBody => 'Explore with \$50,000 in virtual funds.';
  String demoFundedPercent(String percent) => '$percent% funded';
  String get exitDemo => 'Exit demo';
  String equityDashboardCount(int count, bool more) =>
      "Distributions: $count${more ? '+' : ''}";
  String equityDashboardAmount(String amount) => 'Amount: $amount';
  String equityCapitalBalanceAmount(String amount) =>
      'Recorded capital balance: $amount';
  String get clearFilters => 'Clear filters';
  String get back => 'Back';
  String get noPostedSettlements => 'No posted settlements';
  String get productionSignInIsNot => 'Sign-in is not available yet.';
  String get signInWithGoogleTo =>
      'Sign in with Google to check registration eligibility.';
  String get shareholderListing => 'Shareholder Listing';
  String get dealBrokerDepositWaived => 'Deal Broker deposit waived';
  String get depositWaived => 'Deposit waived';
  String get collectionInformationUnavailable =>
      'Collection information unavailable.';
  String expires(String value) => 'Expires: $value';
  String transferReference(String value) => 'Transfer reference: $value';
  String availableBalance(String value) => 'Available balance · $value';
  String allocation(String value) => 'Allocation: $value';
  String contribution(String value) => 'Invested: $value';
  String delivered(String value) => 'Delivered: $value';
  String treasuryStandInUsd(String value) =>
      'Platform contribution · ${signedDollars(value)}';
  String fundingTargetUsd(String value) => 'Funding target · ${signedDollars(value)}';
  String withdrawalHoldsUsd(String value) =>
      'Withdrawal holds · ${signedDollars(value)}';
  String complianceHoldsUsd(String value) =>
      'Compliance holds · ${signedDollars(value)}';
  String holdingsShown(String value) => 'Holdings shown: $value';
  String contributionReference(String value) =>
      'Invested reference: $value';
  String walletDebitUsd(String value) => 'Wallet debit · ${signedDollars(value)}';
  String collectionStatus(String value) => 'Collection status · $value';
  String get exploreOpportunities => 'Explore Opportunities';
  String stage(String value) => 'Stage $value';
  String get pdfAndImages => 'PDF and images';
  String get addFunds => 'Add funds';
  String usdAmount(String p1) => signedDollars(p1);
  String get withdraw => 'Withdraw';
  String postedCapitalUsd(String p1) => 'Posted capital · ${signedDollars(p1)}';
  String postedProfitLossUsd(String p1) =>
      'Posted profit / loss · ${signedDollars(p1)}';
  String recordedPayoutUsd(String p1) => 'Recorded payout · ${signedDollars(p1)}';
  String capitalUsd(String p1) => 'Capital · ${signedDollars(p1)}';
  String profitLossUsd(String p1) => 'Profit / loss · ${signedDollars(p1)}';
  String get reviewTheCurrentFundingLimits =>
      'Review the current funding limits before confirming.';
  String get notifications => 'Notifications';
  String get companionUnavailable =>
      'Account information could not be verified. Refresh before relying on this overview.';
  String get companionVerification => 'Complete your KYC to start investing.';
  String get companionReview =>
      'Verification is under review. Check the application for the current decision.';
  String get companionCorrection =>
      'The application requires corrections before review can continue.';
  String get companionRestricted =>
      'Account restrictions apply. Check the current verification record.';
  String get companionStatusAction => 'View your verification';
  String get homeOpenHolding => 'View recorded holding';
  String get homeContributionLabel => 'Invested after refunds';
  String get homeGrossLabel => 'Invested';
  String get homeRefundLabel => 'Recorded refunds';
  String get homeActiveTitle => 'Active holdings';
  String get homeNoActiveLoaded => 'No active holdings.';
  String get homeNoSettlementSchedule =>
      'A settlement date has not been confirmed.';
  String get homeOperationalDateUnavailable =>
      'Operational completion date unavailable.';
  String homeOperationalDate(String date) =>
      'Expected operational completion: $date';
  String homeStage(int stage) => switch (stage) {
    0 => 'Funding open',
    1 => 'Goods purchased',
    2 => 'Loaded',
    3 => 'At sea',
    4 => 'Customs cleared',
    5 => 'Goods sold',
    6 => 'Settled',
    _ => 'Stage $stage',
  };
  String get homePostedProfit => 'Posted profit / loss';
  String get homePostedCapital => 'Posted capital';
  String get homePostedPayout => 'Recorded allocation payout';
  String get navExplore => 'Explore';
  String get navInvestments => 'Investments';
  String get navYou => 'You';
  String get kycSingleEvidenceSelected => 'Uploaded';
  String get kycReviewPending => 'Review still required';
  String get kycEvidenceMissing => 'Not uploaded';
  String get kycEvidenceGuide => 'Upload a PDF, JPEG or PNG up to 5 MB.';
  String get kycFilePicking => 'Selecting and checking file';
  String get kycProcessing => 'Processing request. Await the recorded result.';
  String get kycFinancialGuide =>
      'Tell us your occupation and source of funds. Never enter passwords or card details.';
  String get kycAddressGuide =>
      'Use your current residential address and country of residence. Optional fields are marked.';
  String get kycPersonalGuide =>
      'Enter the personal details requested by your identity application. Review the exact details before submitting.';
  String get kycLegalEnglish => 'Published language: English';
  String get kycNoValue => 'Not provided';
  String get kycSelectedForSubmission => 'Selected for this submission';
  String get kycContinueApplication => 'Continue identity application';
  String get kycCorrectApplication => 'Correct your application';
  String get kycOpenStatus => 'View verification status';
  String get login => 'Login';
  String get welcomeSubtitle =>
      'Back real container exports and share in the profit.';
  String get orDivider => 'or';
  String get shehnat => 'Shehnat';
  String standInShareOfFunding(String p1) =>
      'Stand-in share of funding target · $p1';
  String minimumParticipationUsd(String p1) =>
      'Minimum participation · ${signedDollars(p1)}';
  String get availableWalletBalance => 'Available wallet balance';
  String netContributedCapitalUsd(String p1) =>
      'Net invested capital · ${signedDollars(p1)}';
  String holdingsWithOtherListingStatuses(String p1) =>
      'Holdings with other listing statuses: $p1';
  String get noOpportunitiesAvailable => 'No opportunities available';
  String get browseShipmentsShortcut => 'Browse shipments';
  String get openPortfolioShortcut => 'Open portfolio';
  String investorShareOfNetProfit(String p1) =>
      'Investor share · $p1% of net profit allocated across invested capital';
  String expectedSaleProceedsUsd(String p1) =>
      'Expected sale proceeds · ${signedDollars(p1)}';
  String labelUsdAmount(String p1, String p2) => '$p1 · ${signedDollars(p2)}';
  String availableWalletBalanceUsd(String p1) =>
      'Available wallet balance · ${signedDollars(p1)}';
  String remainingFundingUsd(String p1) => 'Remaining funding · ${signedDollars(p1)}';
  String get iHaveReviewedTheTerms =>
      'I have reviewed the terms and understand that capital is at risk.';
  String contributedUsd(String p1) => 'Invested · ${signedDollars(p1)}';
  String collectionClosed(String p1) => 'Collection closed · $p1';
  String expectedShipmentSaleUsd(String p1) =>
      'Expected shipment sale · ${signedDollars(p1)}';
  String confirmedShipmentInvoiceUsd(String p1) =>
      'Confirmed shipment invoice · ${signedDollars(p1)}';
  String recordedShipmentReceiptsUsd(String p1) =>
      'Recorded shipment receipts · ${signedDollars(p1)}';
  String approvedShipmentShortfallUsd(String p1) =>
      'Approved shipment shortfall · ${signedDollars(p1)}';
  String outstandingShipmentCollectionUsd(String p1) =>
      'Outstanding shipment collection · ${signedDollars(p1)}';
  String get recordedRefunds => 'Recorded refunds';
  String recordedPaidExpensesUsd(String p1) =>
      'Recorded paid expenses · ${signedDollars(p1)}';
  String recordedReceivedSalesUsd(String p1) =>
      'Recorded received sales · ${signedDollars(p1)}';
  String get withdrawalsRestricted => 'Withdrawals restricted';
  String get fundingTarget => 'Funding target';
  String get dealAmount => 'Deal Amount (total planned trade cost)';
  String get startingInvestor => 'Starting Investor';
  String get investorCouldNotStartCheck =>
      'Investor could not start. Check your connection and try again.';
  String get thisInvestorBuildIsUnavailable =>
      'The app is unavailable. Contact support.';
  String get welcome => 'Welcome';
  String get register => 'Register';
  String get shipmentDetail => 'Shipment detail';
  String get investmentDetail => 'Investment detail';
  String get returnedForCorrection => 'Returned for correction';
  String get rejected => 'Rejected';
  String ledger(String p1) => 'Reference $p1';
  String get verified => 'Verified';
  String get signInToContinue => 'Sign in to continue.';
  String shareholderReserveSplit(String shareholder, String reserve) =>
      'Shareholder / Reserve split of treasury profit · $shareholder / $reserve';
  String get portfolioSummary => 'Portfolio summary';
  String get minimumParticipation => 'Minimum participation';
  String participationAmountUsdTitle(String p1) =>
      'Participation amount · ${signedDollars(p1)}';
  String get awaitingConfirmedSale => 'Awaiting confirmed sale';
  String get awaitingPayment => 'Awaiting payment';
  String get partiallyCollected => 'Partially collected';
  String get fullyPaid => 'Fully paid';
  String get shortfallUnderReview => 'Shortfall under review';
  String get approvedShortfallRecorded => 'Approved shortfall recorded';
  String get writtenOff => 'Written off';
  String get partlyWrittenOff => 'Partly written off';
  String get yourSessionHasExpiredSign =>
      'Your session has expired. Sign in again.';
  String get anApprovedInvestorAccountIs =>
      'An approved investor account is required. Check your verification status.';
  String get thisListingIsUnavailableOr =>
      'This listing is unavailable or you do not have access.';
  String get selectAnExactHoldingRevision =>
      'Select an exact holding revision or contact support before relying on its totals.';
  String get financialRecordsChangedWhileLoading =>
      'Financial records changed while loading older pages. Refresh to obtain a consistent view.';
  String get yourWalletIsNotAvailable =>
      'Your wallet is not available yet. Complete verification or contact support.';
  String get participationUnavailableNoConfirmation =>
      'Investing is not available yet. No new confirmation was received.';
  String get theApprovedTermsChangedRefresh =>
      'The approved terms changed. Refresh and review the current terms before a new investment.';
  String get thisOlderRequestHasNo =>
      'This earlier request could not be verified. Please contact support before investing again.';
  String get theSavedRequestDoesNot =>
      'The saved request does not match the recorded investment. Contact support to reconcile it.';
  String get theContributionCouldNotBe =>
      'The investment could not be accepted. Check your balance, remaining funding and account eligibility.';
  String get tooManyRequestsWaitA =>
      'Too many requests. Wait a moment before trying again.';
  String get weCouldNotConfirmThe =>
      'We could not confirm the request. Please try again.';
  String get weCouldNotLoadOr =>
      'We could not load or confirm this request. Check your connection and try again.';
  String get enterAPositiveAmountWithin =>
      'Enter a positive amount within the supported request limit.';
  String get theAmountExceedsYourAvailable =>
      'The amount exceeds your available wallet balance.';
  String get theAmountExceedsTheRemaining =>
      'The amount exceeds the remaining funding.';
  String get meetTheMinimumParticipationAmount =>
      'Meet the minimum investment amount, or fund the exact remaining balance.';
  String get asOf => 'As of';
  String get yes => 'Yes';
  String get no => 'No';
  String get enterAUsdAmountWithUpTo =>
      'Enter a dollar amount with up to two decimal places.';
  String screenTitle(String id) => switch (id) {
    'AUTH-02' => 'Welcome',
    'AUTH-03' => 'Login',
    'REG-01' => 'Register',
    'REG-04' => 'KYC documents',
    'REG-12' => 'KYC status',
    'DASH-01' => 'Home',
    'SHP-01' => 'Shipments',
    'SHP-03' => 'Shipment detail',
    'SHP-11' => 'Invest',
    'INV-01' => 'My Shipments',
    'INV-03' => 'Investment detail',
    'WAL-01' => 'Wallet',
    'WAL-02' => 'Add funds',
    'WAL-04' => 'Bank accounts',
    'WAL-05' => 'Withdraw',
    'PROF-01' => 'Account',
    'PROF-02' => 'Notifications',
    'PROF-04' => 'Activity',
    'PROF-05' => 'Settings',
    'PROF-06' => 'Personal details',
    'PROF-07' => 'Account statement',
    'PROF-08' => 'My trades',
    'PROF-09' => 'Gains and losses report',
    'PROF-10' => 'Profit and loss account statement',
    'EQ-01' => 'Equity',
    'EQ-07' => 'Treasury profit',
    'EQ-04' => 'Equity capital',
    _ => id,
  };
  String screenPurpose(String id) => switch (id) {
    'AUTH-02' => 'Sign in or create your account.',
    'AUTH-03' => 'Sign in with Google to continue.',
    'REG-01' => 'Create your investor account.',
    'REG-04' => 'Upload your identity and address documents.',
    'REG-12' => 'Your verification status.',
    'DASH-01' => 'Your investments at a glance.',
    'SHP-01' => 'Browse shipments open for funding.',
    'SHP-03' => 'Figures, funding progress and terms.',
    'SHP-11' => 'Enter an amount and review the terms.',
    'INV-01' => 'Your holdings and settlements.',
    'INV-03' => 'Progress and returns for this holding.',
    'WAL-01' => 'Your balance and transactions.',
    'WAL-02' => 'Your payment requests.',
    'WAL-04' => 'The bank accounts you can be paid to.',
    'WAL-05' => 'Withdraw to a verified bank account.',
    'PROF-01' => 'Your details, verification and notifications.',
    'PROF-02' => 'Your notifications.',
    'PROF-04' => 'Your recent activity.',
    'PROF-05' => 'Appearance and balance display preferences.',
    'PROF-06' => 'Your profile and verified identity details.',
    'PROF-07' => 'Your wallet balance and dated statement.',
    'PROF-08' => 'Your investments and holdings.',
    'PROF-09' => 'Per-trade posted gains and losses.',
    'PROF-10' => 'Account-level profit and loss summary statement.',
    'EQ-01' => 'Your shareholder information.',
    'EQ-07' => 'Your profit distributions.',
    'EQ-04' => 'Your capital balance and history.',
    _ => '',
  };
  String fundingTargetUsd2(String a) => 'Funding target · ${signedDollars(a)}';
  String expectedListingMarginUsd(String a) =>
      'Expected listing margin · ${signedDollars(a)}';
  String approvedOriginCountry(String a) => 'Approved origin country · $a';
  String approvedDestinationCountry(String a) =>
      'Approved destination country · $a';
  String productCategoryReference(String a) =>
      'Product category reference · $a';
  String get shipmentQuantities => 'Shipment quantities';
  String shipmentNumber(String a) => 'Shipment $a';
  String get noQuantitiesRecorded => 'No quantities recorded.';
  String get noQuantitiesRecordedForThisShipment =>
      'No quantities recorded for this shipment.';
  String expectedCostUsd(String a) => 'Expected cost · ${signedDollars(a)}';
  String expectedSaleUsd(String a) => 'Expected sale · ${signedDollars(a)}';
  String recordedPaidExpensesUsd2(String a) =>
      'Recorded paid expenses · ${signedDollars(a)}';
  String recordedReceivedSalesUsd2(String a) =>
      'Recorded received sales · ${signedDollars(a)}';
  String stageRecorded(String a, String b) => 'Stage $a recorded $b';
  String created(String a) => 'Created: $a';
  String get cardProfitShare => 'profit share';
  String get kycTitle => 'Complete your KYC';
  String get kycBody => 'Verify your identity to use this.';
  String get kycAction => 'Complete KYC';
  String get kycReviewTitle => 'KYC under review';
  String get kycReviewBody => 'This opens once your KYC is approved.';
  String get kycViewStatus => 'View status';
  String get kycUpdateTitle => 'Update your KYC';
  String get kycUpdateBody => 'Some details need changes before approval.';
  String get kycUpdateAction => 'Update KYC';
  String get kycCheckTitle => 'KYC not approved';
  String get kycCheckBody => 'Check your KYC status for details.';
  String get homeAvailable => 'Available';
  String homeProfitShare(String pct) => '$pct% profit share';
}
