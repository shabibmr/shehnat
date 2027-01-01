enum ScreenGroup { investor, equity }

/// Presentation route ownership; never a permission or redirect decision.
enum ScreenDestination { entry, onboarding, home, explore, investments, wallet, account }

class AppScreen {
  const AppScreen({
    required this.id,
    required this.path,
    required this.group,
    required this.destination,
  });

  final String id;
  final String path;
  final ScreenGroup group;
  final ScreenDestination destination;
}

/// Investor routes. Session restore is rendered on Welcome.
const investorScreens = <AppScreen>[
  AppScreen(
    id: 'AUTH-02',
    path: '/welcome',
    group: ScreenGroup.investor,
    destination: ScreenDestination.entry,
  ),
  AppScreen(
    id: 'AUTH-03',
    path: '/login',
    group: ScreenGroup.investor,
    destination: ScreenDestination.entry,
  ),
  AppScreen(
    id: 'REG-01',
    path: '/register',
    group: ScreenGroup.investor,
    destination: ScreenDestination.onboarding,
  ),
  AppScreen(
    id: 'REG-04',
    path: '/kyc',
    group: ScreenGroup.investor,
    destination: ScreenDestination.onboarding,
  ),
  AppScreen(
    id: 'REG-12',
    path: '/kyc/status',
    group: ScreenGroup.investor,
    destination: ScreenDestination.onboarding,
  ),
  AppScreen(
    id: 'DASH-01',
    path: '/home',
    group: ScreenGroup.investor,
    destination: ScreenDestination.home,
  ),
  AppScreen(
    id: 'SHP-01',
    path: '/shipments',
    group: ScreenGroup.investor,
    destination: ScreenDestination.explore,
  ),
  AppScreen(
    id: 'SHP-03',
    path: '/shipments/:id',
    group: ScreenGroup.investor,
    destination: ScreenDestination.explore,
  ),
  AppScreen(
    id: 'SHP-11',
    path: '/shipments/:id/invest',
    group: ScreenGroup.investor,
    destination: ScreenDestination.explore,
  ),
  AppScreen(
    id: 'INV-01',
    path: '/portfolio',
    group: ScreenGroup.investor,
    destination: ScreenDestination.investments,
  ),
  AppScreen(
    id: 'INV-03',
    path: '/portfolio/:id',
    group: ScreenGroup.investor,
    destination: ScreenDestination.investments,
  ),
  AppScreen(
    id: 'WAL-01',
    path: '/wallet',
    group: ScreenGroup.investor,
    destination: ScreenDestination.wallet,
  ),
  AppScreen(
    id: 'WAL-02',
    path: '/wallet/add',
    group: ScreenGroup.investor,
    destination: ScreenDestination.wallet,
  ),
  AppScreen(
    id: 'WAL-04',
    path: '/profile/bank-accounts',
    group: ScreenGroup.investor,
    destination: ScreenDestination.account,
  ),
  AppScreen(
    id: 'WAL-05',
    path: '/wallet/withdraw',
    group: ScreenGroup.investor,
    destination: ScreenDestination.wallet,
  ),
  AppScreen(
    id: 'PROF-01',
    path: '/profile',
    group: ScreenGroup.investor,
    destination: ScreenDestination.account,
  ),
  AppScreen(
    id: 'PROF-03',
    path: '/profile/documents',
    group: ScreenGroup.investor,
    destination: ScreenDestination.account,
  ),
  AppScreen(
    id: 'PROF-04',
    path: '/profile/activity',
    group: ScreenGroup.investor,
    destination: ScreenDestination.account,
  ),
  AppScreen(
    id: 'PROF-05',
    path: '/profile/settings',
    group: ScreenGroup.investor,
    destination: ScreenDestination.account,
  ),
  AppScreen(
    id: 'PROF-02',
    path: '/profile/notifications',
    group: ScreenGroup.investor,
    destination: ScreenDestination.account,
  ),
  AppScreen(
    id: 'PROF-06',
    path: '/profile/details',
    group: ScreenGroup.investor,
    destination: ScreenDestination.account,
  ),
  AppScreen(
    id: 'PROF-07',
    path: '/profile/account-statement',
    group: ScreenGroup.investor,
    destination: ScreenDestination.account,
  ),
  AppScreen(
    id: 'PROF-08',
    path: '/profile/my-trades',
    group: ScreenGroup.investor,
    destination: ScreenDestination.account,
  ),
  AppScreen(
    id: 'PROF-09',
    path: '/profile/gains-and-losses',
    group: ScreenGroup.investor,
    destination: ScreenDestination.account,
  ),
  AppScreen(
    id: 'PROF-10',
    path: '/profile/profit-and-loss',
    group: ScreenGroup.investor,
    destination: ScreenDestination.account,
  ),
];

/// Three extra routes, shown only when equity access is on.
const equityScreens = <AppScreen>[
  AppScreen(
    id: 'EQ-01',
    path: '/profile/equity',
    group: ScreenGroup.equity,
    destination: ScreenDestination.account,
  ),
  AppScreen(
    id: 'EQ-04',
    path: '/profile/equity/capital',
    group: ScreenGroup.equity,
    destination: ScreenDestination.account,
  ),
  AppScreen(
    id: 'EQ-07',
    path: '/profile/equity/treasury',
    group: ScreenGroup.equity,
    destination: ScreenDestination.account,
  ),
];

AppScreen screenById(String id) {
  return [
    ...investorScreens,
    ...equityScreens,
  ].firstWhere((screen) => screen.id == id);
}
