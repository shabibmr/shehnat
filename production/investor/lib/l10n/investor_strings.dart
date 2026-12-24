import 'package:material_ui/material_ui.dart';

import 'account_strings.dart';
import 'common_strings.dart';
import 'demo_strings.dart';
import 'help_strings.dart';
import 'explore_strings.dart';
import 'home_strings.dart';
import 'investment_strings.dart';
import 'wallet_strings.dart';

/// Common application copy, separated from widgets for future translation.
/// English is the only supported locale until complete reviewed translations
/// (including legal and financial copy) are available.
class InvestorStrings
    with
        CommonStrings,
        HomeStrings,
        ExploreStrings,
        AccountStrings,
        InvestmentStrings,
        WalletStrings,
        DemoStrings,
        HelpStrings {
  const InvestorStrings();
  static InvestorStrings of(BuildContext context) =>
      Localizations.of<InvestorStrings>(context, InvestorStrings) ??
      const InvestorStrings();
  static const delegate = _InvestorStringsDelegate();
  static const brandTitle = 'Shehnat Halal Investments';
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
