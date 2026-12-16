import 'package:shehnat_investor/features/activity/domain/account_event.dart';
import 'package:shehnat_investor/features/portfolio/domain/listing_group.dart';
import 'package:material_ui/material_ui.dart';

/// Common application copy, separated from widgets for future translation.
/// English is the only supported locale until complete reviewed translations
/// (including legal and financial copy) are available.
String _dollar(String amount) => amount.startsWith('-')
    ? r'-$' + amount.substring(1) : r'$' + amount;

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
  String get navExplore => 'Explore';
  String get navInvestments => 'Investments';
  String get navYou => 'You';
  String get unableToLoad => 'We couldn’t load your information';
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
      'Recorded contributions · ${_dollar(amount)}';
  String portfolioRefunded(String amount) => 'Recorded refunds · ${_dollar(amount)}';
  String portfolioNet(String amount) => 'Contributions after refunds · ${_dollar(amount)}';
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
  String get tryTheDemo => 'Try Demo';
  String get demoInvitationTitle => 'Your first trade awaits.';
  String get demoInvitationBody => 'Explore with \$50,000 in virtual funds.';
  String get demoMode => 'Demo Mode';
  String get demoModeDescription => 'Practice with virtual money';
  String demoCycleDays(int days) => '$days days';
  String demoFundedPercent(String percent) => '$percent% funded';
  String get demoBanner => 'Demo — pretend money';
  String get exitDemo => 'Exit demo';
  String get resetDemo => 'Reset demo';
  String get resetDemoWarning =>
      'This deletes all demo data on this device and starts again.';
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
  String equityDashboardCount(int count, bool more) =>
      'Posted distributions loaded: $count${more ? '+' : ''}';
  String equityDashboardAmount(String amount) =>
      'Loaded posted amount: $amount';
  String get equityDashboardPartial =>
      'More posted distributions exist. These figures cover loaded records only, not a total or balance.';
  String get equityCapitalBalance => 'Capital balance and history';
  String get equityCapitalTitle => 'Equity capital';
  String get equityCapitalPurpose => 'The capital recorded for your account.';
  String get equityCapitalRecordedScope =>
      'These figures are recorded by Shehnat administration. They are not a ledger balance, valuation, ownership percentage or projected return, and they cannot be changed here.';
  String equityCapitalBalanceAmount(String amount) =>
      'Recorded capital balance: $amount';
  String get equityCapitalNone => 'No capital has been recorded for your account.';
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
  String equityCapitalReference(String id) => 'Entry: $id';
  String get equityHistoryOrder =>
      'Records are paginated by reference, not posting date.';
  String get unableToLoadCurrentLegal => 'Unable to load current legal documents.';
  String get requiredLegalDocumentsAreUnavailable => 'Required legal documents are unavailable. Verification submission must remain blocked.';
  String get refreshLegalDocuments => 'Refresh legal documents';
  String get selectAPdfJpegOr => 'Select a PDF, JPEG or PNG file up to 5 MiB.';
  String get applicationSubmittedAwaitTheReview => 'Application submitted. Await the review decision.';
  String get submissionIsNotApprovalRefresh => 'Submission is not approval. Refresh verification status for the current decision.';
  String get legalDocumentsUnavailableBlocked => 'Required legal documents are unavailable. Submission is blocked.';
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
  String get enterAValidUsdAmount => 'Enter a valid dollar amount within your available balance and request limit.';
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
  String get exploreOrigin => 'Origin';
  String get exploreDestination => 'Destination';
  String get exploreCountryUnavailable => 'Country name unavailable';
  String get explorePlannedCycle => 'Planned cycle after full funding';
  String get exploreCycleCaution => 'Planned duration, not a promised settlement date.';
  String get exploreFundingNotLoaded => 'Current funding not yet loaded';
  String get exploreLoadFunding => 'View current funding';
  String get exploreHideFunding => 'Hide current funding';
  String get exploreFundingScope => 'Current listing funding, read separately from the catalogue and approved terms.';
  String get exploreTermsScope => 'Approved listing terms; review the latest terms again before confirming a contribution.';
  String get exploreProjectionTitle => 'Listing-level projections';
  String get exploreExpectedSaleLabel => 'Expected sale proceeds';
  String get exploreExpectedMarginLabel => 'Expected listing margin';
  String get exploreCounterpartyTitle => 'Buyer and seller information';
  String get exploreCounterpartyUnavailable => 'Approved counterparty details are not available in this investor disclosure.';
  String get exploreDocumentsTitle => 'Shipment documents';
  String get exploreDocumentsUnavailable => 'No authorized shipment document preview or download is available in this view.';
  String get exploreRuleCaution => 'A financial rule reference alone does not establish Sharia approval or authorization to execute a financial transaction.';
  String get exploreFilterClose => 'Cancel';
  String get exploreReviewGate => 'Review is not a contribution. The participation screen checks current eligibility, funding and financial execution before confirmation.';
  String get explorePermissionRequired => 'Your account is not currently authorized to invest. You can read approved listing information.';
  String exploreActiveFilters(int count) => '$count active filters';
  String get exploreIllustrationScope => 'Illustrative commodity artwork, not a photograph or proof of the goods.';
  String get exploreNoLiveTracking => 'Recorded plan and milestones only. No live position or confirmed arrival time is provided.';
  String get moreMatchingOpportunitiesAreAvailable => 'More matching opportunities are available.';
  String get editAmount => 'Edit amount';
  String get collectionInformationUnavailable => 'Collection information unavailable.';
  String get fundingBasedForecastUnavailable => 'Funding-based forecast unavailable.';
  String get legalDocuments => 'Legal documents';
  String applicationReference(String value) => 'Application reference: $value';
  String acknowledgedApplicationVersion(String value) => 'Acknowledged application version: $value';
  String revisionLabel(String value) => 'Revision $value';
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
  String usd(String value) => _dollar(value);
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
  String get unreadCountUnavailable => 'Unread count unavailable';
  String unread(String value) => 'Unread: $value';
  String delivered(String value) => 'Delivered: $value';
  String applicationRevision(String value) => 'Application · Revision $value';
  String treasuryStandInUsd(String value) => 'Treasury stand-in · ${_dollar(value)}';
  String fundingTargetUsd(String value) => 'Funding target · ${_dollar(value)}';
  String get moneyReservedForWithdrawal => 'Money reserved for withdrawal';
  String get moneyReservedForCompliance => 'Compliance holds';
  String withdrawalHoldsUsd(String value) => 'Money reserved for withdrawal · ${_dollar(value)}';
  String complianceHoldsUsd(String value) => 'Compliance holds · ${_dollar(value)}';
  String holdingsShown(String value) => 'Holdings shown: $value';
  String contributionReference(String value) => 'Contribution reference: $value';
  String ledgerReference(String value) => 'Ledger reference: $value';
  String walletDebitUsd(String value) => 'Wallet debit · ${_dollar(value)}';
  String shipmentStage(String value) => 'Shipment stage $value';
  String collectionStatus(String value) => 'Collection status · $value';
  String recordedFundingTime(String value) => 'Recorded funding time · $value';
  String get exploreOpportunities => 'Explore opportunities';
  String get shipmentProgress => 'Shipment progress';
  String stage(String value) => 'Stage $value';
  String consentReceiptDetails(String p1, String p2, String p3, String p4) => 'Document ID: $p1\nReceipt ID: $p2\nLocale: $p3\nContent hash: $p4';
  String revisionWithStatus(String p1, String p2) => 'Revision $p1 · $p2';
  String get pdfAndImages => 'PDF and images';
  String statusLabel(String p1) => 'Status: $p1';
  String get startIdentityVerification => 'Start identity verification';
  String get kycJourneyTitle => 'Your verification journey';
  String get kycJourneyHint => 'Complete the current application sections, then review before submitting. Progress here is preparation, not approval.';
  String kycJourneyProgress(int count, int total) => '$count of $total preparation sections have the required entries or selections';
  String get kycPersonalSection => 'Personal information';
  String get kycAddressSection => 'Address and residence';
  String get kycFinancialSection => 'Financial background';
  String get kycEvidenceSection => 'Identity and address evidence';
  String get kycLegalSection => 'Current legal documents';
  String get kycReviewSection => 'Review and submit';
  String get kycFieldsEntered => 'Details entered — validation at review';
  String get kycEvidenceSelected => 'Required clean scans selected — not approval';
  String get kycSingleEvidenceSelected => 'Clean scanned version selected — not approval';
  String get kycLegalSelected => 'Current revisions selected — not yet recorded';
  String get kycNeedsAttention => 'Needs attention';
  String get kycReviewPending => 'Review still required';
  String get kycEvidenceMissing => 'No clean scanned version selected';
  String get kycEvidenceGuide => 'Select a PDF, JPEG or PNG up to 5 MiB. Evidence is selected only after a confirmed clean scan or explicit reuse of eligible recorded evidence. A clean scan is not identity approval.';
  String get kycFilePicking => 'Selecting and checking file';
  String get kycProcessing => 'Processing request. Await the recorded result.';
  String get kycRecoveryGuide => 'Refresh the recorded application and evidence before retrying. Do not submit again until the outcome is known.';
  String get kycFinancialGuide => 'Provide the occupation and source of funds requested by the existing application. Do not enter account passwords or payment credentials.';
  String get kycAddressGuide => 'Use your current residential address and country of residence. Optional fields are marked.';
  String get kycPersonalGuide => 'Enter the personal details requested by your identity application. Review the exact details before submitting.';
  String get kycLegalEnglish => 'Published language: English';
  String get kycNoValue => 'Not provided';
  String get kycSelectedForSubmission => 'Selected for this submission';
  String get kycViewRecordedConsents => 'View recorded legal acceptance receipts';
  String get kycHideRecordedConsents => 'Hide recorded legal acceptance receipts';
  String get kycBankLater => 'Bank account setup is separate and available only when your account is eligible.';
  String get kycContinueApplication => 'Continue identity application';
  String get kycCorrectApplication => 'Correct your application';
  String get kycOpenStatus => 'View verification status';
  String get kycDocumentInventoryScope => 'Recorded documents belonging to your account. File retrieval and verification evidence are not provided by this inventory.';
  String get kycDocumentInventoryHint => 'The recorded status is metadata, not proof of a clean scan, verified identity or permission to invest.';
  String get kycFilterDocuments => 'Filter by document type';
  String get kycConsentHistoryNotice => 'Recorded consent receipts are not a separate digital signature or a copy of retired legal text.';
  String get nationalityLabel => 'Nationality';
  String get residenceLabel => 'Country of residence';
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
  String get manualBankFundingRequiresStaff => 'Manual bank funding requires staff verification of a dollar transfer from an account in your own name. Managing a bank account does not initiate a payment.';
  String get aStaffRecordedTransferMay => 'A staff-recorded transfer may not appear here until it is approved. If a transfer is missing, refresh history and contact support with your existing transfer reference. Do not send another transfer to resolve missing history.';
  String get manageBankAccounts => 'Manage bank accounts';
  String unableToLoadPaymentHistory(String p1) => 'Unable to load payment history. No payment was initiated.$p1';
  String get noPaymentRequests => 'No payment requests';
  String transferReferenceLine(String p1) => 'Transfer reference: $p1';
  String postedCreditJournal(String p1) => 'Posted credit journal: $p1';
  String postedReversalJournal(String p1) => 'Posted reversal journal: $p1';
  String unableToLoadOlderPayment(String p1) => 'Unable to load older payment requests. Retry or refresh.$p1';
  String get requestStatusIsNotProof => 'Request status is not proof of external payment. Refer to the wallet ledger for posted balances.';
  String get refreshHistory => 'Refresh history';
  String get returnToWallet => 'Return to wallet';
  String get sendTheExactAmountFrom => 'Send the exact amount from an account in your own name. A bank charge taken before the money arrives is your cost. Uploading proof does not credit the wallet.';
  String get amountToTransferUsd => 'Amount to transfer (\$)';
  String get getTransferReference => 'Get transfer reference';
  String get thisGivesYouAReference => 'This gives you a reference. It does not send money and it does not credit the wallet.';
  String get sendThatExactAmountWith => 'Send that exact amount with this reference, then upload the proof. Uploading proof does not credit the wallet.';
  String get uploadTransferProof => 'Upload transfer proof';
  String get enterAUsdAmountWithin => 'Enter a dollar amount within the supported limit.';
  String get chooseAPdfJpegOr => 'Choose a PDF, JPEG or PNG file up to 5 MiB.';
  String get proofReceivedNoCredit => 'Proof received. It does not credit the wallet. Staff still have to record it, and a different person has to approve it.';
  String usdAmount(String p1) => _dollar(p1);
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
  String removeAccountTooltip(String p1) => 'Remove $p1';
  String setAsDefault(String p1) => 'Set $p1 as default';
  String get loadMoreAccounts => 'Load more accounts';
  String get refreshTheBankListBefore => 'Refresh the bank list before another submission.';
  String get refreshBankAccounts => 'Refresh bank accounts';
  String removeAccountTitle(String p1) => 'Remove $p1?';
  String get bankCountry => 'Bank country';
  String get chooseBankProof => 'Choose bank proof';
  String get submitForVerification => 'Submit for verification';
  String get withdraw => 'Withdraw';
  String get requestRecorded => 'Request recorded';
  String referenceStatusNoExternalPayout(String p1, String p2) => 'Reference: $p1 · status: $p2. No external payout is confirmed, and this screen does not release the hold or complete the ledger.';
  String get savedWithdrawalRequest => 'Saved withdrawal request';
  String bankReferenceResolveThisRequest(String p1, String p2) => '$p1 · bank reference $p2. Resolve this request before creating another.';
  String get checkRecordedOutcome => 'Check recorded outcome';
  String get retrySavedRequest => 'Retry saved request';
  String get withdrawalRequestsAreDisabledBy => 'Withdrawal requests are disabled by the server.';
  String get yourAccountHasAWithdrawal => 'Your account has a withdrawal restriction.';
  String get noEligibleVerifiedBankAccount => 'No eligible verified bank account. Add an account and wait for verification, then refresh withdrawal information.';
  String get loadMoreVerifiedBanks => 'Load more verified banks';
  String get amountUsd => 'Amount (\$)';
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
  String get enterAPositiveUsdAmount => 'Enter a positive dollar amount within the available balance and request limit.';
  String get unableToLoadAccountHistory => 'Unable to load account history. Refresh to try again.';
  String holdingRowDetails(String p1, String p2, String p3, String p4, String p5) => '$p1 · $p2 · $p3\n$p4 · version $p5';
  String get unableToLoadOlderEvents => 'Unable to load older events. Retry or refresh.';
  String get loadOlderAccountEvents => 'Load older account events';
  String get refreshAccountHistory => 'Refresh account history';
  String get displayName => 'Display name';
  String get saveDisplayName => 'Save display name';
  String get refreshPersonalDetails => 'Refresh personal details';
  String get enterADisplayNameOf => 'Enter a display name of 1 to 200 characters.';
  String get displayNameUpdated => 'Display name updated.';
  String postedCapitalUsd(String p1) => 'Posted capital · ${_dollar(p1)}';
  String postedProfitLossUsd(String p1) => 'Posted profit / loss · ${_dollar(p1)}';
  String recordedPayoutUsd(String p1) => 'Recorded payout · ${_dollar(p1)}';
  String get postedSettlement => 'Posted settlement';
  String capitalUsd(String p1) => 'Capital · ${_dollar(p1)}';
  String profitLossUsd(String p1) => 'Profit / loss · ${_dollar(p1)}';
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
  String get createAnAccount => 'Create an account';
  // Companion copy is presentation only; it never determines eligibility.
  String get welcomeRisk => 'Returns are not guaranteed. You may lose some or all of your invested capital.';
  String companionGreeting(String name) => 'Welcome, $name';
  String get companionWelcome => 'Welcome to your investment journey';
  String get companionOverview => 'Your money, investments and recorded trade updates, in one place.';
  String get companionChecking => 'Checking your account information.';
  String get companionUnavailable => 'We couldn’t confirm your account status. Refresh to see the latest information.';
  String get companionVerification => 'Complete your identity verification before investing.';
  String get companionReview => 'Your verification is awaiting a decision. View your verification for the latest recorded status.';
  String get companionCorrection => 'Your verification needs attention. Review the requested corrections.';
  String get companionRestricted => 'Your account has restrictions. View your verification for the current status.';
  String get companionStatusAction => 'View your verification';
  String get homeNextAction => 'Your next step';
  String get homeStartVerification => 'Start your verification';
  String get homeResumeVerification => 'Continue your verification';
  String get homeReviewCorrections => 'Review requested corrections';
  String get homeRefreshAccess => 'Refresh account information';
  String get homeReadInvestments => 'View your investments';
  String get homeFollowActive => 'Follow your active investments';
  String get homeReviewPosted => 'Review your recorded results';
  String get homeOpenLatestNotice => 'Read delivered notices';
  String get homeOpenHolding => 'Open investment journey';
  String get homeExploreFirst => 'Explore your first opportunity';
  String get homeFirstInvestmentHint => 'Review the trade, its terms and the risk of loss before deciding.';
  String get homeReviewOnly => 'You can review opportunities. Participation requires current permission and enabled financial execution.';
  String get homePrivacyHide => 'Hide wallet balance and holds';
  String get homePrivacyShow => 'Show wallet balance and holds';
  String get homeWalletHidden => 'Wallet balance and holds hidden on Home. Other financial records remain visible.';
  String get homeWalletOpen => 'Open wallet';
  String get homeLedgerScope => 'Internal ledger balance and separate holds. Not a bank balance or proof of external custody.';
  String get homeFundsUnavailable => 'New investment confirmation is not enabled in this wallet response. Other request availability is checked separately.';
  String get homeBalanceUnknown => 'Wallet balance unavailable';
  String get homeContributionLabel => 'Contributions after refunds';
  String get homeGrossLabel => 'Recorded contributions';
  String get homeRefundLabel => 'Recorded refunds';
  String get homeActiveTitle => 'Your active investments';
  String get homeActiveLoaded => 'Active investments in the loaded holdings only';
  String get homeNoActiveLoaded => 'No active holdings in the loaded records.';
  String get homeNoHoldings => 'No investments recorded yet.';
  String get homeOperationalScope => 'Recorded operational progress is not a settlement or external payment confirmation.';
  String get homeNoSettlementSchedule => 'No confirmed settlement schedule available.';
  String get homeOperationalDateUnavailable => 'Operational completion date unavailable.';
  String homeOperationalDate(String date) => 'Expected operational completion: $date';
  String homeStage(int stage) => switch(stage) {
    0 => 'Funding open', 1 => 'Goods purchased', 2 => 'Loaded',
    3 => 'At sea', 4 => 'Customs cleared', 5 => 'Goods sold',
    6 => 'Settlement paid (recorded stage)', _ => 'Recorded stage $stage',
  };
  String get homePostedScope => 'Account-wide posted allocation totals, not a forecast, bank payout or current asset value.';
  String get homePostedProfit => 'Posted profit / loss';
  String get homePostedCapital => 'Posted capital';
  String get homePostedPayout => 'Recorded allocation payout';
  String get homePostedUnavailable => 'Posted settlement summary unavailable';
  String get homeLatestNotice => 'Latest recorded inbox delivery';
  String get homeDemoHint => 'Synthetic records only. No real funds or real-money commands in Demo.';
  String get homeExitDemo => 'Exit demo';
  String get homeOwnership => 'Your authorized ownership information';
  String get welcomeTitle => 'Welcome to SHEHNAT';
  String get welcomeSubtitle => 'Take part in real-world trade and follow your investment journey.';
  String get welcomeTerms => 'Review the published terms and privacy notice during identity verification. Continuing here does not record acceptance.';
  String get authWorking => 'Checking your session or completing sign-in. Please keep this screen open.';
  String get authUnavailable => 'Sign-in is unavailable in this build. Contact support for access.';
  String get authDevelopmentEntry => 'Development sign-in';
  String get authRegistrationUnavailable => 'Account creation is unavailable in this build.';
  String get authReturnToWelcome => 'Return to welcome';
  String get registrationLegalContext => 'Creating your profile does not verify your identity or authorize investing. Review and accept the current published documents during identity verification.';
  String get registrationCheckOutcome => 'Check registration again';
  String get secureSignIn => 'Secure sign in';
  String get heroLead => 'Your money. Real trade. ';
  String get heroAccent => 'Shared growth';
  String get heroTail => '.';
  String get heroSubtitle => 'Sharia-compliant trade investments, settled in US dollars.';
  String get stepFund => 'Explore';
  String get stepFundCaption => 'Review a trade and its terms';
  String get stepShip => 'Follow';
  String get stepShipCaption => 'See recorded trade progress';
  String get stepEarn => 'Settlement';
  String get stepEarnCaption => 'Understand the recorded outcome';
  String get orDivider => 'or';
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
  String minimumParticipationUsd(String p1) => 'Minimum participation · ${_dollar(p1)}';
  String get viewOpportunity => 'View opportunity';
  String get overview => 'Overview';
  String get availableWalletBalance => 'Available wallet balance';
  String netContributedCapitalUsd(String p1) => 'Contributions after refunds · ${_dollar(p1)}';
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
  String get fundingProgressRoundedDown => 'Funding progress (rounded down to 0.01%)';
  String get fundingProgressUnavailable => 'Funding progress unavailable';
  String get browseShipmentsShortcut => 'Browse shipments';
  String get openPortfolioShortcut => 'Open portfolio';
  String get participationTerms => 'Participation terms';
  String investorShareOfNetProfit(String p1) => 'Investor share · $p1% of net profit allocated across contributions';
  String plannedCycleDaysAfterFull(String p1) => 'Planned cycle · $p1 days after full funding';
  String expectedSaleProceedsUsd(String p1) => 'Expected sale proceeds · ${_dollar(p1)}';
  String dealBrokerDepositOfThe(String p1) => 'Deal Broker deposit · $p1% of the funding target';
  String get understandTheRisk => 'Understand the risk';
  String get expectedFiguresAreProjectionsNot => 'Expected figures are projections, not guaranteed outcomes. Capital is at risk. Fees and profit or loss allocation follow the listing’s approved financial rules.';
  String approvedTermsReference(String p1) => 'Approved terms reference: $p1';
  String financialRulesRevision(String p1, String p2) => 'Financial rules: $p1 · revision $p2';
  String get reviewParticipation => 'Review participation';
  String labelUsdAmount(String p1, String p2) => '$p1 · ${_dollar(p2)}';
  String get contributionConfirmed => 'Contribution confirmed';
  String get fundsCommitted => 'Funds committed';
  String get theExistingContributionWasRecovered => 'The existing contribution was recovered. It was not posted again.';
  String get thisConfirmationRecordsAnInternal => 'This confirmation records an internal wallet-to-listing ledger contribution. It does not confirm an external bank transfer.';
  String get viewInPortfolio => 'View in portfolio';
  String get viewWallet => 'View wallet';
  String get participate => 'Participate';
  String availableWalletBalanceUsd(String p1) => 'Available wallet balance · ${_dollar(p1)}';
  String remainingFundingUsd(String p1) => 'Remaining funding · ${_dollar(p1)}';
  String get verificationRequired => 'Verification required';
  String get anActiveApprovedInvestorAccount => 'An active, approved investor account is required to participate.';
  String get participationIsNotAvailableYet => 'Participation is not available yet';
  String get youCanReviewTheOpportunity => 'You can review the opportunity. Confirmation is unavailable until participation is enabled.';
  String get unconfirmedSubmission => 'Unconfirmed submission';
  String get aPreviousRequestMayHave => 'A previous request may have reached the server. Retry the same contribution to retrieve its result. Do not submit a different amount until it is resolved.';
  String get notConfirmed => 'Not confirmed';
  String get participationAmountUsd => 'Participation amount (\$)';
  String minimumUsdYouMayFund(String p1) => 'Minimum ${_dollar(p1)}. You may fund the exact remainder if it is below the minimum.';
  String get reviewContribution => 'Review contribution';
  String get contributionStepAmount => '1 of 3 · Choose your amount';
  String get contributionStepReview => '2 of 3 · Review your terms';
  String get contributionStepReceipt => '3 of 3 · Recorded contribution';
  String get contributionStepRecovery => 'Resolve the saved request';
  String get contributionStepProcessing => 'Checking and processing your contribution';
  String get contributionProcessingHint => 'Wait for a validated receipt. Do not submit again or assume that funds have been committed.';
  String get contributionReviewHint => 'Reviewing does not move money. You decide whether to confirm after reviewing the approved terms.';
  String get contributionLimitsTitle => 'Current contribution limits';
  String get contributionLimitsScope => 'Available wallet balance, remaining listing funding and minimum participation are separate server records. Limits are checked again before a new request.';
  String get contributionExactEntry => 'Enter USD using a decimal point and at most two decimal places. No rounding is applied.';
  String get contributionDebitLabel => 'Wallet debit on successful confirmation';
  String get contributionSavedDebitLabel => 'Original requested wallet debit';
  String get contributionReviewAmountLabel => 'Your reviewed contribution';
  String get contributionSavedAmountLabel => 'Original saved contribution amount';
  String get contributionRiskAcknowledgment => 'I have reviewed the terms and understand that capital is at risk.';
  String get contributionRecoveryAcknowledgment => 'I want to resolve the saved request using its original amount and terms.';
  String get contributionFeesUnavailable => 'An itemized fee amount and your final profit or loss are not supplied by this review. No personal payout is calculated here.';
  String get contributionReviewAgain => 'Refresh and review an eligible opportunity before confirming.';
  String get contributionIdentityUnavailable => 'Current account information could not be matched. Refresh before reviewing or retrying.';
  String get contributionRecoveryHelp => 'If you leave this screen, return to this same opportunity under the same account to recover the saved request. Do not create another request while the outcome is unknown.';
  String get contributionRecoveryBlocked => 'Recovery cannot proceed until current access, wallet and execution checks pass. The saved request is retained.';
  String get contributionReceiptScope => 'Validated contribution and ledger references';
  String get contributionReceiptHint => 'Your contribution is recorded. The listing may still be collecting funding, and this receipt does not establish settlement or an external payment.';
  String get contributionRefreshReview => 'Refresh current information';
  String get contributionPendingRefreshHint => 'If an earlier submission is unresolved, refresh and reopen the same opportunity. Never treat unavailable information as a failed contribution.';
  String get approvedTermsChanged => 'Approved terms changed';
  String get editTheAmountAndReview => 'Edit the amount and review the current approved terms again.';
  String get savedRequest => 'Saved request';
  String get reviewYourContribution => 'Review your contribution';
  String financialRulesRevisionLine(String p1, String p2) => 'Financial rules · $p1, revision $p2';
  String get noProjectedPayoutIsPromised => 'No projected payout is promised. Settlement fees and profit or loss follow the approved terms.';
  String get iHaveReviewedTheTerms => 'I have reviewed the terms and understand that capital is at risk.';
  String get noContributionsYet => 'No contributions yet';
  String contributedUsd(String p1) => 'Contributed · ${_dollar(p1)}';
  String holdingRevisionLine(String p1) => 'Holding revision: $p1';
  String collectionClosed(String p1) => 'Collection closed · $p1';
  String expectedShipmentSaleUsd(String p1) => 'Expected shipment sale · ${_dollar(p1)}';
  String confirmedShipmentInvoiceUsd(String p1) => 'Confirmed shipment invoice · ${_dollar(p1)}';
  String recordedShipmentReceiptsUsd(String p1) => 'Recorded shipment receipts · ${_dollar(p1)}';
  String approvedShipmentShortfallUsd(String p1) => 'Approved shipment shortfall · ${_dollar(p1)}';
  String outstandingShipmentCollectionUsd(String p1) => 'Outstanding shipment collection · ${_dollar(p1)}';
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
  String recordedPaidExpensesUsd(String p1) => 'Recorded paid expenses · ${_dollar(p1)}';
  String recordedReceivedSalesUsd(String p1) => 'Recorded received sales · ${_dollar(p1)}';
  String get shipmentWideOperationalAmountsAre => 'Shipment-wide operational amounts are not your personal return.';
  String get noShipmentProgressRecorded => 'No shipment progress recorded';
  String shipmentStageLine(String p1, String p2) => 'Shipment $p1 · stage $p2';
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
  String get completeTheIdentityApplicationBefore => 'Complete the identity application before submitting.';
  String get correctTheRequestedDetailsAnd => 'Correct the requested details and evidence before resubmission.';
  String get resubmissionIsUnavailableContactSupport => 'Resubmission is unavailable. Contact support for exceptional owner reopening.';
  String get awaitTheReviewDecision => 'Await the review decision.';
  String get identityVerificationCompleted => 'Identity verification completed.';
  String get noSubmissionActionIsAvailable => 'No submission action is available.';
  String get completeAllRequiredFieldsWithin => 'Complete all required fields within their length limits.';
  String get useAnInternationalMobileNumber => 'Use an international mobile number.';
  String get enterAValidDateOf => 'Enter a valid date of birth; applicants must be at least 18.';
  String get selectNationalityAndResidence => 'Select nationality and residence.';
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
  String get unableToLoadOrCreate => 'Unable to load or create verification. Refresh before retrying.';
  String sendTheExactAmountWith(String p1) => 'Send the exact amount with reference $p1 from an account in your own name. Uploading proof does not credit the wallet.';
  String get proofIsWithStaffThe => 'Proof is with staff. The wallet is not credited until a different person approves the transfer.';
  String get awaitingRecordedPaymentConfirmationNo => 'Awaiting recorded payment confirmation. No payment is initiated here.';
  String get processingIsRecordedRefreshTo => 'Processing is recorded. Refresh to check for updates; do not send another payment based on this status.';
  String get underReviewARecordedRequest => 'Under review. A recorded request is not proof of payment.';
  String get creditIsRecordedOnThe => 'Credit is recorded on the request. Check the posted wallet ledger independently.';
  String get aPostedCreditJournalIs => 'A posted credit journal is linked. Check the wallet ledger for your current balance; this is not proof of external payment.';
  String get aReversalIsRecordedBut => 'A reversal is recorded, but no reversal journal is linked here. Check the wallet ledger and contact support if unexpected.';
  String get aPostedReversalJournalIs => 'A posted reversal journal is linked. Check the wallet ledger and contact support if unexpected.';
  String get failureIsRecordedThisScreen => 'Failure is recorded. This screen cannot establish whether an external transfer occurred.';
  String get expiryIsRecordedDoNot => 'Expiry is recorded. Do not infer that external funds were returned.';
  String get verifiedInvestorAccessIsRequired => 'Verified investor access is required.';
  String get aTransferRequestDoesNot => 'A transfer request does not credit the wallet.';
  String get theTransferReferenceWasNot => 'The transfer reference was not confirmed. Refresh history before trying again.';
  String get theProofWasNotConfirmed => 'The proof was not confirmed. Refresh history before uploading again.';
  String get transferInstructionsAreNotAvailable => 'Transfer instructions are not available. Do not send money.';
  String get bankTransfersAreNotAvailable => 'Bank transfers are not available.';
  String get thisAccountCannotRequestA => 'This account cannot request a transfer right now.';
  String get proofIsAlreadyWithStaff => 'Proof is already with staff. Refresh history.';
  String get thisRequestIsAlreadyWith => 'This request is already with staff. Refresh history.';
  String get thisRequestDoesNotMatch => 'This request does not match the earlier amount. Refresh history before trying again.';
  String get transferReferenceNotCreated => 'The transfer reference was not created. Check the amount and try again.';
  String get theProofWasNotAccepted => 'The proof was not accepted. Check the file and try again.';
  String get thisPeriodIsTooLarge => 'This period is too large to download in one file.';
  String theStatementFileIsNot(String p1) => 'The statement file is not available.$p1';
  String get statementFileUnavailable => 'The statement file is not available.';
  String get posted => 'Posted';
  String ledger(String p1) => 'Ledger $p1';
  String get awaitingApprovalFundsAreHeld => 'Awaiting approval. Funds are held.';
  String get approvedForPayoutFundsRemain => 'Approved for payout. Funds remain held; payment is not confirmed.';
  String get payoutProcessingIsRecordedFunds => 'Payout processing is recorded. Funds remain held; payment is not confirmed.';
  String get payoutRecordedAsPaidNo => 'Payout recorded as paid; no payout journal is linked here.';
  String get payoutConfirmedByTheServer => 'Payout confirmed by the server. The withdrawal hold was consumed.';
  String get payoutFailureConfirmedTheWithdrawal => 'Payout failure confirmed. The withdrawal hold was released; check the wallet ledger.';
  String get requestRejectedTheWithdrawalHold => 'Request rejected. The withdrawal hold was released; check the wallet ledger.';
  String get theRecordedStatusAndHold => 'The recorded status and hold cannot establish the payout outcome. Refresh or contact support.';
  String get verified => 'Verified';
  String get waitingForVerification => 'Waiting for verification';
  String get submittedForVerification => 'Submitted for verification';
  String get resubmittedForVerification => 'Resubmitted for verification';
  String get removed => 'Removed';
  String get accountSuffixUnavailable => 'Account suffix unavailable';
  String get defaultBank => 'Default bank';
  String get unableToChooseTheProof => 'Unable to choose the proof document. Try again.';
  String get fillInTheCountryBank => 'Fill in the country, bank, holder, SWIFT/BIC, an IBAN or account number, and attach proof.';
  String get theProofFileChangedOr => 'The proof file changed or could not be read. Choose it again.';
  String get unableToReadTheProof => 'Unable to read the proof document. Choose it again.';
  String get signInToContinue => 'Sign in to continue.';
  String get requestAnInternalWithdrawalHold => 'Request an internal withdrawal hold. Approval is not an external payment.';
  String get enterTheBankAndAccount => 'Enter the bank and account holder names, up to 200 characters each.';
  String get theIbanCountryDoesNot => 'The IBAN country does not match the selected bank country.';
  String get chooseFreshSupportingProofBefore => 'Choose fresh supporting proof before submitting again.';
  String get theIbanIsNotValid => 'The IBAN is not valid. Check it against your statement.';
  String get theAccountNumberIsNot => 'The account number is not valid.';
  String get enterAnIbanOrAn => 'Enter an IBAN or an account number.';
  String get theSwiftBicCodeIs => 'The SWIFT/BIC code is not valid.';
  String get accountsInThisCountryCannot => 'Accounts in this country cannot be accepted.';
  String get theProofDocumentCouldNot => 'The proof document could not be used. Choose it again.';
  String get thisAccountIsAlreadyOn => 'This account is already on your list.';
  String get thisAccountHasAnOpen => 'This account has an open withdrawal and cannot be removed yet.';
  String get thisAccountChangedTheList => 'This account changed. The list has been refreshed.';
  String get bankAccountsRefreshedReviewThe => 'Bank accounts refreshed. Review the list before submitting another account.';
  String get theAccountWasNotConfirmed => 'The account was not confirmed. Refresh bank accounts and review the list before submitting again.';
  String get accountNotConfirmedCheckList => 'The account was not confirmed. Check the list, then try again.';
  String get defaultPreferenceWasNotConfirmed => 'Default preference was not confirmed. Review the refreshed list.';
  String get theRemovalWasNotConfirmed => 'The removal was not confirmed. Check the list.';
  String unableToLoadWithdrawalInformation(String p1) => 'Unable to load withdrawal information. Refresh before continuing.$p1';
  String requestRecordedWithdrawalHistoryCould(String p1) => 'Request recorded; withdrawal history could not be refreshed. Refresh information to view it.$p1';
  String get outcomeNotConfirmedRefreshAccess => 'Outcome not confirmed. Refresh access and keep the saved request.';
  String get anotherWindowIsResolvingThis => 'Another window is resolving this request. Refresh before continuing.';
  String get requestNotDispatchedRefreshAccess => 'Request not dispatched. Refresh access before continuing.';
  String get anotherWindowIsResolvingA => 'Another window is resolving a withdrawal. Refresh before continuing.';
  String get requestWasNotConfirmedRefresh => 'Request was not confirmed. Refresh before trying again.';
  String get theServerRefusedThisRetry => 'The server refused this retry. The original outcome remains unresolved. Check the recorded outcome or contact support; do not create another.';
  String get resultIsUnresolvedRetryOnly => 'Result is unresolved. Retry only this saved request; do not create another.';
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
  String get yourProfileChangedRefreshAnd => 'Your profile changed. Refresh and review the latest details before saving.';
  String get updateCouldNotBeConfirmed => 'Update could not be confirmed. Refresh before retrying.';
  String get unableToLoadProfileRefresh => 'Unable to load profile. Refresh to retry.';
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
  String get yourDeliveredInAppAccount => 'Your delivered in-app account notices.';
  String get enterYourDisplayName => 'Enter your display name';
  String shareholderReserveSplit(String shareholder, String reserve) =>
      'Shareholder / Reserve split of treasury profit · $shareholder / $reserve';
  String get internalWalletLedger => 'Internal wallet ledger';
  String get portfolioLoadedPage => 'Portfolio · loaded page';
  String get portfolioLoadedRecords => 'Portfolio · loaded records';
  String get portfolioSummary => 'Portfolio summary';
  String get category => 'Category';
  String get originCountry => 'Origin country';
  String get destinationCountry => 'Destination country';
  String get noMatchingOpportunities => 'No matching opportunities';
  String get refreshOrChangeYourFilters => 'Refresh or change your filters.';
  String get fundingOpen => 'Funding open';
  String get fundingUnavailable => 'Funding unavailable';
  String get fundsRaised => 'Funds raised';
  String get remainingFunding => 'Remaining funding';
  String get minimumParticipation => 'Minimum participation';
  String get legacyRequestRecoveryOnlyNo => 'Legacy request: recovery only; no new contribution can be posted.';
  String originalReviewedRevisionRevisionCurrent(String p1, String p2, String p3) => 'Original reviewed revision: $p1, $p2 revision $p3. Current details below may differ; retry uses only the saved request.';
  String participationAmountUsdTitle(String p1) => 'Participation amount · ${_dollar(p1)}';
  String get lastContribution => 'Last contribution';
  String get yourRecordedContributions => 'Your recorded contributions';
  String get yourContributionRecords => 'Your contribution records';
  String currentApprovedListingStage(String p1) => 'Current approved listing stage $p1';
  String holdingRevisionStage(String p1) => 'Holding revision stage $p1';
  String get internalLedger => 'Internal ledger';
  String get walletTransactionHistory => 'Wallet transaction history';
  String get awaitingConfirmedSale => 'Awaiting confirmed sale';
  String get awaitingPayment => 'Awaiting payment';
  String get partiallyCollected => 'Partially collected';
  String get fullyPaid => 'Fully paid';
  String get shortfallUnderReview => 'Shortfall under review';
  String get approvedShortfallRecorded => 'Approved shortfall recorded';
  String get writtenOff => 'Written off';
  String get yourSessionHasExpiredSign => 'Your session has expired. Sign in again.';
  String get anApprovedInvestorAccountIs => 'An approved investor account is required. Check your verification status.';
  String get thisListingIsUnavailableOr => 'This listing is unavailable or you do not have access.';
  String get selectAnExactHoldingRevision => 'Select an exact holding revision or contact support before relying on its totals.';
  String get financialRecordsChangedWhileLoading => 'Financial records changed while loading older pages. Refresh to obtain a consistent view.';
  String get yourWalletIsNotAvailable => 'Your wallet is not available yet. Complete verification or contact support.';
  String get participationUnavailableNoConfirmation => 'Participation is not available yet. No new confirmation was received.';
  String get theApprovedTermsChangedRefresh => 'The approved terms changed. Refresh and review the current terms before a new contribution.';
  String get thisOlderRequestHasNo => 'This older request has no recorded review. No new contribution can be posted; contact support to reconcile it.';
  String get theSavedRequestDoesNot => 'The saved request does not match the recorded contribution. Contact support to reconcile it.';
  String get theContributionCouldNotBe => 'The contribution could not be accepted. Check your balance, remaining funding and account eligibility.';
  String get tooManyRequestsWaitA => 'Too many requests. Wait a moment before trying again.';
  String get weCouldNotConfirmThe => 'We could not confirm the request. Please try again.';
  String get weCouldNotLoadOr => 'We could not load or confirm this request. Check your connection and try again.';
  String get enterAPositiveAmountWithin => 'Enter a positive amount within the supported request limit.';
  String get theAmountExceedsYourAvailable => 'The amount exceeds your available wallet balance.';
  String get theAmountExceedsTheRemaining => 'The amount exceeds the remaining funding.';
  String get meetTheMinimumParticipationAmount => 'Meet the minimum participation amount, or fund the exact remaining balance.';
  String get asOf => 'As of';
  String get currentVersionsAcceptedOnThe => 'Current versions accepted on the server.';
  String get acceptanceIsRecordedOnlyWhen => 'Acceptance is recorded only when your complete identity verification application is submitted.';
  String get selectAnIdentityDocumentType => 'Select an identity document type.';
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
  String get legalDocumentsChangedRefreshAnd => 'Legal documents changed. Refresh and accept the current versions.';
  String get submissionCouldNotBeConfirmed => 'Submission could not be confirmed. Refresh application status before retrying.';
  String get uploadWasNotConfirmedRefresh => 'Upload was not confirmed. Refresh verification status to recover scanned evidence before retrying.';
  String get loadOlderPaymentRequests => 'Load older payment requests';
  String get retryOlderPaymentRequests => 'Retry older payment requests';
  String get noMatchingTransactions => 'No matching transactions';
  String get loadOlderTransactions => 'Load older transactions';
  String get retryLoadingOlderTransactions => 'Retry loading older transactions';
  String get bankName => 'Bank name';
  String get bankBranchNameIfApplicable => 'Bank branch name (if applicable)';
  String get accountHolderName => 'Account holder name';
  String get ibanIfTheAccountHas => 'IBAN (if the account has one)';
  String get accountNumberIfThereIs => 'Account number (if there is no IBAN)';
  String get postedSettlementReturns => 'Posted settlement returns';
  String get signOutCouldNotBe => 'Sign-out could not be completed. Retry sign-out before restoring a session.';
  String get signInCredentialIsMissing => 'Sign-in credential is missing.';
  String get googleSignInIsNot => 'Google sign-in is not configured.';
  String get unableToCompleteTheSession => 'Unable to complete the session operation.';
  String get noUnreadNotifications => 'No unread notifications';
  String get noNotifications => 'No notifications';
  String get unreadLabel => 'Unread';
  String get read => 'Read';
  String get retrySignOut => 'Retry sign-out';
  String get retrySession => 'Retry session';
  String get enterYourFirstName => 'Enter your first name';
  String get loadingVerificationStatus => 'Loading verification status';
  String get verificationStatusUnavailable => 'Verification status unavailable';
  String get newApprovedOpportunitiesWillAppear => 'New approved opportunities will appear here.';
  String get retryMoreOpportunities => 'Retry more opportunities';
  String get loadMoreOpportunities => 'Load more opportunities';
  String get confirmedContribution => 'Confirmed contribution';
  String get confirmContribution => 'Confirm contribution';
  String get retrySameContribution => 'Retry same contribution';
  String get yourConfirmedContributionsWillAppear => 'Your confirmed contributions will appear here.';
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
  String get enterAUsdAmountWithUpTo => 'Enter a dollar amount with up to two decimal places.';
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
    'AUTH-02' => 'Offer login and account creation.',
    'AUTH-03' => 'Sign in with Google to access your Investor account.',
    'REG-01' => 'Create an individual Investor account using your verified Google email.',
    'REG-04' => 'Upload identity and address evidence, then submit the application.',
    'REG-12' => 'Show pending, returned or rejected review, and the reason.',
    'DASH-01' => 'Investor home. Live listings come from the discovery API.',
    'SHP-01' => 'Browse live shipment opportunities.',
    'SHP-03' => 'Review shipment figures, funding progress and current investment terms.',
    'SHP-11' => 'Enter a dollar contribution and review the approved terms before confirming.',
    'INV-01' => 'Active, completed and cancelled holdings, plus posted settlements.',
    'INV-03' => 'View shipment progress and posted return information for this holding.',
    'WAL-01' => 'View your available balance, holds and transaction history.',
    'WAL-02' => 'View payment request history. Funding is unavailable until an approved payment mechanism is connected.',
    'WAL-04' => 'Add and manage the bank accounts you can be paid to.',
    'WAL-05' => 'Request a withdrawal against a verified bank account. Server approval and internal hold rules apply.',
    'PROF-01' => 'Personal details, KYC, notifications and sign out.',
    'PROF-02' => 'View your notifications and mark them as read.',
    'EQ-01' => 'View the equity information available to your account.',
    'EQ-07' => 'View the Treasury distributions posted to your account.',
    'EQ-04' => 'View the capital balance and history recorded for your account.',
    _ => '',
  };
  String get requestCancelledTheWithdrawalHold => 'Request cancelled. The withdrawal hold was released; check the wallet ledger.';
  String get sourceFiltersApplyOnlyTo =>
      'Source filters apply only to this recent activity window.';
  String get noMatchingEventsInThis =>
      'No matching events in this recent activity window.';
  String get openWalletHistory =>
      'Open wallet history';
  String get openNotificationInbox =>
      'Open notification inbox';
  String productCategory(String a) =>
      'Product category · $a';
  String get shareholderListing2 =>
      'Shareholder Listing';
  String get depositWaived2 =>
      'Deposit waived';
  String fundingTargetUsd2(String a) =>
      'Funding target · ${_dollar(a)}';
  String expectedListingMarginUsd(String a) =>
      'Expected listing margin · ${_dollar(a)}';
  String get expectedSaleMinusExpectedCost =>
      'Expected sale minus expected cost. Not an investor entitlement.';
  String get routeAndLogistics =>
      'Route and logistics';
  String approvedOriginCountry(String a) =>
      'Approved origin country · $a';
  String approvedDestinationCountry(String a) =>
      'Approved destination country · $a';
  String get theseAreTheCountriesRecorded =>
      'These are the countries recorded in the approved listing, not a confirmed transport itinerary.';
  String get detailedRouteFreightTransportAnd =>
      'Detailed route, freight, transport and container information is unavailable in the current investor disclosure.';
  String listingReference(String a) =>
      'Listing reference: $a';
  String get riskAndComplianceInformation =>
      'Risk and compliance information';
  String get theGeneralCapitalRiskWarning =>
      'The general capital-risk warning is not an investment-specific legal disclosure.';
  String get projectedSaleProceedsAreFor =>
      'Projected sale proceeds are for the listing, not an individual investor payout.';
  String get investmentSpecificRiskDisclosuresDetailed =>
      'Investment-specific risk disclosures, detailed fee terms and compliance approval evidence are not provided by the current listing disclosure.';
  String get currentFundingAllocation =>
      'Current funding allocation';
  String get brokerDepositRequirementWaived =>
      'Broker deposit requirement waived';
  String get currentFundingProjectionReadSeparately =>
      'Current funding projection, read separately from the approved review. Required amounts are not evidence of payment or a breakdown of actual contributions.';
  String get commodityDetails =>
      'Commodity details';
  String productCategoryReference(String a) =>
      'Product category reference · $a';
  String get approvedItemDescriptionsQuantitiesAnd =>
      'Approved item descriptions, quantities and measurement units are not available in the current investor disclosure.';
  String get currentOperationalShipmentPlan =>
      'Current operational shipment plan';
  String get currentOperationalInformationIsRead =>
      'Current operational information is read separately from the investment review. It does not establish the reviewed terms revision or a settlement date.';
  String currentOperationalStage(String a) =>
      'Current operational stage · $a';
  String expectedCostUsd(String a) =>
      'Expected cost · ${_dollar(a)}';
  String expectedSaleUsd(String a) =>
      'Expected sale · ${_dollar(a)}';
  String recordedPaidExpensesUsd2(String a) =>
      'Recorded paid expenses · ${_dollar(a)}';
  String recordedReceivedSalesUsd2(String a) =>
      'Recorded received sales · ${_dollar(a)}';
  String get shipmentWideOperationalAmountsAre2 =>
      'Shipment-wide operational amounts are not your personal return.';
  String get operationalCompletionIsNotA =>
      'Operational completion is not a settlement or payment date.';
  String originalPlannedCycleDays2(String a) =>
      'Original planned cycle · $a days';
  String effectivePlannedCycleDays2(String a) =>
      'Effective planned cycle · $a days';
  String get fundingBasedShipmentForecastUnavailable =>
      'Funding-based shipment forecast unavailable.';
  String recordedFundingTime2(String a) =>
      'Recorded funding time · $a';
  String expectedOperationalCompletion(String a) =>
      'Expected operational completion · $a';
  String get theServerReportsTheOperational =>
      'The server reports the operational schedule is overdue.';
  String get noShipmentMilestonesReturned =>
      'No shipment milestones returned.';
  String shipmentStage2(String a, String b) =>
      'Shipment $a · stage $b';
  String plannedStartDay2(String a) =>
      'Planned start · day $a';
  String get noRecordedMilestonesForThis =>
      'No recorded milestones for this shipment.';
  String stageRecorded(String a, String b) =>
      'Stage $a recorded $b';
  String submittedReviewRevision(String a) =>
      'Submitted review revision: $a';
  String submittedRuleRevision(String a, String b) =>
      'Submitted rule: $a · revision $b';
  String get theseAreTheReferencesSent =>
      'These are the references sent with the saved request, not a separate server-issued legal agreement receipt.';
  String get originalReviewReferenceUnavailableFor =>
      'Original review reference unavailable for this recovered request.';
  String get walletUnavailableForParticipation =>
      'Wallet unavailable for participation';
  String get refreshToObtainAValid =>
      'Refresh to obtain a valid dollar wallet balance before confirming.';
  String get currentFundingOrEligibilityChanged =>
      'Current funding or eligibility changed';
  String get originalTermsAreNotAvailable =>
      'Original terms are not available in the current response. Current listing terms are not substituted.';
  String get myDocuments => 'My documents';
  String get myDocuments2 =>
      'My documents';
  String get refreshDocuments =>
      'Refresh documents';
  String get unableToLoadDocumentsRefresh =>
      'Unable to load documents. Refresh or sign in again.';
  String get showingUpToRecordedDocuments =>
      'Showing up to 100 recorded documents. Additional records may exist.';
  String get allCategories =>
      'All categories';
  String get noMatchingRecordedDocuments =>
      'No matching recorded documents.';
  String recordedStatus(String a) =>
      'Recorded status: $a';
  String created(String a) =>
      'Created: $a';
  String documentReference(String a) =>
      'Document reference: $a';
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
