import 'package:shehnat_investor/features/activity/domain/account_event.dart';
import 'package:shehnat_investor/features/portfolio/domain/listing_group.dart';
import 'package:material_ui/material_ui.dart';

/// Common application copy, separated from widgets for future translation.
/// English is the only supported locale until complete reviewed translations
/// (including legal and financial copy) are available.
class InvestorStrings {
  const InvestorStrings();
  static InvestorStrings of(BuildContext context) =>
      Localizations.of<InvestorStrings>(context, InvestorStrings) ??
      const InvestorStrings();
  static const delegate = _InvestorStringsDelegate();

  String get periodBalances => 'Wallet balances for this period';
  String allJournals(String count) =>
      'All posted wallet journals ($count). Type and direction filters only change the list below.';
  String balanceAsOf(String instant) => 'Records available at $instant';
  String get openingBalance => 'Opening balance';
  String get postedCredits => 'Credits';
  String get postedDebits => 'Debits';
  String get closingBalance => 'Closing balance to date';
  String get separateHolds => 'Holds are separate from the wallet balance.';
  String get withdrawalBalance => 'Withdrawal holds';
  String get complianceBalance => 'Compliance holds';
  String get statementIdentity => 'Statement snapshot reference';
  String get totalsUnavailable =>
      'Period balances unavailable. Only posted transactions are shown.';
  String get fromDay => 'From date (UTC)';
  String get throughDay => 'Through date (UTC, inclusive)';
  String get invalidPeriod =>
      'Enter both dates in YYYY-MM-DD order, with the earlier date first, or leave both blank.';
  String appliedPeriod(String from, String through) =>
      'Posted from $from through $through UTC';
  String get journalDetails => 'Transaction details';
  String journalReference(String id) => 'Journal reference · $id';
  String journalTime(String time) => 'Posted · $time';
  String journalCode(String code) => 'Ledger code · $code';
  String journalDirection(int sign) => switch (sign) {
    -1 => 'Wallet debit',
    1 => 'Wallet credit',
    _ => 'No net wallet change',
  };
  String get journalScope =>
      'The amount is the net change to your wallet for this journal. External payment is unconfirmed by this entry.';

  String get recentAccountActivity => 'Recent account activity';
  String get emptyActivity => 'No account activity yet';
  String get activityScope =>
      'Latest 20 wallet entries, requests and inbox deliveries. Requests do not confirm payment.';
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
  String get postedStatementMatched =>
      'All posted allocations in this statement are loaded. Expected returns are not included. Recorded payout is not proof of external payment.';
  String get postedStatementPartial =>
      'Statement totals are posted account rows. Loaded history may be a partial page. Expected returns are not included. Recorded payout is not proof of external payment.';
  String get postedStatementConflict =>
      'Posted history does not match the account statement. Refresh before relying on individual rows.';
  String get postedHistoryScope =>
      'Only posted settlement allocations are shown. These are recorded internal ledger amounts, not confirmation of external payment.';
  String get approvedScheduleChange =>
      'Approved schedule change. The effective cycle is the revised plan for this revision.';
  String get recordedMilestones => 'Recorded milestones';
  String get noMilestones => 'No milestones recorded for this shipment.';
  String milestone(int stage, String recordedAt) =>
      'Stage $stage recorded $recordedAt';
  String get loadedHoldingsOnly =>
      'Filters apply to loaded holdings. Load more to see older positions.';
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
  String get timestampUnavailable => 'Server timestamp not supplied';
  String get consentHistoryTitle => 'Accepted legal document history';
  String get consentHistoryScope =>
      'Acceptance receipts identify the exact revision. Historical document text is not available here.';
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
  String get reviewCommentsScope =>
      'Comments shared with you for this application.';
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
      'Recorded contributions · USD $amount';
  String portfolioRefunded(String amount) => 'Recorded refunds · USD $amount';
  String portfolioNet(String amount) => 'Net contributed capital · USD $amount';
  String accountHoldingCount(String count) => 'Account holdings: $count';
  String loadedHoldingCount(int count) => 'Holdings shown: $count';
  String activeHoldingCount(String count) => 'Active holdings: $count';
  String completedHoldingCount(String count) => 'Completed holdings: $count';
  String remainingStatusCount(String count) =>
      'Cancelled and other listing statuses: $count';
  String get portfolioScope =>
      'Contributions less refunds; not outstanding exposure after settlement. Listing status does not confirm settlement.';
  String get portfolioLoadedScope =>
      'Loaded records only; account-wide totals are unavailable.';
  String get equityHistoryFilterScope =>
      'Filter loaded distributions by UTC posting date. Results are not a complete period statement.';
  String get equityHistoryAnyDate => 'Any date';
  String equityHistoryFrom(String date) => 'From: $date';
  String equityHistoryThrough(String date) => 'Through: $date';
  String get equityHistoryClear => 'Clear dates';
  String equityHistoryCount(int count) => 'Matching loaded records: $count';
  String equityHistoryAmount(String amount) =>
      'Matching loaded amount: $amount';
  String get equityHistoryNoMatches =>
      'No matching loaded records. Other pages may contain matches.';
  String equityDistributionReference(String id) => 'Distribution: $id';
  String equityLedgerReference(String id) => 'Ledger: $id';
  String get equityTitle => 'Equity';
  String get equityAccessRequired => 'Shareholder access required.';
  String get equityAccountPurpose => 'Your shareholder account.';
  String get equityAccessFailed => 'Unable to verify shareholder access.';
  String get equityCapitalScope =>
      'Equity capital statements and distributions require approved financial rules. No ownership percentage or projected return is calculated here.';
  String get equityPostedDistributions => 'Posted treasury distributions';
  String get equityRefreshAccess => 'Refresh access';
  String get equityTreasuryTitle => 'Treasury profit';
  String get equityTreasuryPurpose =>
      'Your posted shareholder settlement distributions only.';
  String get equityTreasuryScope =>
      'These records are posted internal ledger distributions, not a projection or confirmation of external payment. Platform treasury balances are not disclosed.';
  String get equityStatementFailed =>
      'Unable to verify or load the statement. Refresh to retry.';
  String get equityNoDistributions => 'No posted shareholder distributions';
  String get equityHistoryLoadMore => 'Load more distributions';
  String get equityRefreshStatement => 'Refresh statement';
  String get equityHistoryReferenceSearch =>
      'Find loaded distribution or ledger reference';
  String get equityHistorySort =>
      'Newest posting date first (loaded records only)';
  String get equityHistoryOrder =>
      'Records are paginated by reference, not posting date.';
  String get unableToLoadCurrentLegal => 'Unable to load current legal documents.';
  String get requiredLegalDocumentsAreUnavailable => 'Required legal documents are unavailable. Verification submission must remain blocked.';
  String get refreshLegalDocuments => 'Refresh legal documents';
  String get selectAPdfJpegOr => 'Select a PDF, JPEG or PNG file up to 5 MiB.';
  String get applicationSubmittedAwaitTheReview => 'Application submitted. Await the review decision.';
  String get submissionIsNotApprovalRefresh => 'Submission is not approval. Refresh verification status for the current decision.';
  String get requiredLegalDocumentsAreUnavailable2 => 'Required legal documents are unavailable. Submission is blocked.';
  String get verifyAllDetailsEvidenceAnd => 'Verify all details, evidence and accepted revisions before submitting. Submission does not approve your account.';
  String get viewReviewComments => 'View review comments';
  String get paymentRequestHistory => 'Payment request history';
  String get showingTheLatest50Requests => 'Showing the latest 50 requests only.';
  String get proofIsWithStaff => 'Proof is with staff.';
  String get allDirections => 'All directions';
  String get applyFilters => 'Apply filters';
  String get clearFilters => 'Clear filters';
  String get noBankAccountsAddedYet => 'No bank accounts added yet.';
  String get correctTheDetailsBelowAnd => 'Correct the details below and upload fresh proof to resubmit for verification.';
  String get aRejectedAccountRequiresA => 'A rejected account requires a new submission with fresh proof. Verification is required again.';
  String get recentVerificationHistory => 'Recent verification history';
  String get showingTheLatest20Recorded => 'Showing the latest 20 recorded events. Older events are not displayed.';
  String get youWillNotBeAble => 'You will not be able to withdraw to this account.';
  String get keep => 'Keep';
  String get remove => 'Remove';
  String get aRecentBankStatementOr => 'A recent bank statement or bank letter showing your name and the account number.';
  String get enterAValidUsdAmount => 'Enter a valid USD amount within your available balance and request limit.';
  String get reviewWithdrawalRequest => 'Review withdrawal request';
  String get back => 'Back';
  String get confirmRequest => 'Confirm request';
  String get selectVerifiedBank => 'Select verified bank';
  String get withdrawalHistory => 'Withdrawal history';
  String get noRecordedWithdrawals => 'No recorded withdrawals';
  String get recordedPayoutConfirmationNotAn => 'Recorded payout confirmation, not an external bank receipt.';
  String get historyLimitReachedRefreshTo => 'History limit reached. Refresh to view the latest requests.';
  String get recordedReviewEventsIncludingRemoved => 'Recorded review events, including removed accounts. Bank labels reflect current stored details, not historical snapshots.';
  String get noRecordedAccountHistory => 'No recorded account history';
  String get verifiedIdentityFieldsAreRead => 'Verified identity fields are read-only. Use the authorized verification process to request corrections.';
  String get noPostedSettlements => 'No posted settlements';
  String get unreadOnly => 'Unread only';
  String get markAsRead => 'Mark as read';
  String get developmentSignInUseA => 'Development sign-in. Use a verified API bearer token.';
  String get productionSignInIsNot => 'Production sign-in is not configured yet.';
  String get signInWithGoogleTo => 'Sign in with Google to check registration eligibility.';
  String get googleIdentityVerifiedCreateYour => 'Google identity verified. Create your investor profile. Identity verification and legal consent will be required before investment.';
  String get noIdentityApplicationHasBeen => 'No identity application has been submitted.';
  String get shareholderListing => 'Shareholder Listing';
  String get dealBrokerDepositWaived => 'Deal Broker deposit waived';
  String get depositWaived => 'Deposit waived';
  String get all => 'All';
  String get searchAndFilters => 'Search and filters';
  String get moreMatchingOpportunitiesAreAvailable => 'More matching opportunities are available.';
  String get editAmount => 'Edit amount';
  String get collectionInformationUnavailable => 'Collection information unavailable.';
  String get fundingBasedForecastUnavailable => 'Funding-based forecast unavailable.';
  String get legalDocuments => 'Legal documents';
  String applicationReference(String value) => 'Application reference: $value';
  String acknowledgedApplicationVersion(String value) => 'Acknowledged application version: $value';
  String revision2(String value) => 'Revision $value';
  String nationality(String value) => 'Nationality: $value';
  String countryOfResidence(String value) => 'Country of residence: $value';
  String identityDocument(String value) => 'Identity document: $value';
  String get reviewYourApplication => 'Review your application';
  String recordedRequestStatus(String value) => 'Recorded request status: $value';
  String expires(String value) => 'Expires: $value';
  String request(String value) => 'Request: $value';
  String beneficiary(String value) => 'Beneficiary: $value';
  String bank(String value) => 'Bank: $value';
  String account(String value) => 'Account: $value';
  String swift(String value) => 'SWIFT: $value';
  String transferReference(String value) => 'Transfer reference: $value';
  String usd(String value) => 'USD $value';
  String proof(String value) => 'Proof: $value';
  String get addABankAccount => 'Add a bank account';
  String availableBalance(String value) => 'Available balance · $value';
  String bankTransferRecorded(String value) => 'Bank transfer recorded: $value';
  String independentlyConfirmed(String value) => 'Independently confirmed: $value';
  String postedPayoutJournal(String value) => 'Posted payout journal: $value';
  String get personalDetails => 'Personal details';
  String allocation(String value) => 'Allocation: $value';
  String contribution(String value) => 'Contribution: $value';
  String holdingRevision(String value) => 'Holding revision: $value';
  String unread(String value) => 'Unread: $value';
  String delivered(String value) => 'Delivered: $value';
  String applicationRevision(String value) => 'Application · Revision $value';
  String treasuryStandInUsd(String value) => 'Treasury stand-in · USD $value';
  String fundingTargetUsd(String value) => 'Funding target · USD $value';
  String withdrawalHoldsUsd(String value) => 'Withdrawal holds · USD $value';
  String complianceHoldsUsd(String value) => 'Compliance holds · USD $value';
  String holdingsShown(String value) => 'Holdings shown: $value';
  String contributionReference(String value) => 'Contribution reference: $value';
  String ledgerReference(String value) => 'Ledger reference: $value';
  String walletDebitUsd(String value) => 'Wallet debit · USD $value';
  String shipmentStage(String value) => 'Shipment stage $value';
  String collectionStatus(String value) => 'Collection status · $value';
  String recordedFundingTime(String value) => 'Recorded funding time · $value';
  String get exploreOpportunities => 'Explore opportunities';
  String get shipmentProgress => 'Shipment progress';
  String stage(String value) => 'Stage $value';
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
