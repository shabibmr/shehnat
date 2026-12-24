import 'package:shehnat_investor/features/activity/domain/account_event.dart';
import 'package:shehnat_investor/features/portfolio/domain/listing_group.dart';
import 'package:material_ui/material_ui.dart';

/// Common application copy, separated from widgets for future translation.
/// English is the only supported locale until complete reviewed translations
/// (including legal and financial copy) are available.
String _dollar(String amount) =>
    amount.startsWith('-') ? r'-$' + amount.substring(1) : r'$' + amount;

class InvestorStrings {
  const InvestorStrings();
  static InvestorStrings of(BuildContext context) =>
      Localizations.of<InvestorStrings>(context, InvestorStrings) ??
      const InvestorStrings();
  static const delegate = _InvestorStringsDelegate();
  static const brandTitle = 'Shehnat Halal Investments';

  String get calculatorTitle => 'Investment calculator';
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
  String get periodBalances => 'Wallet balances for this period';
  String get openingBalance => 'Opening balance';
  String get postedCredits => 'Credits';
  String get postedDebits => 'Debits';
  String get closingBalance => 'Closing balance to date';
  String get separateHolds => 'On hold';
  String get withdrawalBalance => 'Withdrawal holds';
  String get complianceBalance => 'Compliance holds';
  String get totalsUnavailable => 'Balances for this period are unavailable.';
  String get fromDay => 'From date (UTC)';
  String get throughDay => 'Through date (UTC, inclusive)';
  String get invalidPeriod =>
      'Enter both dates in YYYY-MM-DD order, with the earlier date first, or leave both blank.';
  String appliedPeriod(String from, String through) =>
      'Posted from $from through $through UTC';
  String get journalDetails => 'Transaction details';
  String journalTime(String time) => 'Posted · $time';
  String journalCode(String code) => 'Ledger code · $code';
  String journalDirection(int sign) => switch (sign) {
    -1 => 'Wallet debit',
    1 => 'Wallet credit',
    _ => 'No net wallet change',
  };

  String get recentAccountActivity => 'Recent account activity';
  String get emptyActivity => 'No account activity yet';
  String activityLabel(AccountEventKind kind) => switch (kind) {
    AccountEventKind.wallet => 'Wallet entry posted',
    AccountEventKind.topUpRequest => 'Top-up requested',
    AccountEventKind.withdrawalRequest => 'Withdrawal requested',
    AccountEventKind.inbox => 'Inbox notification delivered',
  };
  String get listingFilter => 'Filter by listing status';
  String get viewActiveHoldings => 'View active holdings';
  String get viewCompletedHoldings => 'View completed holdings';
  String get viewCancelledHoldings => 'View cancelled holdings';
  String get viewPostedSettlements => 'View posted settlements';
  String get viewHoldings => 'View holdings';
  String get postedStatementTitle => 'Posted settlement summary';
  String postedAllocationCount(String count) => 'Posted allocations: $count';
  String get postedStatementConflict =>
      'These records do not match your statement yet. Refresh before relying on them.';
  String get approvedScheduleChange => 'The shipment schedule was updated.';
  String get recordedMilestones => 'Recorded milestones';
  String get noMilestones => 'No milestones recorded for this shipment.';
  String milestone(int stage, String recordedAt) =>
      'Stage $stage recorded $recordedAt';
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

  String get home => 'Home';
  String get shipments => 'Shipments';
  String get portfolio => 'Portfolio';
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
  String get consentHistoryTitle => 'Accepted legal documents';
  String get consentHistoryFailed => 'Unable to load consent history.';
  String get consentHistoryEmpty => 'No recorded acceptance receipts.';
  String get consentHistoryMoreFailed =>
      'Unable to load more receipts. Retry or refresh.';
  String get consentHistoryLoadMore => 'Load more acceptance receipts';
  String get consentHistoryRefresh => 'Refresh consent history';
  String consentReceiptTitle(String code, String revision) =>
      '$code — revision $revision';
  String consentAccepted(String instant) => 'Accepted $instant';
  String get reviewCommentsTitle => 'Review comments';
  String get reviewCommentsFailed => 'Unable to load review comments.';
  String get reviewCommentsEmpty => 'No shared review comments.';
  String get reviewCommentsMoreFailed =>
      'Unable to load more comments. Retry or refresh.';
  String get reviewCommentsLoadMore => 'Load more review comments';
  String get reviewCommentsRefresh => 'Refresh review comments';
  String get reviewCommentsHide => 'Hide review comments';
  String get commentAuthorYou => 'You';
  String get commentAuthorTeam => 'Review team';
  String get amountUnavailable => 'Amount unavailable';
  String get viewAllHoldings => 'View all holdings';
  String get accountPortfolioTitle => 'Account-wide portfolio summary';
  String get loadedPortfolioTitle => 'Loaded holdings summary';
  String portfolioGross(String amount) =>
      'Recorded contributions · ${_dollar(amount)}';
  String portfolioRefunded(String amount) =>
      'Recorded refunds · ${_dollar(amount)}';
  String portfolioNet(String amount) =>
      'Net contributed capital · ${_dollar(amount)}';
  String accountHoldingCount(String count) => 'Account holdings: $count';
  String loadedHoldingCount(int count) => 'Holdings shown: $count';
  String activeHoldingCount(String count) => 'Active holdings: $count';
  String completedHoldingCount(String count) => 'Completed holdings: $count';
  String remainingStatusCount(String count) =>
      'Cancelled and other listing statuses: $count';
  String get portfolioScope => 'Your contributions after refunds.';
  String get equityHistoryAnyDate => 'Any date';
  String equityHistoryFrom(String date) => 'From: $date';
  String equityHistoryThrough(String date) => 'Through: $date';
  String get equityHistoryClear => 'Clear dates';
  String equityHistoryCount(int count) => 'Matching records: $count';
  String equityHistoryAmount(String amount) => 'Matching amount: $amount';
  String get equityHistoryNoMatches =>
      'No matching records. Load more to search older ones.';
  String get equityTitle => 'Equity';
  String get tryTheDemo => 'Try Demo';
  String get demoInvitationTitle => 'Your first trade awaits.';
  String get demoInvitationBody => 'Explore with \$50,000 in virtual funds.';
  String get demoMode => 'Demo Mode';
  String get demoModeDescription => 'Practice with virtual money';
  String demoCycleDays(int days) => '$days days';
  String demoFundedPercent(String percent) => '$percent% funded';
  String get exitDemo => 'Exit demo';
  String get resetDemo => 'Reset demo';
  String get resetDemoWarning =>
      'This deletes all demo data on this device and starts again.';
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
  String equityDashboardCount(int count, bool more) =>
      "Distributions: $count${more ? '+' : ''}";
  String equityDashboardAmount(String amount) => 'Amount: $amount';
  String get equityDashboardPartial => 'Load more to see older distributions.';
  String get equityCapitalBalance => 'Capital balance and history';
  String get equityCapitalTitle => 'Equity capital';
  String get equityCapitalPurpose => 'Your capital with Shehnat.';
  String equityCapitalBalanceAmount(String amount) =>
      'Recorded capital balance: $amount';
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
  String get unableToLoadCurrentLegal =>
      'Unable to load current legal documents.';
  String get requiredLegalDocumentsAreUnavailable =>
      'Legal documents are unavailable, so you cannot submit yet.';
  String get refreshLegalDocuments => 'Refresh legal documents';
  String get selectAPdfJpegOr => 'Select a PDF, JPEG or PNG file up to 5 MiB.';
  String get applicationSubmittedAwaitTheReview =>
      'Application submitted. Await the review decision.';
  String get submissionIsNotApprovalRefresh =>
      'Submission is not approval. Refresh verification status for the current decision.';
  String get legalDocumentsUnavailableBlocked =>
      'Legal documents are unavailable, so you cannot submit yet.';
  String get verifyAllDetailsEvidenceAnd =>
      'Verify all details, evidence and accepted revisions before submitting. Submission does not approve your account.';
  String get viewReviewComments => 'View review comments';
  String get paymentRequestHistory => 'Payment request history';
  String get showingTheLatest50Requests =>
      'Showing the latest 50 requests only.';
  String get proofIsWithStaff => 'We are checking your proof.';
  String get allDirections => 'All directions';
  String get applyFilters => 'Apply filters';
  String get clearFilters => 'Clear filters';
  String get noBankAccountsAddedYet => 'No bank accounts added yet.';
  String get correctTheDetailsBelowAnd =>
      'Correct the details below and upload fresh proof to resubmit for verification.';
  String get aRejectedAccountRequiresA =>
      'A rejected account requires a new submission with fresh proof. Verification is required again.';
  String get recentVerificationHistory => 'Recent verification history';
  String get showingTheLatest20Recorded =>
      'Showing the latest 20 recorded events. Older events are not displayed.';
  String get youWillNotBeAble =>
      'You will not be able to withdraw to this account.';
  String get keep => 'Keep';
  String get remove => 'Remove';
  String get aRecentBankStatementOr =>
      'A recent bank statement or bank letter showing your name and the account number.';
  String get enterAValidUsdAmount =>
      'Enter a valid dollar amount within your available balance and request limit.';
  String get reviewWithdrawalRequest => 'Review withdrawal request';
  String get back => 'Back';
  String get confirmRequest => 'Confirm request';
  String get selectVerifiedBank => 'Select verified bank';
  String get withdrawalHistory => 'Withdrawal history';
  String get noRecordedWithdrawals => 'No recorded withdrawals';
  String get historyLimitReachedRefreshTo =>
      'History limit reached. Refresh to view the latest requests.';
  String get noRecordedAccountHistory => 'No recorded account history';
  String get verifiedIdentityFieldsAreRead =>
      'Verified identity fields are read-only. Use the authorized verification process to request corrections.';
  String get noPostedSettlements => 'No posted settlements';
  String get unreadOnly => 'Unread only';
  String get markAsRead => 'Mark as read';
  String get developmentSignInUseA => 'Enter your access token.';
  String get productionSignInIsNot => 'Sign-in is not available yet.';
  String get signInWithGoogleTo =>
      'Sign in with Google to check registration eligibility.';
  String get googleIdentityVerifiedCreateYour =>
      'Google identity verified. Create your investor profile. Identity verification and legal consent will be required before investment.';
  String get noIdentityApplicationHasBeen =>
      'No identity application has been submitted.';
  String get shareholderListing => 'Shareholder Listing';
  String get dealBrokerDepositWaived => 'Deal Broker deposit waived';
  String get depositWaived => 'Deposit waived';
  String get all => 'All';
  String get searchAndFilters => 'Search and filters';
  String get moreMatchingOpportunitiesAreAvailable =>
      'More matching opportunities are available.';
  String get editAmount => 'Edit amount';
  String get collectionInformationUnavailable =>
      'Collection information unavailable.';
  String get fundingBasedForecastUnavailable =>
      'Funding-based forecast unavailable.';
  String get legalDocuments => 'Legal documents';
  String revisionLabel(String value) => 'Revision $value';
  String nationality(String value) => 'Nationality: $value';
  String countryOfResidence(String value) => 'Country of residence: $value';
  String identityDocument(String value) => 'Identity document: $value';
  String get reviewYourApplication => 'Review your application';
  String recordedRequestStatus(String value) =>
      'Recorded request status: $value';
  String expires(String value) => 'Expires: $value';
  String beneficiary(String value) => 'Beneficiary: $value';
  String bank(String value) => 'Bank: $value';
  String account(String value) => 'Account: $value';
  String swift(String value) => 'SWIFT: $value';
  String transferReference(String value) => 'Transfer reference: $value';
  String usd(String value) => _dollar(value);
  String proof(String value) => 'Proof: $value';
  String get addABankAccount => 'Add a bank account';
  String availableBalance(String value) => 'Available balance · $value';
  String bankTransferRecorded(String value) => 'Bank transfer recorded: $value';
  String independentlyConfirmed(String value) =>
      'Independently confirmed: $value';
  String get personalDetails => 'Personal details';
  String allocation(String value) => 'Allocation: $value';
  String contribution(String value) => 'Contribution: $value';
  String get unreadCountUnavailable => 'Unread count unavailable';
  String unread(String value) => 'Unread: $value';
  String delivered(String value) => 'Delivered: $value';
  String treasuryStandInUsd(String value) =>
      'Treasury stand-in · ${_dollar(value)}';
  String fundingTargetUsd(String value) => 'Funding target · ${_dollar(value)}';
  String withdrawalHoldsUsd(String value) =>
      'Withdrawal holds · ${_dollar(value)}';
  String complianceHoldsUsd(String value) =>
      'Compliance holds · ${_dollar(value)}';
  String holdingsShown(String value) => 'Holdings shown: $value';
  String contributionReference(String value) =>
      'Contribution reference: $value';
  String walletDebitUsd(String value) => 'Wallet debit · ${_dollar(value)}';
  String shipmentStage(String value) => 'Shipment stage · $value';
  String collectionStatus(String value) => 'Collection status · $value';
  String recordedFundingTime(String value) => 'Recorded funding time · $value';
  String get exploreOpportunities => 'Explore opportunities';
  String get shipmentProgress => 'Shipment progress';
  String stage(String value) => 'Stage $value';
  String revisionWithStatus(String p1, String p2) => 'Revision $p1 · $p2';
  String get pdfAndImages => 'PDF and images';
  String statusLabel(String p1) => 'Status: $p1';
  String get startIdentityVerification => 'Start identity verification';
  String get nationalityLabel => 'Nationality';
  String get residenceLabel => 'Country of residence';
  String get identityDocumentType => 'Identity document type';
  String scanned(String p1, String p2) => '$p1: $p2 — scanned';
  String reuse(String p1) => 'Reuse $p1';
  String upload(String p1) => 'Upload $p1';
  String iAcceptRevision(String p1, String p2) => 'I accept $p1, revision $p2';
  String get reviewIdentityVerification => 'Review identity verification';
  String revisionAccepted(String p1, String p2) =>
      '$p1 — revision $p2 accepted';
  String get editApplication => 'Edit application';
  String get submitIdentityVerification => 'Submit identity verification';
  String get refreshVerificationStatus => 'Refresh verification status';
  String get addFunds => 'Add funds';
  String get paymentsNotAvailable => 'Payments not available';
  String get paymentInitiationIsNotAvailable =>
      'Payments are not available here.';
  String get manualBankFundingRequiresStaff =>
      'Send a dollar transfer from an account in your own name. We check it before adding it to your wallet.';
  String get aStaffRecordedTransferMay =>
      'A transfer appears here once approved. If one is missing, contact support with your transfer reference.';
  String get manageBankAccounts => 'Manage bank accounts';
  String unableToLoadPaymentHistory(String p1) =>
      'Unable to load payment history. No payment was initiated.$p1';
  String get noPaymentRequests => 'No payment requests';
  String transferReferenceLine(String p1) => 'Transfer reference: $p1';
  String unableToLoadOlderPayment(String p1) =>
      'Unable to load older payment requests. Retry or refresh.$p1';
  String get refreshHistory => 'Refresh history';
  String get returnToWallet => 'Return to wallet';
  String get sendTheExactAmountFrom =>
      'Send the exact amount from an account in your own name. Bank charges are your cost.';
  String get amountToTransferUsd => 'Amount to transfer (\$)';
  String get getTransferReference => 'Get transfer reference';
  String get thisGivesYouAReference =>
      'This gives you a transfer reference. It does not send money.';
  String get sendThatExactAmountWith =>
      'Send that exact amount with this reference, then upload the proof.';
  String get uploadTransferProof => 'Upload transfer proof';
  String get enterAUsdAmountWithin =>
      'Enter a dollar amount within the supported limit.';
  String get chooseAPdfJpegOr => 'Choose a PDF, JPEG or PNG file up to 5 MiB.';
  String get proofReceivedNoCredit =>
      'Proof received. We will check it before adding the money to your wallet.';
  String usdAmount(String p1) => _dollar(p1);
  String get transactionTypeExactLedgerCode => 'Transaction type';
  String get leaveBlankForAllTypes => 'Leave blank for all types.';
  String get yyyyMmDd => 'YYYY-MM-DD';
  String get theFileIsTheServer =>
      'Download your statement for the whole period.';
  String get downloadCsv => 'Download CSV';
  String get downloadPdf => 'Download PDF';
  String get loadTheRemainingJournalsBefore =>
      'Load all transactions before downloading.';
  String get unableToLoadStatement => 'Unable to load statement';
  String get unableToLoadOlderRecords => 'Unable to load older records';
  String get recentWalletActivity => 'Recent wallet activity';
  String get unableToLoadWalletActivity => 'Unable to load wallet activity';
  String get retryWalletActivity => 'Retry wallet activity';
  String get noRecordedWalletActivity => 'No recorded wallet activity';
  String get viewWalletStatement => 'View wallet statement';
  String get unableToLoadBankAccounts =>
      'Unable to load bank accounts. Refresh or sign in again.';
  String removeAccountTooltip(String p1) => 'Remove $p1';
  String setAsDefault(String p1) => 'Set $p1 as default';
  String get loadMoreAccounts => 'Load more accounts';
  String get refreshTheBankListBefore =>
      'Refresh the bank list before another submission.';
  String get refreshBankAccounts => 'Refresh bank accounts';
  String removeAccountTitle(String p1) => 'Remove $p1?';
  String get bankCountry => 'Bank country';
  String get chooseBankProof => 'Choose bank proof';
  String get submitForVerification => 'Submit for verification';
  String get withdraw => 'Withdraw';
  String get requestRecorded => 'Request recorded';
  String get savedWithdrawalRequest => 'Saved withdrawal request';
  String get checkRecordedOutcome => 'Check recorded outcome';
  String get retrySavedRequest => 'Retry saved request';
  String get withdrawalRequestsAreDisabledBy =>
      'Withdrawals are not available right now.';
  String get yourAccountHasAWithdrawal =>
      'Your account has a withdrawal restriction.';
  String get noEligibleVerifiedBankAccount =>
      'No eligible verified bank account. Add an account and wait for verification, then refresh withdrawal information.';
  String get loadMoreVerifiedBanks => 'Load more verified banks';
  String get amountUsd => 'Amount (\$)';
  String get reviewRequest => 'Review request';
  String get refreshWithdrawalInformation => 'Refresh withdrawal information';
  String statusHold(String p1, String p2) => 'Status: $p1 · hold: $p2';
  String get loadOlderWithdrawals => 'Load older withdrawals';
  String get unableToLoadMoreAccounts =>
      'Unable to load more accounts. Try again.';
  String get accountSubmittedItCanBe =>
      'Account submitted. It can be used after verification.';
  String get defaultBankPreferenceUpdated => 'Default bank preference updated.';
  String get accountRemoved => 'Account removed.';
  String unableToLoadOlderWithdrawals(String p1) =>
      'Unable to load older withdrawals. Retry or refresh.$p1';
  String unableToLoadMoreBanks(String p1) =>
      'Unable to load more banks. Refresh before continuing.$p1';
  String get noRecordedOutcomeFoundThe =>
      'No recorded outcome found. The original result is unresolved; keep this saved request.';
  String unableToConfirmTheSaved(String p1) =>
      'Unable to confirm the saved request. Do not create another.$p1';
  String get enterAPositiveUsdAmount =>
      'Enter a positive dollar amount within the available balance and request limit.';
  String get unableToLoadAccountHistory =>
      'Unable to load account history. Refresh to try again.';
  String holdingRowDetails(
    String p1,
    String p2,
    String p3,
    String p4,
    String p5,
  ) => '$p1 · $p2 · $p3\n$p4 · version $p5';
  String get unableToLoadOlderEvents =>
      'Unable to load older events. Retry or refresh.';
  String get loadOlderAccountEvents => 'Load older account events';
  String get refreshAccountHistory => 'Refresh account history';
  String get displayName => 'Display name';
  String get saveDisplayName => 'Save display name';
  String get refreshPersonalDetails => 'Refresh personal details';
  String get enterADisplayNameOf =>
      'Enter a display name of 1 to 200 characters.';
  String get displayNameUpdated => 'Display name updated.';
  String postedCapitalUsd(String p1) => 'Posted capital · ${_dollar(p1)}';
  String postedProfitLossUsd(String p1) =>
      'Posted profit / loss · ${_dollar(p1)}';
  String recordedPayoutUsd(String p1) => 'Recorded payout · ${_dollar(p1)}';
  String get postedSettlement => 'Posted settlement';
  String capitalUsd(String p1) => 'Capital · ${_dollar(p1)}';
  String profitLossUsd(String p1) => 'Profit / loss · ${_dollar(p1)}';
  String get viewContribution => 'View contribution';
  String get enterValidNames => 'Enter valid names.';
  String get registrationCouldNotBeConfirmed =>
      'Registration could not be confirmed. Please retry or sign in again.';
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
  String get reviewTheCurrentFundingLimits =>
      'Review the current funding limits before confirming.';
  String get verificationOrPermissionsChangedRefresh =>
      'Verification or permissions changed. Refresh access before retrying.';
  String get notifications => 'Notifications';
  String get refreshNotifications => 'Refresh notifications';
  String get loadOlderNotifications => 'Load older notifications';
  String unableToLoadNotificationsTry(String p1) =>
      'Unable to load notifications. Try again.$p1';
  String readStatusNotConfirmedRefresh(String p1) =>
      'Read status not confirmed. Refresh or retry.$p1';
  String readAcknowledgedCountRefreshFailed(String p1) =>
      'Read acknowledged. The unread count could not be refreshed. Refresh notifications.$p1';
  String companionGreeting(String name) => 'Welcome, $name';
  String get companionWelcome => 'Investment overview';
  String get companionOverview =>
      'Review your recorded capital, wallet and shipment progress.';
  String get companionChecking => 'Account status is loading.';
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
  String get homeNextAction => 'Account actions';
  String get homeStartVerification => 'Complete your KYC';
  String get homeResumeVerification => 'Resume identity application';
  String get homeReviewCorrections => 'Open application corrections';
  String get homeRefreshAccess => 'Refresh account';
  String get homeReadInvestments => 'Review investments';
  String get homeFollowActive => 'View active holdings';
  String get homeReviewPosted => 'Review posted settlements';
  String get homeOpenLatestNotice => 'View delivered notices';
  String get homeOpenHolding => 'View recorded holding';
  String get homeExploreFirst => 'Browse available shipments';
  String get homeFirstInvestmentHint =>
      'Compare approved trade terms and capital risk before participating.';
  String get homePrivacyHide => 'Hide wallet balance and holds';
  String get homePrivacyShow => 'Show wallet balance and holds';
  String get homeWalletHidden => 'Balance hidden.';
  String get homeWalletOpen => 'Open wallet';
  String get homeFundsUnavailable =>
      'New contributions are not available right now.';
  String get homeBalanceUnknown => 'Available balance could not be loaded';
  String get homeContributionLabel => 'Contributions after refunds';
  String get homeGrossLabel => 'Recorded contributions';
  String get homeRefundLabel => 'Recorded refunds';
  String get homeActiveTitle => 'Active holdings';
  String get homeNoActiveLoaded => 'No active holdings.';
  String get homeNoHoldings => 'No recorded holdings.';
  String get homeOperationalScope => 'Follow your shipments.';
  String get homeNoSettlementSchedule =>
      'A settlement date has not been confirmed.';
  String get homeOperationalDateUnavailable =>
      'Operational completion date unavailable.';
  String homeOperationalDate(String date) =>
      'Expected operational completion: $date';
  String currentStageLabel(String milestone) => '$milestone, current stage';
  String currentShipmentStatus(String stage) => 'Current status: $stage';
  String shipmentTitle(int number) => 'Shipment $number';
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
  String get homePostedScope => 'See your settled profit and loss.';
  String get homePostedProfit => 'Posted profit / loss';
  String get homePostedCapital => 'Posted capital';
  String get homePostedPayout => 'Recorded allocation payout';
  String get homePostedUnavailable => 'Posted settlement summary unavailable';
  String get homeLatestNotice => 'Most recent loaded notice';
  String get homeExitDemo => 'Exit demo';
  String get homeOwnership => 'View permitted equity records';
  String get navExplore => 'Explore';
  String get navInvestments => 'Investments';
  String get navYou => 'You';
  String get kycJourneyTitle => 'Application preparation';
  String kycJourneyProgress(int count, int total) =>
      '$count of $total preparation sections have the required entries or selections';
  String get kycPersonalSection => 'Personal information';
  String get kycAddressSection => 'Address and residence';
  String get kycFinancialSection => 'Financial background';
  String get kycEvidenceSection => 'Identity and address evidence';
  String get kycLegalSection => 'Current legal documents';
  String get kycReviewSection => 'Review and submit';
  String get kycFieldsEntered => 'Entered';
  String get kycEvidenceSelected => 'Uploaded';
  String get kycSingleEvidenceSelected => 'Uploaded';
  String get kycLegalSelected => 'Selected';
  String get kycNeedsAttention => 'Needs attention';
  String get kycReviewPending => 'Review still required';
  String get kycEvidenceMissing => 'Not uploaded';
  String get kycEvidenceGuide => 'Upload a PDF, JPEG or PNG up to 5 MiB.';
  String get kycFilePicking => 'Selecting and checking file';
  String get kycProcessing => 'Processing request. Await the recorded result.';
  String get kycRecoveryGuide => 'Refresh before trying again.';
  String get kycFinancialGuide =>
      'Tell us your occupation and source of funds. Never enter passwords or card details.';
  String get kycAddressGuide =>
      'Use your current residential address and country of residence. Optional fields are marked.';
  String get kycPersonalGuide =>
      'Enter the personal details requested by your identity application. Review the exact details before submitting.';
  String get kycLegalEnglish => 'Published language: English';
  String get kycNoValue => 'Not provided';
  String get kycSelectedForSubmission => 'Selected for this submission';
  String get kycViewRecordedConsents =>
      'View recorded legal acceptance receipts';
  String get kycHideRecordedConsents =>
      'Hide recorded legal acceptance receipts';
  String get kycBankLater =>
      'Bank details are managed separately, subject to account eligibility.';
  String get kycContinueApplication => 'Continue identity application';
  String get kycCorrectApplication => 'Correct your application';
  String get kycOpenStatus => 'View verification status';
  String get kycDocumentInventoryScope => 'Your uploaded documents.';
  String get kycFilterDocuments => 'Filter by document type';
  String get welcomeRisk =>
      'Investment returns are uncertain. Some or all contributed capital may be lost.';
  String get authWorking => 'Session check in progress.';
  String get authUnavailable =>
      'Sign-in is not available right now. Contact support.';
  String get authDevelopmentEntry => 'Development sign-in';
  String get authRegistrationUnavailable =>
      'Account creation is not available right now.';
  String get authReturnToWelcome => 'Return to welcome';
  String get registrationLegalContext =>
      'You will verify your identity and accept the legal documents next.';
  String get registrationCheckOutcome => 'Check registration again';
  String get login => 'Login';
  String get createAccount => 'Create account';
  String get continueWithGoogle => 'Continue with Google';
  String get signInWithGoogle => 'Sign in with Google';
  String get loginReferenceTitle => 'Welcome to SHEHNAT';
  String get loginReferenceSubtitle =>
      'Invest in real trade shipments with transparency and trust.';
  String get createAnAccount => 'Create an account';
  String get welcomeTitle => 'Welcome to Shehnat';
  String get welcomeSubtitle =>
      'Back real container exports and share in the profit.';
  String get welcomeTerms =>
      'By continuing you agree to our Terms and Privacy Policy.';
  String get secureSignIn => 'Secure sign in';
  String get heroLead => 'Invest together. ';
  String get heroAccent => 'Grow';
  String get heroTail => ' together.';
  String get heroSubtitle =>
      'Halal container-export investments, settled in US dollars.';
  String get stepFund => 'Fund';
  String get stepFundCaption => 'Pick a shipment to back';
  String get stepShip => 'Ship';
  String get stepShipCaption => 'Goods travel to the buyer';
  String get stepEarn => 'Earn';
  String get stepEarnCaption => 'Profit shared on settlement';
  String get orDivider => 'or';
  String get accessToken => 'Access token';
  String get continueLabel => 'Continue';
  String get cancelRegistration => 'Cancel registration';
  String get firstName => 'First name';
  String get createInvestorAccount => 'Create investor account';
  String get unableToLoadVerificationStatus =>
      'Unable to load verification status. Sign in again if your session expired.';
  String identityVerification(String p1) => 'Identity verification: $p1';
  String get setUpVerifiedBankAccounts => 'Set up verified bank accounts';
  String get refreshStatus => 'Refresh status';
  String get refreshVerification => 'Refresh verification';
  String get bankAccounts => 'Bank accounts';
  String get kycDocuments => 'KYC documents';
  String get kycStatus => 'KYC status';
  String get equityDashboard => 'Equity dashboard';
  String get signOut => 'Sign out';
  String get shehnat => 'Shehnat';
  String standInShareOfFunding(String p1) =>
      'Stand-in share of funding target · $p1';
  String minimumParticipationUsd(String p1) =>
      'Minimum participation · ${_dollar(p1)}';
  String get viewOpportunity => 'View opportunity';
  String get overview => 'Overview';
  String get availableWalletBalance => 'Available wallet balance';
  String netContributedCapitalUsd(String p1) =>
      'Net contributed capital · ${_dollar(p1)}';
  String holdingsWithOtherListingStatuses(String p1) =>
      'Holdings with other listing statuses: $p1';
  String get partialSummaryMoreHoldingsAre => 'Showing part of your holdings.';
  String get noOpportunitiesAvailable => 'No opportunities available';
  String get viewAllOpportunities => 'View all opportunities';
  String get opportunities => 'Opportunities';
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
  String get browseShipmentsShortcut => 'Browse shipments';
  String get openPortfolioShortcut => 'Open portfolio';
  String get participationTerms => 'Participation terms';
  String investorShareOfNetProfit(String p1) =>
      'Investor share · $p1% of net profit allocated across contributions';
  String plannedCycleDaysAfterFull(String p1) =>
      'Planned cycle · $p1 days after full funding';
  String expectedSaleProceedsUsd(String p1) =>
      'Expected sale proceeds · ${_dollar(p1)}';
  String dealBrokerDepositOfThe(String p1) =>
      'Deal Broker deposit · $p1% of the funding target';
  String get understandTheRisk => 'Understand the risk';
  String get expectedFiguresAreProjectionsNot =>
      'Expected figures are projections, not guaranteed outcomes. Capital is at risk. Fees and profit or loss allocation follow the listing’s approved financial rules.';
  String labelUsdAmount(String p1, String p2) => '$p1 · ${_dollar(p2)}';
  String get contributionConfirmed => 'Contribution confirmed';
  String get fundsCommitted => 'Funds committed';
  String get theExistingContributionWasRecovered =>
      'The existing contribution was recovered. It was not posted again.';
  String get viewInPortfolio => 'View in portfolio';
  String get viewWallet => 'View wallet';
  String get participate => 'Participate';
  String availableWalletBalanceUsd(String p1) =>
      'Available wallet balance · ${_dollar(p1)}';
  String remainingFundingUsd(String p1) => 'Remaining funding · ${_dollar(p1)}';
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
      'Minimum ${_dollar(p1)}. You may fund the exact remainder if it is below the minimum.';
  String get reviewContribution => 'Review contribution';
  String get approvedTermsChanged => 'Approved terms changed';
  String get editTheAmountAndReview =>
      'Edit the amount and review the current approved terms again.';
  String get savedRequest => 'Saved request';
  String get reviewYourContribution => 'Review your contribution';
  String financialRulesRevisionLine(String p1, String p2) =>
      'Financial rules · $p1, revision $p2';
  String get noProjectedPayoutIsPromised =>
      'No projected payout is promised. Settlement fees and profit or loss follow the approved terms.';
  String get iHaveReviewedTheTerms =>
      'I have reviewed the terms and understand that capital is at risk.';
  String get noContributionsYet => 'No contributions yet';
  String contributedUsd(String p1) => 'Contributed · ${_dollar(p1)}';
  String collectionClosed(String p1) => 'Collection closed · $p1';
  String expectedShipmentSaleUsd(String p1) =>
      'Expected shipment sale · ${_dollar(p1)}';
  String confirmedShipmentInvoiceUsd(String p1) =>
      'Confirmed shipment invoice · ${_dollar(p1)}';
  String recordedShipmentReceiptsUsd(String p1) =>
      'Recorded shipment receipts · ${_dollar(p1)}';
  String approvedShipmentShortfallUsd(String p1) =>
      'Approved shipment shortfall · ${_dollar(p1)}';
  String outstandingShipmentCollectionUsd(String p1) =>
      'Outstanding shipment collection · ${_dollar(p1)}';
  String get yourContribution => 'Your contribution';
  String get totalContributed => 'Total contributed';
  String get recordedRefunds => 'Recorded refunds';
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
  String recordedPaidExpensesUsd(String p1) =>
      'Recorded paid expenses · ${_dollar(p1)}';
  String recordedReceivedSalesUsd(String p1) =>
      'Recorded received sales · ${_dollar(p1)}';
  String get noShipmentProgressRecorded => 'No shipment progress recorded';
  String shipmentStageLine(String p1, String p2) => 'Shipment $p1 · $p2';
  String plannedStartDay(String p1) => 'Planned start · day $p1';
  String get withdrawalHold => 'Withdrawal hold';
  String get complianceHold => 'Compliance hold';
  String get withdrawalsRestricted => 'Withdrawals restricted';
  String get yourAccountCurrentlyHasA =>
      'Your account currently has a withdrawal restriction. Contact support for details.';
  String get fundingTarget => 'Funding target';
  String get dealAmount => 'Deal Amount (total planned trade cost)';
  String dealAmountUsd(String value) => 'Deal Amount (total planned trade cost) · USD $value';
  String get startingInvestor => 'Starting Investor';
  String get investorCouldNotStartCheck =>
      'Investor could not start. Check your connection and try again.';
  String get thisInvestorBuildIsUnavailable =>
      'The app is unavailable. Contact support.';
  String get welcome => 'Welcome';
  String get register => 'Register';
  String get shipmentDetail => 'Shipment detail';
  String get invest => 'Invest';
  String get investmentDetail => 'Investment detail';
  String get notSubmitted => 'Not submitted';
  String get draft => 'Draft';
  String get submitted => 'Submitted';
  String get underReview => 'Under review';
  String get returnedForCorrection => 'Returned for correction';
  String get rejected => 'Rejected';
  String get approved => 'Approved';
  String get withdrawn => 'Withdrawn';
  String get expired => 'Expired';
  String get statusUnavailable => 'Status unavailable';
  String get completeTheIdentityApplicationBefore =>
      'Complete the identity application before submitting.';
  String get correctTheRequestedDetailsAnd =>
      'Correct the requested details and evidence before resubmission.';
  String get resubmissionIsUnavailableContactSupport =>
      'Resubmission is unavailable. Contact support for exceptional owner reopening.';
  String get awaitTheReviewDecision => 'Await the review decision.';
  String get identityVerificationCompleted =>
      'Identity verification completed.';
  String get noSubmissionActionIsAvailable =>
      'No submission action is available.';
  String get completeAllRequiredFieldsWithin =>
      'Complete all required fields within their length limits.';
  String get useAnInternationalMobileNumber =>
      'Use an international mobile number.';
  String get enterAValidDateOf =>
      'Enter a valid date of birth; applicants must be at least 18.';
  String get selectNationalityAndResidence =>
      'Select nationality and residence.';
  String get lastName => 'Last name';
  String get dateOfBirth => 'Date of birth';
  String get mobileNumber => 'Mobile number';
  String get addressLine => 'Address line 1';
  String get addressLine2 => 'Address line 2';
  String get city => 'City';
  String get region => 'Region';
  String get postalCode => 'Postal code';
  String get occupation => 'Occupation';
  String get sourceOfFunds => 'Source of funds';
  String get identificationNumber => 'Identification number';
  String get unableToLoadOrCreate =>
      'Unable to load or create verification. Refresh before retrying.';
  String sendTheExactAmountWith(String p1) =>
      'Send the exact amount with reference $p1 from an account in your own name. Uploading proof does not credit the wallet.';
  String get proofIsWithStaffThe => 'We are checking your proof.';
  String get awaitingRecordedPaymentConfirmationNo =>
      'Waiting for payment confirmation.';
  String get processingIsRecordedRefreshTo =>
      'Processing. Refresh to check for updates.';
  String get underReviewARecordedRequest => 'Under review.';
  String get creditIsRecordedOnThe =>
      'Credit recorded. Check your wallet balance.';
  String get aPostedCreditJournalIs => 'Added to your wallet.';
  String get aReversalIsRecordedBut =>
      'A reversal is recorded. Contact support if unexpected.';
  String get aPostedReversalJournalIs =>
      'Reversed. Contact support if unexpected.';
  String get failureIsRecordedThisScreen => 'This transfer failed.';
  String get expiryIsRecordedDoNot => 'This request has expired.';
  String get verifiedInvestorAccessIsRequired =>
      'Verified investor access is required.';
  String get aTransferRequestDoesNot =>
      'Your wallet is credited after we check the transfer.';
  String get theTransferReferenceWasNot =>
      'The transfer reference was not confirmed. Refresh history before trying again.';
  String get theProofWasNotConfirmed =>
      'The proof was not confirmed. Refresh history before uploading again.';
  String get transferInstructionsAreNotAvailable =>
      'Transfer instructions are not available.';
  String get bankTransfersAreNotAvailable =>
      'Bank transfers are not available.';
  String get thisAccountCannotRequestA =>
      'This account cannot request a transfer right now.';
  String get proofIsAlreadyWithStaff =>
      'Proof is already with staff. Refresh history.';
  String get thisRequestIsAlreadyWith =>
      'This request is already with staff. Refresh history.';
  String get thisRequestDoesNotMatch =>
      'This request does not match the earlier amount. Refresh history before trying again.';
  String get transferReferenceNotCreated =>
      'The transfer reference was not created. Check the amount and try again.';
  String get theProofWasNotAccepted =>
      'The proof was not accepted. Check the file and try again.';
  String get thisPeriodIsTooLarge =>
      'This period is too large to download in one file.';
  String theStatementFileIsNot(String p1) =>
      'The statement file is not available.$p1';
  String get statementFileUnavailable => 'The statement file is not available.';
  String get posted => 'Posted';
  String ledger(String p1) => 'Ledger $p1';
  String get awaitingApprovalFundsAreHeld =>
      'Awaiting approval. Funds are held.';
  String get approvedForPayoutFundsRemain => 'Approved. Payment is pending.';
  String get payoutProcessingIsRecordedFunds => 'Payment is processing.';
  String get payoutRecordedAsPaidNo => 'Paid.';
  String get payoutConfirmedByTheServer => 'Paid.';
  String get payoutFailureConfirmedTheWithdrawal =>
      'Payment failed. The money is back in your wallet.';
  String get requestRejectedTheWithdrawalHold =>
      'Request rejected. The money is back in your wallet.';
  String get theRecordedStatusAndHold =>
      'Payment status is unclear. Refresh or contact support.';
  String get verified => 'Verified';
  String get waitingForVerification => 'Waiting for verification';
  String get submittedForVerification => 'Submitted for verification';
  String get resubmittedForVerification => 'Resubmitted for verification';
  String get removed => 'Removed';
  String get accountSuffixUnavailable => 'Account suffix unavailable';
  String get defaultBank => 'Default bank';
  String get unableToChooseTheProof =>
      'Unable to choose the proof document. Try again.';
  String get fillInTheCountryBank =>
      'Fill in the country, bank, holder, SWIFT/BIC, an IBAN or account number, and attach proof.';
  String get theProofFileChangedOr =>
      'The proof file changed or could not be read. Choose it again.';
  String get unableToReadTheProof =>
      'Unable to read the proof document. Choose it again.';
  String get signInToContinue => 'Sign in to continue.';
  String get requestAnInternalWithdrawalHold =>
      'Request a withdrawal. The amount is held until approved.';
  String get enterTheBankAndAccount =>
      'Enter the bank and account holder names, up to 200 characters each.';
  String get theIbanCountryDoesNot =>
      'The IBAN country does not match the selected bank country.';
  String get chooseFreshSupportingProofBefore =>
      'Choose fresh supporting proof before submitting again.';
  String get theIbanIsNotValid =>
      'The IBAN is not valid. Check it against your statement.';
  String get theAccountNumberIsNot => 'The account number is not valid.';
  String get enterAnIbanOrAn => 'Enter an IBAN or an account number.';
  String get theSwiftBicCodeIs => 'The SWIFT/BIC code is not valid.';
  String get accountsInThisCountryCannot =>
      'Accounts in this country cannot be accepted.';
  String get theProofDocumentCouldNot =>
      'The proof document could not be used. Choose it again.';
  String get thisAccountIsAlreadyOn => 'This account is already on your list.';
  String get thisAccountHasAnOpen =>
      'This account has an open withdrawal and cannot be removed yet.';
  String get thisAccountChangedTheList =>
      'This account changed. The list has been refreshed.';
  String get bankAccountsRefreshedReviewThe =>
      'Bank accounts refreshed. Review the list before submitting another account.';
  String get theAccountWasNotConfirmed =>
      'The account was not confirmed. Refresh bank accounts and review the list before submitting again.';
  String get accountNotConfirmedCheckList =>
      'The account was not confirmed. Check the list, then try again.';
  String get defaultPreferenceWasNotConfirmed =>
      'Default preference was not confirmed. Review the refreshed list.';
  String get theRemovalWasNotConfirmed =>
      'The removal was not confirmed. Check the list.';
  String unableToLoadWithdrawalInformation(String p1) =>
      'Unable to load withdrawal information. Refresh before continuing.$p1';
  String requestRecordedWithdrawalHistoryCould(String p1) =>
      'Request recorded; withdrawal history could not be refreshed. Refresh information to view it.$p1';
  String get outcomeNotConfirmedRefreshAccess =>
      'Outcome not confirmed. Refresh access and keep the saved request.';
  String get anotherWindowIsResolvingThis =>
      'Another window is resolving this request. Refresh before continuing.';
  String get requestNotDispatchedRefreshAccess =>
      'Request not dispatched. Refresh access before continuing.';
  String get anotherWindowIsResolvingA =>
      'Another window is resolving a withdrawal. Refresh before continuing.';
  String get requestWasNotConfirmedRefresh =>
      'Request was not confirmed. Refresh before trying again.';
  String get theServerRefusedThisRetry =>
      'This retry was refused. Check the recorded outcome or contact support. Do not create another request.';
  String get resultIsUnresolvedRetryOnly =>
      'Result is unresolved. Retry only this saved request; do not create another.';
  String get closeAccountHistory => 'Close account history';
  String get viewFullAccountHistory => 'View full account history';
  String get suffixUnavailable => 'Suffix unavailable';
  String get activeAccount => 'Active account';
  String get inactiveAccount => 'Inactive account';
  String get countryNameUnavailable => 'Country name unavailable';
  String get mobile => 'Mobile';
  String get mobileVerification => 'Mobile verification';
  String get notVerified => 'Not verified';
  String get address => 'Address';
  String get yourProfileChangedRefreshAnd =>
      'Your profile changed. Refresh and review the latest details before saving.';
  String get updateCouldNotBeConfirmed =>
      'Update could not be confirmed. Refresh before retrying.';
  String get unableToLoadProfileRefresh =>
      'Unable to load profile. Refresh to retry.';
  String get accountNotice => 'Account notice';
  String get identityCheckSubmitted => 'Identity check submitted';
  String get identityCheckApproved => 'Identity check approved';
  String get identityCheckRejected => 'Identity check rejected';
  String get identityCheckReturned => 'Identity check returned';
  String get managerApplicationSubmitted => 'Manager application submitted';
  String get managerApplicationApproved => 'Manager application approved';
  String get managerApplicationRejected => 'Manager application rejected';
  String get managerApplicationReturned => 'Manager application returned';
  String get registrationReopened => 'Registration reopened';
  String get listingApproved => 'Listing approved';
  String get listingReviewClosed => 'Listing review closed';
  String get listingFundingRecorded => 'Listing funding recorded';
  String get listingWithdrawn => 'Listing withdrawn';
  String get expenseOverrunApproved => 'Expense overrun approved';
  String get expenseOverrunRejected => 'Expense overrun rejected';
  String get expenseOverrunCancelled => 'Expense overrun cancelled';
  String get expenseOverrunExecuted => 'Expense overrun executed';
  String get proceedsUseApproved => 'Proceeds use approved';
  String get proceedsUseRejected => 'Proceeds use rejected';
  String get proceedsUseCancelled => 'Proceeds use cancelled';
  String get proceedsUseRecorded => 'Proceeds use recorded';
  String get shipmentActivated => 'Shipment activated';
  String get shipmentStarted => 'Shipment started';
  String get shipmentCompleted => 'Shipment completed';
  String get shipmentVerified => 'Shipment verified';
  String get shipmentScheduleUpdated => 'Shipment schedule updated';
  String get shipmentDelayReported => 'Shipment delay reported';
  String get shipmentDelayResolved => 'Shipment delay resolved';
  String get shipmentExpenseProposed => 'Shipment expense proposed';
  String get shipmentExpenseApproved => 'Shipment expense approved';
  String get shipmentExpenseRejected => 'Shipment expense rejected';
  String get shipmentExpenseClosed => 'Shipment expense closed';
  String get withdrawalRequested => 'Withdrawal requested';
  String get withdrawalInReview => 'Withdrawal in review';
  String get withdrawalApproved => 'Withdrawal approved';
  String get withdrawalRejected => 'Withdrawal rejected';
  String get withdrawalRecordedAsPaid => 'Withdrawal recorded as paid';
  String get withdrawalFailed => 'Withdrawal failed';
  String get contributionRefundRecorded => 'Contribution refund recorded';
  String get walletTopUpRecorded => 'Wallet top-up recorded';
  String get walletTopUpReversalRecorded => 'Wallet top-up reversal recorded';
  String get yourDeliveredInAppAccount =>
      'Your delivered in-app account notices.';
  String get enterYourDisplayName => 'Enter your display name';
  String shareholderReserveSplit(String shareholder, String reserve) =>
      'Shareholder / Reserve split of treasury profit · $shareholder / $reserve';
  String get portfolioLoadedPage => 'Portfolio · loaded page';
  String get portfolioLoadedRecords => 'Portfolio · loaded records';
  String get portfolioSummary => 'Portfolio summary';
  String get category => 'Category';
  String get originCountry => 'Origin country';
  String get destinationCountry => 'Destination country';
  String get noMatchingOpportunities => 'No matching opportunities';
  String get refreshOrChangeYourFilters => 'Refresh or change your filters.';
  String get fundingUnavailable => 'Funding unavailable';
  String get fundsRaised => 'Funds raised';
  String get remainingFunding => 'Remaining funding';
  String get minimumParticipation => 'Minimum participation';
  String get legacyRequestRecoveryOnlyNo =>
      'Legacy request: recovery only; no new contribution can be posted.';
  String participationAmountUsdTitle(String p1) =>
      'Participation amount · ${_dollar(p1)}';
  String get lastContribution => 'Last contribution';
  String get yourRecordedContributions => 'Your recorded contributions';
  String get yourContributionRecords => 'Your contribution records';
  String currentApprovedListingStage(String p1) =>
      'Current approved listing stage · $p1';
  String get walletTransactionHistory => 'Wallet transaction history';
  String get awaitingConfirmedSale => 'Awaiting confirmed sale';
  String get awaitingPayment => 'Awaiting payment';
  String get partiallyCollected => 'Partially collected';
  String get fullyPaid => 'Fully paid';
  String get shortfallUnderReview => 'Shortfall under review';
  String get approvedShortfallRecorded => 'Approved shortfall recorded';
  String get writtenOff => 'Written off';
  String get partlyWrittenOff => 'Partly written off';
  String get soldOrWrittenOff => 'Sold or written off';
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
      'Participation is not available yet. No new confirmation was received.';
  String get theApprovedTermsChangedRefresh =>
      'The approved terms changed. Refresh and review the current terms before a new contribution.';
  String get thisOlderRequestHasNo =>
      'This older request has no recorded review. No new contribution can be posted; contact support to reconcile it.';
  String get theSavedRequestDoesNot =>
      'The saved request does not match the recorded contribution. Contact support to reconcile it.';
  String get theContributionCouldNotBe =>
      'The contribution could not be accepted. Check your balance, remaining funding and account eligibility.';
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
      'Meet the minimum participation amount, or fund the exact remaining balance.';
  String get asOf => 'As of';
  String get currentVersionsAcceptedOnThe =>
      'You have accepted the current versions.';
  String get acceptanceIsRecordedOnlyWhen =>
      'Acceptance is recorded only when your complete identity verification application is submitted.';
  String get selectAnIdentityDocumentType =>
      'Select an identity document type.';
  String get dateOfBirthYyyyMm => 'Date of birth (YYYY-MM-DD)';
  String get mobileNumberCountryCode => 'Mobile number (+country code)';
  String get addressLineOptional => 'Address line 2 (optional)';
  String get regionOptional => 'Region (optional)';
  String get postalCodeOptional => 'Postal code (optional)';
  String get passport => 'Passport';
  String get nationalId => 'National ID';
  String get drivingLicence => 'Driving licence';
  String get residencePermit => 'Residence permit';
  String get photoIdentification => 'Photo identification';
  String get proofOfAddress => 'Proof of address';
  String get legalDocumentsChangedRefreshAnd =>
      'Legal documents changed. Refresh and accept the current versions.';
  String get submissionCouldNotBeConfirmed =>
      'Submission could not be confirmed. Refresh application status before retrying.';
  String get uploadWasNotConfirmedRefresh =>
      'Upload was not confirmed. Refresh verification status to recover scanned evidence before retrying.';
  String get loadOlderPaymentRequests => 'Load older payment requests';
  String get retryOlderPaymentRequests => 'Retry older payment requests';
  String get noMatchingTransactions => 'No matching transactions';
  String get loadOlderTransactions => 'Load older transactions';
  String get retryLoadingOlderTransactions =>
      'Retry loading older transactions';
  String get bankName => 'Bank name';
  String get bankBranchNameIfApplicable => 'Bank branch name (if applicable)';
  String get accountHolderName => 'Account holder name';
  String get ibanIfTheAccountHas => 'IBAN (if the account has one)';
  String get accountNumberIfThereIs => 'Account number (if there is no IBAN)';
  String get postedSettlementReturns => 'Posted settlement returns';
  String get signOutCouldNotBe =>
      'Sign-out could not be completed. Retry sign-out before restoring a session.';
  String get signInCredentialIsMissing => 'Sign-in credential is missing.';
  String get googleSignInIsNot => 'Google sign-in is not configured.';
  String get unableToCompleteTheSession =>
      'Unable to complete the session operation.';
  String get noUnreadNotifications => 'No unread notifications';
  String get noNotifications => 'No notifications';
  String get unreadLabel => 'Unread';
  String get read => 'Read';
  String get retrySignOut => 'Retry sign-out';
  String get retrySession => 'Retry session';
  String get enterYourFirstName => 'Enter your first name';
  String get loadingVerificationStatus => 'Loading verification status';
  String get verificationStatusUnavailable => 'Verification status unavailable';
  String get newApprovedOpportunitiesWillAppear =>
      'New approved opportunities will appear here.';
  String get retryMoreOpportunities => 'Retry more opportunities';
  String get loadMoreOpportunities => 'Load more opportunities';
  String get confirmedContribution => 'Confirmed contribution';
  String get confirmContribution => 'Confirm contribution';
  String get retrySameContribution => 'Retry same contribution';
  String get yourConfirmedContributionsWillAppear =>
      'Your confirmed contributions will appear here.';
  String get yes => 'Yes';
  String get no => 'No';
  String get bankFallback => 'Bank';
  String idTypeLabel(String? type) => switch (type) {
    'passport' => 'Passport',
    'national_id' => 'National ID',
    'drivers_licence' => 'Driving licence',
    'residence_permit' => 'Residence permit',
    _ => type ?? '',
  };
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
    'INV-01' => 'Portfolio',
    'INV-03' => 'Investment detail',
    'WAL-01' => 'Wallet',
    'WAL-02' => 'Add funds',
    'WAL-04' => 'Bank accounts',
    'WAL-05' => 'Withdraw',
    'PROF-01' => 'Profile',
    'PROF-02' => 'Notifications',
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
    'EQ-01' => 'Your shareholder information.',
    'EQ-07' => 'Your profit distributions.',
    'EQ-04' => 'Your capital balance and history.',
    _ => '',
  };
  String get requestCancelledTheWithdrawalHold =>
      'Request cancelled. The money is back in your wallet.';
  String get noMatchingEventsInThis =>
      'No matching events in this recent activity window.';
  String get openWalletHistory => 'Open wallet history';
  String get openNotificationInbox => 'Open notification inbox';
  String productCategory(String a) => 'Product category · $a';
  String get shareholderListing2 => 'Shareholder Listing';
  String get depositWaived2 => 'Deposit waived';
  String fundingTargetUsd2(String a) => 'Funding target · ${_dollar(a)}';
  String expectedListingMarginUsd(String a) =>
      'Expected listing margin · ${_dollar(a)}';
  String get expectedSaleMinusExpectedCost =>
      'For the whole shipment, not your return.';
  String approvedOriginCountry(String a) => 'Approved origin country · $a';
  String approvedDestinationCountry(String a) =>
      'Approved destination country · $a';
  String listingReference(String a) => 'Listing reference: $a';
  String get projectedSaleProceedsAreFor =>
      'Expected sale proceeds are for the whole shipment, not your payout.';
  String get brokerDepositRequirementWaived =>
      'Broker deposit requirement waived';
  String productCategoryReference(String a) =>
      'Product category reference · $a';
  String get shipmentQuantities => 'Shipment quantities';
  String shipmentNumber(String a) => 'Shipment $a';
  String get quantitiesDoNotMatchTerms =>
      'These quantities are for a different version of the terms. Refresh before confirming.';
  String moreQuantities(int n) => '+$n more';
  String get noQuantitiesRecorded => 'No quantities recorded.';
  String get noQuantitiesRecordedForThisShipment =>
      'No quantities recorded for this shipment.';
  String get currentOperationalShipmentPlan =>
      'Current operational shipment plan';
  String currentOperationalStage(String a) => 'Current operational stage · $a';
  String expectedCostUsd(String a) => 'Expected cost · ${_dollar(a)}';
  String expectedSaleUsd(String a) => 'Expected sale · ${_dollar(a)}';
  String recordedPaidExpensesUsd2(String a) =>
      'Recorded paid expenses · ${_dollar(a)}';
  String recordedReceivedSalesUsd2(String a) =>
      'Recorded received sales · ${_dollar(a)}';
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
  String stageRecorded(String a, String b) => 'Stage $a recorded $b';
  String get walletUnavailableForParticipation => 'Your wallet is unavailable';
  String get refreshToObtainAValid =>
      'Refresh to obtain a valid dollar wallet balance before confirming.';
  String get currentFundingOrEligibilityChanged =>
      'Current funding or eligibility changed';
  String get originalTermsAreNotAvailable =>
      'The original terms are not available.';
  String get myDocuments => 'My documents';
  String get myDocuments2 => 'My documents';
  String get refreshDocuments => 'Refresh documents';
  String get unableToLoadDocumentsRefresh =>
      'Unable to load documents. Refresh or sign in again.';
  String get showingUpToRecordedDocuments => 'Showing up to 100 documents.';
  String get allCategories => 'All categories';
  String get noMatchingRecordedDocuments => 'No matching recorded documents.';
  String recordedStatus(String a) => 'Recorded status: $a';
  String created(String a) => 'Created: $a';
  String get application => 'Application';
  String get overviewRemaining => 'Remaining';
  String get overviewMinimum => 'Minimum';
  String get overviewProfitShare => 'Investor profit share';
  String get overviewCycle => 'Cycle';
  String get overviewActive => 'Active';
  String get today => 'Today';
  String get homeHi => 'Hi';
  String get cardTarget => 'Target';
  String get cardMinimum => 'Minimum';
  String get cardMargin => 'Est. margin';
  String get cardProfitShare => 'profit share';
  String get cardFrom => 'From';
  String get cardTo => 'To';
  String get yourShipments => 'Your shipments';
  String get availableUsd => 'Available · USD';
  String homeHiName(String name) => 'Hi, $name';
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
  String get yesterday => 'Yesterday';
  String get overviewCompleted => 'Completed';
  String get overviewOther => 'Other';
  String get homeAvailable => 'Available';
  String get homeHoldings => 'In active shipments';
  String get homeHoldingsPartial => 'In active shipments (loaded)';
  String homeProfitShare(String pct) => '$pct% profit share';
  String homeListingTerms(String minimum, String days) =>
      'Min $minimum · $days days';
  String get requestSubmittedForReview =>
      'Request submitted. We will review it.';
  String savedRequestPending(String amount) =>
      '$amount. Check this request before creating another.';
  String get retryUsesSavedRequest =>
      'Retrying sends your saved request unchanged.';
}

class _InvestorStringsDelegate extends LocalizationsDelegate<InvestorStrings> {
  const _InvestorStringsDelegate();
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'en';
  @override
  Future<InvestorStrings> load(Locale locale) async => const InvestorStrings();
  @override
  bool shouldReload(_InvestorStringsDelegate old) => false;
}
