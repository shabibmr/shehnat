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
  String get addFunds => 'Add funds';
  String get withdraw => 'Withdraw';
  String get notifications => 'Notifications';
  String get returnToWallet => 'Return to wallet';
  String get login => 'Login';
  String get createAccount => 'Create account';
  String get signOut => 'Sign out';
  String get continueWithGoogle => 'Continue with Google';
  String get continueAction => 'Continue';
  String get amountUnavailable => 'Amount unavailable';
  String get timestampUnavailable => 'Server timestamp not supplied';
  String get source => 'Source';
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
