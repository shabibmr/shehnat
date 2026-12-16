import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return AdaptiveInvestorShell(
      selectedIndex: navigationShell.currentIndex,
      onSelected: (index) => navigationShell.goBranch(
        index, initialLocation: index == navigationShell.currentIndex,
      ),
      labels: [copy.home, copy.shipments, copy.portfolio, copy.wallet, copy.profile],
      body: navigationShell,
    );
  }
}

/// Keeps the navigation subtree in a stable slot when the viewport changes.
/// A rail on wide screens frees vertical space; compact screens retain tabs.
class AdaptiveInvestorShell extends StatelessWidget {
  const AdaptiveInvestorShell({
    super.key, required this.selectedIndex, required this.onSelected,
    required this.labels, required this.body,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<String> labels;
  final Widget body;
  static const _icons = [Icons.home_outlined, Icons.inventory_2_outlined,
    Icons.pie_chart_outline, Icons.account_balance_wallet_outlined, Icons.person_outline];
  static const _selectedIcons = [Icons.home, Icons.inventory_2,
    Icons.pie_chart, Icons.account_balance_wallet, Icons.person];

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final wide = constraints.maxWidth >= 840 && constraints.maxHeight >= 480;
    final largeText = MediaQuery.textScalerOf(context).scale(14) >= 25;
    final showLabels = !largeText && constraints.maxWidth >= 360;
    final tokens = ShehnatTokens.of(context);
    return Scaffold(
      body: Row(
        children: [
          SizedBox(
            width: wide ? (constraints.maxWidth >= 1200 && !largeText ? 200 : 96) : 0,
            child: wide ? Semantics(
              container: true, label: InvestorStrings.of(context).navigation,
              child: SafeArea(
                child: NavigationRail(
                  backgroundColor: tokens.surface,
                  indicatorColor: tokens.surfaceSubtle,
                  selectedIndex: selectedIndex, onDestinationSelected: onSelected,
                  extended: constraints.maxWidth >= 1200 && !largeText,
                  labelType: constraints.maxWidth >= 1200 && !largeText
                    ? NavigationRailLabelType.none : NavigationRailLabelType.selected,
                  scrollable: true,
                  destinations: [
                    for (var i = 0; i < labels.length; i++)
                      NavigationRailDestination(
                        icon: Tooltip(message: labels[i], child: Icon(_icons[i])),
                        selectedIcon: Tooltip(message: labels[i], child: Icon(_selectedIcons[i])),
                        label: Text(labels[i]),
                      ),
                  ],
                ),
              ),
            ) : const SizedBox.shrink(),
          ),
          SizedBox(
            width: wide ? 1 : 0,
            child: wide ? VerticalDivider(width: 1, color: tokens.line) : null,
          ),
          Expanded(child: body),
        ],
      ),
      bottomNavigationBar: wide ? null : Semantics(
        container: true, label: InvestorStrings.of(context).navigation,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: tokens.line)),
          ),
          child: NavigationBar(
          selectedIndex: selectedIndex, onDestinationSelected: onSelected,
          labelBehavior: showLabels ? NavigationDestinationLabelBehavior.alwaysShow :
              NavigationDestinationLabelBehavior.alwaysHide,
          destinations: [
            for (var i = 0; i < labels.length; i++)
              NavigationDestination(icon: Icon(_icons[i]), selectedIcon: Icon(_selectedIcons[i]),
                label: labels[i], tooltip: labels[i]),
          ],
          ),
        ),
      ),
    );
  });
}
