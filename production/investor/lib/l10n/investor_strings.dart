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
  String documentIdNreceiptIdNlocale(String p1, String p2, String p3, String p4) => 'Document ID: $p1\nReceipt ID: $p2\nLocale: $p3\nContent hash: $p4';
  String revision3(String p1, String p2) => 'Revision $p1 · $p2';
  String get pdfAndImages => 'PDF and images';
  String status2(String p1) => 'Status: $p1';
  String get startIdentityVerification => 'Start identity verification';
  String get nationality2 => 'Nationality';
  String get countryOfResidence2 => 'Country of residence';
  String get identityDocumentType => 'Identity document type';
  String scanned(String p1, String p2) => '$p1: $p2 — scanned';
  String reuse(String p1) => 'Reuse $p1';
  String upload(String p1) => 'Upload $p1';
  String iAcceptRevision(String p1, String p2) => 'I accept $p1, revision $p2';
  String get reviewIdentityVerification => 'Review identity verification';
  String revisionAccepted(String p1, String p2) => '$p1 — revision $p2 accepted';
  String get editApplication => 'Edit application';
  String get submitIdentityVerification => 'Submit identity verification';
  String get refreshVerificationStatus => 'Refresh verification status';
  String get addFunds => 'Add funds';
  String get paymentsNotAvailable => 'Payments not available';
  String get paymentInitiationIsNotAvailable => 'Payment initiation is not available here. Manual bank top-ups are recorded and independently verified by authorized staff. Do not send money using this screen or an unverified payment instruction.';
  String get manualBankFundingRequiresStaff => 'Manual bank funding requires staff verification of a USD transfer from an account in your own name. Managing a bank account does not initiate a payment.';
  String get aStaffRecordedTransferMay => 'A staff-recorded transfer may not appear here until it is approved. If a transfer is missing, refresh history and contact support with your existing transfer reference. Do not send another transfer to resolve missing history.';
  String get manageBankAccounts => 'Manage bank accounts';
  String unableToLoadPaymentHistory(String p1) => 'Unable to load payment history. No payment was initiated.$p1';
  String get noPaymentRequests => 'No payment requests';
  String transferReference2(String p1) => 'Transfer reference: $p1';
  String postedCreditJournal(String p1) => 'Posted credit journal: $p1';
  String postedReversalJournal(String p1) => 'Posted reversal journal: $p1';
  String unableToLoadOlderPayment(String p1) => 'Unable to load older payment requests. Retry or refresh.$p1';
  String get requestStatusIsNotProof => 'Request status is not proof of external payment. Refer to the wallet ledger for posted balances.';
  String get refreshHistory => 'Refresh history';
  String get returnToWallet => 'Return to wallet';
  String get sendTheExactAmountFrom => 'Send the exact amount from an account in your own name. A bank charge taken before the money arrives is your cost. Uploading proof does not credit the wallet.';
  String get amountToTransferUsd => 'Amount to transfer (USD)';
  String get getTransferReference => 'Get transfer reference';
  String get thisGivesYouAReference => 'This gives you a reference. It does not send money and it does not credit the wallet.';
  String get sendThatExactAmountWith => 'Send that exact amount with this reference, then upload the proof. Uploading proof does not credit the wallet.';
  String get uploadTransferProof => 'Upload transfer proof';
  String get enterAUsdAmountWithin => 'Enter a USD amount within the supported limit.';
  String get chooseAPdfJpegOr => 'Choose a PDF, JPEG or PNG file up to 5 MiB.';
  String get proofReceivedItDoesNot => 'Proof received. It does not credit the wallet. Staff still have to record it, and a different person has to approve it.';
  String usd2(String p1) => 'USD $p1';
  String get transactionTypeExactLedgerCode => 'Transaction type (exact ledger code)';
  String get leaveBlankForAllTypes => 'Leave blank for all types.';
  String get yyyyMmDd => 'YYYY-MM-DD';
  String get theFileIsTheServer => 'The file is the server statement for the whole period and is produced only when the server totals reconcile.';
  String get downloadCsv => 'Download CSV';
  String get downloadPdf => 'Download PDF';
  String get loadTheRemainingJournalsBefore => 'Load the remaining journals before downloading the statement.';
  String get unableToLoadStatement => 'Unable to load statement';
  String get unableToLoadOlderRecords => 'Unable to load older records';
  String get recentWalletActivity => 'Recent wallet activity';
  String get unableToLoadWalletActivity => 'Unable to load wallet activity';
  String get retryWalletActivity => 'Retry wallet activity';
  String get noRecordedWalletActivity => 'No recorded wallet activity';
  String get viewWalletStatement => 'View wallet statement';
  String get unableToLoadBankAccounts => 'Unable to load bank accounts. Refresh or sign in again.';
  String remove2(String p1) => 'Remove $p1';
  String setAsDefault(String p1) => 'Set $p1 as default';
  String get loadMoreAccounts => 'Load more accounts';
  String get refreshTheBankListBefore => 'Refresh the bank list before another submission.';
  String get refreshBankAccounts => 'Refresh bank accounts';
  String remove3(String p1) => 'Remove $p1?';
  String get bankCountry => 'Bank country';
  String get chooseBankProof => 'Choose bank proof';
  String get submitForVerification => 'Submit for verification';
  String get withdraw => 'Withdraw';
  String get requestRecorded => 'Request recorded';
  String referenceStatusNoExternalPayout(String p1, String p2) => 'Reference: $p1 · status: $p2. No external payout confirmed.';
  String get savedWithdrawalRequest => 'Saved withdrawal request';
  String bankReferenceResolveThisRequest(String p1, String p2) => '$p1 · bank reference $p2. Resolve this request before creating another.';
  String get checkRecordedOutcome => 'Check recorded outcome';
  String get retrySavedRequest => 'Retry saved request';
  String get withdrawalRequestsAreDisabledBy => 'Withdrawal requests are disabled by the server.';
  String get yourAccountHasAWithdrawal => 'Your account has a withdrawal restriction.';
  String get noEligibleVerifiedBankAccount => 'No eligible verified bank account. Add an account and wait for verification, then refresh withdrawal information.';
  String get loadMoreVerifiedBanks => 'Load more verified banks';
  String get amountUsd => 'Amount (USD)';
  String get reviewRequest => 'Review request';
  String get refreshWithdrawalInformation => 'Refresh withdrawal information';
  String statusHold(String p1, String p2) => 'Status: $p1 · hold: $p2';
  String get loadOlderWithdrawals => 'Load older withdrawals';
  String get unableToLoadMoreAccounts => 'Unable to load more accounts. Try again.';
  String get accountSubmittedItCanBe => 'Account submitted. It can be used after verification.';
  String get defaultBankPreferenceUpdated => 'Default bank preference updated.';
  String get accountRemoved => 'Account removed.';
  String unableToLoadOlderWithdrawals(String p1) => 'Unable to load older withdrawals. Retry or refresh.$p1';
  String unableToLoadMoreBanks(String p1) => 'Unable to load more banks. Refresh before continuing.$p1';
  String get noRecordedOutcomeFoundThe => 'No recorded outcome found. The original result is unresolved; keep this saved request.';
  String unableToConfirmTheSaved(String p1) => 'Unable to confirm the saved request. Do not create another.$p1';
  String get enterAPositiveUsdAmount => 'Enter a positive USD amount within the available balance and request limit.';
  String get unableToLoadAccountHistory => 'Unable to load account history. Refresh to try again.';
  String nVersion(String p1, String p2, String p3, String p4, String p5) => '$p1 · $p2 · $p3\n$p4 · version $p5';
  String get unableToLoadOlderEvents => 'Unable to load older events. Retry or refresh.';
  String get loadOlderAccountEvents => 'Load older account events';
  String get refreshAccountHistory => 'Refresh account history';
  String get displayName => 'Display name';
  String get saveDisplayName => 'Save display name';
  String get refreshPersonalDetails => 'Refresh personal details';
  String get enterADisplayNameOf => 'Enter a display name of 1 to 200 characters.';
  String get displayNameUpdated => 'Display name updated.';
  String postedCapitalUsd(String p1) => 'Posted capital · USD $p1';
  String postedProfitLossUsd(String p1) => 'Posted profit / loss · USD $p1';
  String recordedPayoutUsd(String p1) => 'Recorded payout · USD $p1';
  String get postedSettlement => 'Posted settlement';
  String capitalUsd(String p1) => 'Capital · USD $p1';
  String profitLossUsd(String p1) => 'Profit / loss · USD $p1';
  String get viewContribution => 'View contribution';
  String get enterValidNames => 'Enter valid names.';
  String get registrationCouldNotBeConfirmed => 'Registration could not be confirmed. Please retry or sign in again.';
  String get anotherContributionRequestIsBeing => 'Another contribution request is being resolved. Refresh before retrying.';
  String get anotherTabIsResolvingThis => 'Another tab is resolving this contribution. Refresh before retrying.';
  String get unableToSafelyLockThis => 'Unable to safely lock this contribution. Refresh or use a supported secure browser.';
  String get approvedTermsChangedReviewThe => 'Approved terms changed. Review the contribution again.';
  String get theSavedRequestIsNo => 'The saved request is no longer present. Refresh before making another contribution.';
  String get anExistingContributionMustBe => 'An existing contribution must be reviewed before retrying.';
  String get reviewTheCurrentFundingLimits => 'Review the current funding limits before confirming.';
  String get verificationOrPermissionsChangedRefresh => 'Verification or permissions changed. Refresh access before retrying.';
  String get notifications => 'Notifications';
  String get refreshNotifications => 'Refresh notifications';
  String get loadOlderNotifications => 'Load older notifications';
  String get theTitleIsTheStored => 'The title is the stored event. Amounts, bank details and reasons are not included. This screen does not confirm an external payment. Push and email are not available.';
  String unableToLoadNotificationsTry(String p1) => 'Unable to load notifications. Try again.$p1';
  String readStatusNotConfirmedRefresh(String p1) => 'Read status not confirmed. Refresh or retry.$p1';
  String get login => 'Login';
  String get createAccount => 'Create account';
  String get continueWithGoogle => 'Continue with Google';
  String get accessToken => 'Access token';
  String get continueLabel => 'Continue';
  String get cancelRegistration => 'Cancel registration';
  String get firstName => 'First name';
  String get createInvestorAccount => 'Create investor account';
  String get unableToLoadVerificationStatus => 'Unable to load verification status. Sign in again if your session expired.';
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
  String standInShareOfFunding(String p1) => 'Stand-in share of funding target · $p1';
  String minimumParticipationUsd(String p1) => 'Minimum participation · USD $p1';
  String get viewOpportunity => 'View opportunity';
  String get overview => 'Overview';
  String get availableWalletBalance => 'Available wallet balance';
  String netContributedCapitalUsd(String p1) => 'Net contributed capital · USD $p1';
  String get contributionsLessRefundsNotOutstanding => 'Contributions less refunds; not outstanding exposure after settlement.';
  String holdingsWithOtherListingStatuses(String p1) => 'Holdings with other listing statuses: $p1';
  String get partialSummaryMoreHoldingsAre => 'Partial summary — more holdings are available.';
  String get noOpportunitiesAvailable => 'No opportunities available';
  String get viewAllOpportunities => 'View all opportunities';
  String get opportunities => 'Opportunities';
  String get searchOpportunities => 'Search opportunities';
  String get refreshToRetryShipmentDiscovery => 'Refresh to retry shipment discovery.';
  String opportunitiesShown(String p1) => '$p1 opportunities shown';
  String get unableToLoadMoreOpportunities => 'Unable to load more opportunities. Retry or refresh.';
  String get opportunityDetails => 'Opportunity details';
  String get fundingOverview => 'Funding overview';
  String get participationTerms => 'Participation terms';
  String investorShareOfNetProfit(String p1) => 'Investor share · $p1% of net profit allocated across contributions';
  String plannedCycleDaysAfterFull(String p1) => 'Planned cycle · $p1 days after full funding';
  String expectedSaleProceedsUsd(String p1) => 'Expected sale proceeds · USD $p1';
  String dealBrokerDepositOfThe(String p1) => 'Deal Broker deposit · $p1% of the funding target';
  String get understandTheRisk => 'Understand the risk';
  String get expectedFiguresAreProjectionsNot => 'Expected figures are projections, not guaranteed outcomes. Capital is at risk. Fees and profit or loss allocation follow the listing’s approved financial rules.';
  String approvedTermsReference(String p1) => 'Approved terms reference: $p1';
  String financialRulesRevision(String p1, String p2) => 'Financial rules: $p1 · revision $p2';
  String get reviewParticipation => 'Review participation';
  String labelUsdAmount(String p1, String p2) => '$p1 · USD $p2';
  String get contributionConfirmed => 'Contribution confirmed';
  String get fundsCommitted => 'Funds committed';
  String get theExistingContributionWasRecovered => 'The existing contribution was recovered. It was not posted again.';
  String get thisConfirmationRecordsAnInternal => 'This confirmation records an internal wallet-to-listing ledger contribution. It does not confirm an external bank transfer.';
  String get viewInPortfolio => 'View in portfolio';
  String get viewWallet => 'View wallet';
  String get participate => 'Participate';
  String availableWalletBalanceUsd(String p1) => 'Available wallet balance · USD $p1';
  String remainingFundingUsd(String p1) => 'Remaining funding · USD $p1';
  String get verificationRequired => 'Verification required';
  String get anActiveApprovedInvestorAccount => 'An active, approved investor account is required to participate.';
  String get participationIsNotAvailableYet => 'Participation is not available yet';
  String get youCanReviewTheOpportunity => 'You can review the opportunity. Confirmation is unavailable until participation is enabled.';
  String get unconfirmedSubmission => 'Unconfirmed submission';
  String get aPreviousRequestMayHave => 'A previous request may have reached the server. Retry the same contribution to retrieve its result. Do not submit a different amount until it is resolved.';
  String get notConfirmed => 'Not confirmed';
  String get participationAmountUsd => 'Participation amount (USD)';
  String minimumUsdYouMayFund(String p1) => 'Minimum USD $p1. You may fund the exact remainder if it is below the minimum.';
  String get reviewContribution => 'Review contribution';
  String get approvedTermsChanged => 'Approved terms changed';
  String get editTheAmountAndReview => 'Edit the amount and review the current approved terms again.';
  String get savedRequest => 'Saved request';
  String get reviewYourContribution => 'Review your contribution';
  String financialRulesRevision2(String p1, String p2) => 'Financial rules · $p1, revision $p2';
  String get noProjectedPayoutIsPromised => 'No projected payout is promised. Settlement fees and profit or loss follow the approved terms.';
  String get iHaveReviewedTheTerms => 'I have reviewed the terms and understand that capital is at risk.';
  String get noContributionsYet => 'No contributions yet';
  String contributedUsd(String p1) => 'Contributed · USD $p1';
  String holdingRevision2(String p1) => 'Holding revision: $p1';
  String collectionClosed(String p1) => 'Collection closed · $p1';
  String expectedShipmentSaleUsd(String p1) => 'Expected shipment sale · USD $p1';
  String confirmedShipmentInvoiceUsd(String p1) => 'Confirmed shipment invoice · USD $p1';
  String recordedShipmentReceiptsUsd(String p1) => 'Recorded shipment receipts · USD $p1';
  String approvedShipmentShortfallUsd(String p1) => 'Approved shipment shortfall · USD $p1';
  String outstandingShipmentCollectionUsd(String p1) => 'Outstanding shipment collection · USD $p1';
  String get shipmentWideCollectionOnlyThis => 'Shipment-wide collection only; this is not your settlement or personal return.';
  String get yourContribution => 'Your contribution';
  String get totalContributed => 'Total contributed';
  String get recordedRefunds => 'Recorded refunds';
  String get moreContributionReferencesAreAvailable => 'More contribution references are available. The recorded total is supplied by the server.';
  String get contributionsAndRefundsAreRecorded => 'Contributions and refunds are recorded capital movements. This view does not calculate or claim a realised profit or a settlement payout.';
  String get viewListing => 'View listing';
  String get shipmentSchedule => 'Shipment schedule';
  String originalPlannedCycleDays(String p1) => 'Original planned cycle · $p1 days';
  String effectivePlannedCycleDays(String p1) => 'Effective planned cycle · $p1 days';
  String get fundingBasedScheduleUnavailableFor => 'Funding-based schedule unavailable for this revision.';
  String revisedExpectedShipmentCompletion(String p1) => 'Revised expected shipment completion · $p1';
  String get theServerReportsThatThe => 'The server reports that the shipment schedule is overdue.';
  String get thisIsAnOperationalShipment => 'This is an operational shipment estimate, not a settlement or payment date.';
  String recordedPaidExpensesUsd(String p1) => 'Recorded paid expenses · USD $p1';
  String recordedReceivedSalesUsd(String p1) => 'Recorded received sales · USD $p1';
  String get shipmentWideOperationalAmountsAre => 'Shipment-wide operational amounts are not your personal return.';
  String get noShipmentProgressRecorded => 'No shipment progress recorded';
  String shipmentStage2(String p1, String p2) => 'Shipment $p1 · stage $p2';
  String plannedStartDay(String p1) => 'Planned start · day $p1';
  String get withdrawalHold => 'Withdrawal hold';
  String get complianceHold => 'Compliance hold';
  String get withdrawalsRestricted => 'Withdrawals restricted';
  String get yourAccountCurrentlyHasA => 'Your account currently has a withdrawal restriction. Contact support for details.';
  String get walletAndEscrowBalancesAre => 'Wallet and escrow balances are internal ledger records. They do not themselves confirm external transfers or custody of actual funds.';
  String get fundingTarget => 'Funding target';
  String get startingInvestor => 'Starting Investor';
  String get investorCouldNotStartCheck => 'Investor could not start. Check your connection and try again.';
  String get thisInvestorBuildIsUnavailable => 'This Investor build is unavailable. Contact support for access.';
  String get welcome => 'Welcome';
  String get register => 'Register';
  String get shipmentDetail => 'Shipment detail';
  String get invest => 'Invest';
  String get investmentDetail => 'Investment detail';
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
