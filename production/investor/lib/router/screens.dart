enum ScreenGroup { investor, equity }

class AppScreen {
  const AppScreen({
    required this.id,
    required this.path,
    required this.group,
  });

  final String id;
  final String path;
  final ScreenGroup group;
}

/// Investor routes. Session restore is rendered on Welcome.
const investorScreens = <AppScreen>[
  AppScreen(
    id: 'AUTH-02',
    path: '/welcome',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'AUTH-03',
    path: '/login',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'REG-01',
    path: '/register',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'REG-04',
    path: '/kyc',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'REG-12',
    path: '/kyc/status',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'DASH-01',
    path: '/home',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'SHP-01',
    path: '/shipments',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'SHP-03',
    path: '/shipments/:id',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'SHP-11',
    path: '/shipments/:id/invest',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'INV-01',
    path: '/portfolio',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'INV-03',
    path: '/portfolio/:id',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'WAL-01',
    path: '/wallet',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'WAL-02',
    path: '/wallet/add',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'WAL-04',
    path: '/profile/bank-accounts',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'WAL-05',
    path: '/wallet/withdraw',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'PROF-01',
    path: '/profile',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'PROF-02',
    path: '/profile/notifications',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'PROF-DOCS',
    path: '/profile/documents',
    group: ScreenGroup.investor,
  ),
];

/// Three extra routes, shown only when equity access is on.
const equityScreens = <AppScreen>[
  AppScreen(
    id: 'EQ-01',
    path: '/profile/equity',
    group: ScreenGroup.equity,
  ),
  AppScreen(
    id: 'EQ-04',
    path: '/profile/equity/capital',
    group: ScreenGroup.equity,
  ),
  AppScreen(
    id: 'EQ-07',
    path: '/profile/equity/treasury',
    group: ScreenGroup.equity,
  ),
];

/// Additive local UX routes; do not reclassify the canonical inventory.
const localUxScreens = <AppScreen>[
  AppScreen(id: 'UX-GUIDE', path: '/profile/guide', group: ScreenGroup.investor),
];

AppScreen screenById(String id) {
  return [
    ...investorScreens,
    ...equityScreens,
    ...localUxScreens,
  ].firstWhere((screen) => screen.id == id);
}
