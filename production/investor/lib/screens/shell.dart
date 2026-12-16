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
      labels: [copy.home, copy.navExplore, copy.navInvestments, copy.wallet, copy.navYou],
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
  static const _art = [ShehnatArt.home, ShehnatArt.shipment,
    ShehnatArt.portfolio, ShehnatArt.wallet, ShehnatArt.profile];

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final wide = constraints.maxWidth >= 840 && constraints.maxHeight >= 480;
    final largeText = MediaQuery.textScalerOf(context).scale(14) >= 25;
    // Five equal destinations: use full labels only when their longest label
    // fits the actual tab width at the current text scale. At compact sizes
    // keep a visible selected destination caption and all five tooltips.
    final labelStyle = Theme.of(context).textTheme.bodySmall ?? const TextStyle(fontSize: 13);
    final tabWidth = constraints.maxWidth / labels.length;
    final showLabels = !largeText && labels.every((label) {
      final painter = TextPainter(text: TextSpan(text: label, style: labelStyle),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context), maxLines: 1)..layout();
      final fits = painter.width + 12 <= tabWidth;
      painter.dispose();
      return fits;
    });
    final extended = wide && constraints.maxWidth >= 1200 && !largeText;
    final railWidth = extended ? 200.0 : 96.0;
    final tokens = ShehnatTokens.of(context);
    return Scaffold(
      body: Row(
        children: [
          SizedBox(
            width: wide ? railWidth : 0,
            child: wide ? Semantics(
              container: true, label: InvestorStrings.of(context).navigation,
              child: SafeArea(
                child: NavigationRail(
                  backgroundColor: tokens.surface,
                  indicatorColor: tokens.surfaceSubtle,
                  useIndicator: true,
                  selectedIndex: selectedIndex, onDestinationSelected: onSelected,
                  extended: extended,
                  labelType: extended || largeText
                    ? NavigationRailLabelType.none : NavigationRailLabelType.selected,
                  leading: largeText ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                    child: ExcludeSemantics(child: Text(labels[selectedIndex],
                      key: const Key('rail-current-destination'),
                      textAlign: TextAlign.center, softWrap: true,
                      style: labelStyle.copyWith(color: tokens.ink))),
                  ) : null,
                  scrollable: true,
                  destinations: [
                    for (var i = 0; i < labels.length; i++)
                      NavigationRailDestination(
                        icon: Tooltip(message: labels[i], child: ShehnatIllustration(_art[i], size: 28)),
                        selectedIcon: Tooltip(message: labels[i], child: ShehnatIllustration(_art[i], size: 32)),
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!showLabels)
                ColoredBox(
                  color: tokens.surface,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                    child: ExcludeSemantics(child: Text(labels[selectedIndex],
                      key: const Key('compact-current-destination'),
                      textAlign: TextAlign.center,
                      style: labelStyle.copyWith(color: tokens.ink))),
                  ),
                ),
              NavigationBar(
                key: const Key('investor-bottom-navigation'),
                selectedIndex: selectedIndex, onDestinationSelected: onSelected,
                indicatorColor: tokens.surfaceSubtle,
                labelBehavior: showLabels ? NavigationDestinationLabelBehavior.alwaysShow :
                    NavigationDestinationLabelBehavior.alwaysHide,
                destinations: [
                  for (var i = 0; i < labels.length; i++)
                    NavigationDestination(
                      key: ValueKey('investor-destination-$i'),
                      icon: ShehnatIllustration(_art[i], size: 28),
                      selectedIcon: ShehnatIllustration(_art[i], size: 32),
                      label: labels[i], tooltip: labels[i]),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  });
}
