enum ScreenGroup { investor, equity }

class AppScreen {
  const AppScreen({
    required this.id,
    required this.path,
    required this.title,
    required this.purpose,
    required this.group,
  });

  final String id;
  final String path;
  final String title;
  final String purpose;
  final ScreenGroup group;
}

/// Fifteen investor routes. Splash is the restore state on Welcome.
const investorScreens = <AppScreen>[
  AppScreen(
    id: 'AUTH-02',
    path: '/welcome',
    title: 'Welcome',
    purpose: 'Offer login and account creation.',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'AUTH-03',
    path: '/login',
    title: 'Login',
    purpose:
        'Sign in. Password login is not on the server. OIDC is still open.',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'REG-01',
    path: '/register',
    title: 'Register',
    purpose: 'Create an individual investor. The server accepts this only after a verified OIDC email.',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'REG-04',
    path: '/kyc',
    title: 'KYC documents',
    purpose:
        'Upload identity and address evidence, then submit the application.',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'REG-12',
    path: '/kyc/status',
    title: 'KYC status',
    purpose: 'Show pending, returned or rejected review, and the reason.',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'DASH-01',
    path: '/home',
    title: 'Home',
    purpose: 'Investor home. Live listings come from the discovery API.',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'SHP-01',
    path: '/shipments',
    title: 'Shipments',
    purpose: 'Browse live shipment opportunities.',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'SHP-03',
    path: '/shipments/:id',
    title: 'Shipment detail',
    purpose: 'Listing figures, funding progress and the risk note. Investor detail is not a server route yet.',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'SHP-11',
    path: '/shipments/:id/invest',
    title: 'Invest',
    purpose: 'Enter a contribution in cents. The funding gate is closed until the server enables it.',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'INV-01',
    path: '/portfolio',
    title: 'Portfolio',
    purpose: 'Active, completed and ended holdings.',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'INV-03',
    path: '/portfolio/:id',
    title: 'Investment detail',
    purpose: 'Shipment progress and the settlement statement for one holding.',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'WAL-01',
    path: '/wallet',
    title: 'Wallet',
    purpose:
        'Balance, holds and the wallet statement. Amounts are integer cents.',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'WAL-02',
    path: '/wallet/add',
    title: 'Add funds',
    purpose: 'View payment request history. Funding is unavailable until an approved payment mechanism is connected.',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'WAL-05',
    path: '/wallet/withdraw',
    title: 'Withdraw',
    purpose: 'Request a withdrawal against a verified bank account. Server approval and internal hold rules apply.',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'PROF-01',
    path: '/profile',
    title: 'Profile',
    purpose: 'Personal details, KYC, notifications and sign out.',
    group: ScreenGroup.investor,
  ),
];

/// Two extra routes, shown only when equity access is on.
const equityScreens = <AppScreen>[
  AppScreen(
    id: 'EQ-01',
    path: '/profile/equity',
    title: 'Equity',
    purpose: 'Equity capital and treasury position. Administration turns this on. The app cannot grant it.',
    group: ScreenGroup.equity,
  ),
  AppScreen(
    id: 'EQ-07',
    path: '/profile/equity/treasury',
    title: 'Treasury profit',
    purpose: 'Treasury profit statement. 75% is allocated to equity investors and 25% stays with treasury. The split among investors is not approved yet.',
    group: ScreenGroup.equity,
  ),
];

AppScreen screenById(String id) {
  return [
    ...investorScreens,
    ...equityScreens,
  ].firstWhere((screen) => screen.id == id);
}
