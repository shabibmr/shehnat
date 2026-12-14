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
  String allJournals(String count) => 'All posted wallet journals ($count). Type and direction filters only change the list below.';
  String balanceAsOf(String instant) => 'Records available at $instant';
  String get openingBalance => 'Opening balance';
  String get postedCredits => 'Credits';
  String get postedDebits => 'Debits';
  String get closingBalance => 'Closing balance to date';
  String get separateHolds => 'Holds are separate from the wallet balance.';
  String get withdrawalBalance => 'Withdrawal holds';
  String get complianceBalance => 'Compliance holds';
  String get statementIdentity => 'Statement snapshot reference';
  String get totalsUnavailable => 'Period balances unavailable. Only posted transactions are shown.';
  String get fromDay => 'From date (UTC)';
  String get throughDay => 'Through date (UTC, inclusive)';
  String get invalidPeriod => 'Enter both dates in YYYY-MM-DD order, with the earlier date first, or leave both blank.';
  String appliedPeriod(String from,String through) => 'Posted from $from through $through UTC';
  String get journalDetails => 'Transaction details';
  String journalReference(String id) => 'Journal reference · $id';
  String journalTime(String time) => 'Posted · $time';
  String journalCode(String code) => 'Ledger code · $code';
  String journalDirection(int sign) => switch (sign) {
    -1 => 'Wallet debit',
    1 => 'Wallet credit',
    _ => 'No net wallet change',
  };
  String get journalScope => 'The amount is the net change to your wallet for this journal. External payment is unconfirmed by this entry.';

  String get recentAccountActivity => 'Recent account activity';
  String get emptyActivity => 'No account activity yet';
  String get activityScope => 'Latest 20 wallet entries, requests and inbox deliveries. Requests do not confirm payment.';
  String activityLabel(AccountEventKind kind) => switch (kind) {
    AccountEventKind.wallet => 'Wallet entry posted',
    AccountEventKind.topUpRequest => 'Top-up requested',
    AccountEventKind.withdrawalRequest => 'Withdrawal requested',
    AccountEventKind.inbox => 'Inbox notification delivered',
  };
  String get listingFilter => 'Filter by listing status';
  String get viewActiveHoldings => 'View active holdings';
  String get viewCompletedHoldings => 'View completed holdings';
  String get loadedHoldingsOnly => 'Filters apply to loaded holdings. Load more to see older positions.';
  String get noMatchingHoldings => 'No matching holdings in the loaded records.';
  String listingGroup(ListingGroup group) => switch (group) {
    ListingGroup.all => 'All',
    ListingGroup.active => 'Active',
    ListingGroup.completed => 'Completed',
    ListingGroup.cancelled => 'Cancelled',
    ListingGroup.other => 'Other',
  };
  String listingStatus(String status) => 'Listing status · ${listingGroup(ListingGroup.fromStatus(status))}';

  String get allDirections => 'All directions';
  String get transactionDirection => 'Transaction direction';
  String get statementOrder => 'Transactions are paged by journal reference, not posting date.';
  String get allStatementDates => 'All available posting dates';
  String appliedStatementFilters(String direction, String? kind) =>
      'Applied filters: $direction; ${kind ?? "all transaction types"}';
  String get transactionType => 'Transaction type (exact ledger code)';
  String get allTransactionTypesHint => 'Leave blank for all types.';
  String get applyFilters => 'Apply filters';
  String get clearFilters => 'Clear filters';
  String get statementLoadFailed => 'Unable to load statement';
  String get noMatchingTransactions => 'No matching transactions';
  String get noWalletActivity => 'No recorded wallet activity';
  String get olderTransactionsFailed => 'Unable to load more records';
  String get loadOlderTransactions => 'Load more transactions';
  String get retryOlderTransactions => 'Retry loading more transactions';
  String get recentWalletActivity => 'Recent wallet activity';
  String get walletActivityFailed => 'Unable to load wallet activity';
  String get retryWalletActivity => 'Retry wallet activity';
  String get viewWalletStatement => 'View wallet statement';
  String get posted => 'Posted';
  String get notifications => 'Notifications';
  String get signInToContinue => 'Sign in to continue.';
  String get notificationPurpose => 'Your delivered in-app account notices.';
  String get loadingUnreadCount => 'Loading unread count';
  String get unreadCountUnavailable => 'Unread count unavailable';
  String get unreadOnly => 'Unread only';
  String get refreshNotifications => 'Refresh notifications';
  String get noUnreadNotifications => 'No unread notifications';
  String get noNotifications => 'No notifications';
  String get accountNotice => 'Account notice';
  String get unread => 'Unread';
  String get read => 'Read';
  String get markAsRead => 'Mark as read';
  String get loadOlderNotifications => 'Load older notifications';
  String get notificationScope => 'Detailed notification templates and external delivery are not available yet. Check the relevant account screens for current status.';
  String ledgerReference(String id) => 'Ledger $id';
  String unreadCount(String count) => 'Unread: $count';
  String deliveredAt(String instant) => 'Delivered: $instant';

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
  String get olderRecordsFailed => 'Unable to load more records. Existing records are retained. Retry or refresh.';
  String get verification => 'View verification status';
  String get timestampUnavailable => 'Server timestamp not supplied';
  String get amountUnavailable => 'Amount unavailable';
  String get viewAllHoldings => 'View all holdings';
  String get accountPortfolioTitle => 'Account-wide portfolio summary';
  String get loadedPortfolioTitle => 'Loaded holdings summary';
  String portfolioGross(String amount) => 'Recorded contributions · USD $amount';
  String portfolioRefunded(String amount) => 'Recorded refunds · USD $amount';
  String portfolioNet(String amount) => 'Net contributed capital · USD $amount';
  String accountHoldingCount(String count) => 'Account holdings: $count';
  String loadedHoldingCount(int count) => 'Holdings shown: $count';
  String activeHoldingCount(String count) => 'Active holdings: $count';
  String completedHoldingCount(String count) => 'Completed holdings: $count';
  String remainingStatusCount(String count) => 'Cancelled and other listing statuses: $count';
  String get portfolioScope => 'Contributions less refunds; not outstanding exposure after settlement. Listing status does not confirm settlement.';
  String get portfolioLoadedScope => 'Loaded records only; account-wide totals are unavailable.';
  String get equityHistoryFilterScope => 'Filter loaded distributions by UTC posting date. Results are not a complete period statement.';
  String get equityHistoryAnyDate => 'Any date';
  String equityHistoryFrom(String date) => 'From: $date';
  String equityHistoryThrough(String date) => 'Through: $date';
  String get equityHistoryClear => 'Clear dates';
  String equityHistoryCount(int count) => 'Matching loaded records: $count';
  String equityHistoryAmount(String amount) => 'Matching loaded amount: $amount';
  String get equityHistoryNoMatches => 'No matching loaded records. Other pages may contain matches.';
  String equityDistributionReference(String id) => 'Distribution: $id';
  String equityLedgerReference(String id) => 'Ledger: $id';
  String get equityTitle => 'Equity';
  String get equityAccessRequired => 'Shareholder access required.';
  String get equityAccountPurpose => 'Your shareholder account.';
  String get equityAccessFailed => 'Unable to verify shareholder access.';
  String get equityCapitalScope => 'Equity capital statements and distributions require approved financial rules. No ownership percentage or projected return is calculated here.';
  String get equityPostedDistributions => 'Posted treasury distributions';
  String get equityRefreshAccess => 'Refresh access';
  String get equityTreasuryTitle => 'Treasury profit';
  String get equityTreasuryPurpose => 'Your posted shareholder settlement distributions only.';
  String get equityTreasuryScope => 'These records are posted internal ledger distributions, not a projection or confirmation of external payment. Platform treasury balances are not disclosed.';
  String get equityStatementFailed => 'Unable to verify or load the statement. Refresh to retry.';
  String get equityNoDistributions => 'No posted shareholder distributions';
  String get equityHistoryLoadMore => 'Load more distributions';
  String get equityRefreshStatement => 'Refresh statement';
  String get equityHistoryReferenceSearch => 'Find loaded distribution or ledger reference';
  String get equityHistorySort => 'Newest posting date first (loaded records only)';
  String get equityHistoryOrder => 'Records are paginated by reference, not posting date.';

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
