import 'package:shehnat_investor/features/activity/domain/account_event.dart';

import 'common_strings.dart' show signedDollars;

/// Copy used only by the wallet screens.
mixin WalletStrings {
  String get periodBalances => 'Wallet balances for this period';
  String get openingBalance => 'Opening balance';
  String get postedCredits => 'Credits';
  String get postedDebits => 'Debits';
  String get closingBalance => 'Closing balance to date';
  String get separateHolds => 'On hold';
  String get totalsUnavailable => 'Balances for this period are unavailable.';
  String get fromDay => 'From date (UTC)';
  String get throughDay => 'Through date (UTC, inclusive)';
  String get invalidPeriod =>
      'Enter both dates in YYYY-MM-DD order, with the earlier date first, or leave both blank.';
  String appliedPeriod(String from, String through) =>
      'Posted from $from through $through UTC';
  String get journalDetails => 'Transaction details';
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
  String get paymentRequestHistory => 'Payment request history';
  String get showingTheLatest50Requests =>
      'Showing the latest 50 requests only.';
  String get proofIsWithStaff => 'We are checking your proof.';
  String get allDirections => 'All directions';
  String get applyFilters => 'Apply filters';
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
  String get confirmRequest => 'Confirm request';
  String get selectVerifiedBank => 'Select verified bank';
  String get withdrawalHistory => 'Withdrawal history';
  String get noRecordedWithdrawals => 'No recorded withdrawals';
  String get historyLimitReachedRefreshTo =>
      'History limit reached. Refresh to view the latest requests.';
  String get noRecordedAccountHistory => 'No recorded account history';
  String get unreadOnly => 'Unread only';
  String get markAsRead => 'Mark as read';
  String recordedRequestStatus(String value) =>
      'Recorded request status: $value';
  String beneficiary(String value) => 'Beneficiary: $value';
  String bank(String value) => 'Bank: $value';
  String account(String value) => 'Account: $value';
  String swift(String value) => 'SWIFT: $value';
  String usd(String value) => signedDollars(value);
  String proof(String value) => 'Proof: $value';
  String get addABankAccount => 'Add a bank account';
  String bankTransferRecorded(String value) => 'Bank transfer recorded: $value';
  String independentlyConfirmed(String value) =>
      'Independently confirmed: $value';
  String get unreadCountUnavailable => 'Unread count unavailable';
  String unread(String value) => 'Unread: $value';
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
  String get unableToLoadOlderEvents =>
      'Unable to load older events. Retry or refresh.';
  String get loadOlderAccountEvents => 'Load older account events';
  String get refreshAccountHistory => 'Refresh account history';
  String get refreshNotifications => 'Refresh notifications';
  String get loadOlderNotifications => 'Load older notifications';
  String unableToLoadNotificationsTry(String p1) =>
      'Unable to load notifications. Try again.$p1';
  String readStatusNotConfirmedRefresh(String p1) =>
      'Read status not confirmed. Refresh or retry.$p1';
  String get withdrawalHold => 'Withdrawal hold';
  String get complianceHold => 'Compliance hold';
  String get yourAccountCurrentlyHasA =>
      'Your account currently has a withdrawal restriction. Contact support for details.';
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
  String get walletTransactionHistory => 'Wallet transaction history';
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
  String get noUnreadNotifications => 'No unread notifications';
  String get noNotifications => 'No notifications';
  String get unreadLabel => 'Unread';
  String get read => 'Read';
  String get bankFallback => 'Bank';
  String get requestCancelledTheWithdrawalHold =>
      'Request cancelled. The money is back in your wallet.';
  String get noMatchingEventsInThis =>
      'No matching events in this recent activity window.';
  String get openWalletHistory => 'Open wallet history';
  String get openNotificationInbox => 'Open notification inbox';
  String get requestSubmittedForReview =>
      'Request submitted. We will review it.';
  String savedRequestPending(String amount) =>
      '$amount. Check this request before creating another.';
  String get usdWireOnly => 'Deposits are by bank wire in US dollars only.';
  String get depositStepReference => 'Get your transfer reference';
  String get depositStepSend => 'Send the wire and upload proof';
  String get depositStepCheck => 'We check it, then add the money';
  String get openNotice => 'Open';
  String get holdsNotAvailable =>
      'Money on hold is not part of your available balance.';
}
