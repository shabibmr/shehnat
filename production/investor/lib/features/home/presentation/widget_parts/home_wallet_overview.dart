part of '../home_overview.dart';

/// Scope-keyed presentation-only privacy; no persisted financial state.
class HomeWalletOverview extends StatefulWidget {
  const HomeWalletOverview({
    super.key,
    this.hideAmounts,
    this.onPrivacyChanged,
  });
  final bool? hideAmounts;
  final ValueChanged<bool>? onPrivacyChanged;
  @override
  State<HomeWalletOverview> createState() => _HomeWalletOverviewState();
}
