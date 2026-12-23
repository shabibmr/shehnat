import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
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
      labels: [copy.home, copy.navExplore, copy.navInvestments, copy.wallet, copy.navAccount],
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
    final showLabels = !largeText && constraints.maxWidth >= 390;
    final tokens = ShehnatTokens.of(context);
    return Scaffold(
      body: Row(
        children: [
          SizedBox(
            width: wide ? (constraints.maxWidth >= 1200 && !largeText ? 200 : 104) : 0,
            child: wide ? Semantics(
              container: true, label: InvestorStrings.of(context).navigation,
              child: SafeArea(
                child: NavigationRail(
                  backgroundColor: tokens.surface,
                  indicatorColor: tokens.surfaceSubtle,
                  selectedIndex: selectedIndex, onDestinationSelected: onSelected,
                  extended: constraints.maxWidth >= 1200 && !largeText,
                  leading: largeText ? Padding(padding: const EdgeInsets.all(8), child: Text(labels[selectedIndex], key: const Key('rail-current-destination'), textAlign: TextAlign.center)) : null,
                  labelType: largeText || constraints.maxWidth >= 1200 && !largeText
                    ? NavigationRailLabelType.none : NavigationRailLabelType.selected,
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
        child: Focus(
          key: const Key('investor-compact-keyboard'),
          onKeyEvent: (node,event) {
            if(event is! KeyDownEvent)return KeyEventResult.ignored;
            final rtl=Directionality.of(context)==TextDirection.rtl;
            final key=event.logicalKey;
            final int next;
            if(key==LogicalKeyboardKey.arrowRight){
              next=(selectedIndex+(rtl?-1:1))%labels.length;
            }else if(key==LogicalKeyboardKey.arrowLeft){
              next=(selectedIndex+(rtl?1:-1))%labels.length;
            }else if(key==LogicalKeyboardKey.home){
              next=0;
            }else if(key==LogicalKeyboardKey.end){
              next=labels.length-1;
            }else{return KeyEventResult.ignored;}
            onSelected(next);
            return KeyEventResult.handled;
          },
          child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: tokens.line)),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
          if(!showLabels) Text(labels[selectedIndex], key: const Key('compact-current-destination')),
          NavigationBar(
          selectedIndex: selectedIndex, onDestinationSelected: onSelected,
          labelBehavior: showLabels ? NavigationDestinationLabelBehavior.alwaysShow :
              NavigationDestinationLabelBehavior.alwaysHide,
          destinations: [
            for (var i = 0; i < labels.length; i++)
              NavigationDestination(key:ValueKey('investor-destination-$i'),icon: ShehnatIllustration(_art[i], size: 28), selectedIcon: ShehnatIllustration(_art[i], size: 32),
                label: labels[i], tooltip: labels[i]),
          ],
          ),
          ]),
        )),
      ),
    );
  });
}
