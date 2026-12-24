part of '../shell.dart';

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
