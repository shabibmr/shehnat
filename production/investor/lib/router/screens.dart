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

/// Investor routes. Session restore is rendered on Welcome.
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
    purpose: 'Sign in with Google to access your Investor account.',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'REG-01',
    path: '/register',
    title: 'Register',
    purpose: 'Create an individual Investor account using your verified Google email.',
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
    purpose: 'Review shipment figures, funding progress and current investment terms.',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'SHP-11',
    path: '/shipments/:id/invest',
    title: 'Invest',
    purpose: 'Enter a USD contribution and review the approved terms before confirming.',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'INV-01',
    path: '/portfolio',
    title: 'Portfolio',
    purpose:
        'Active, completed and cancelled holdings, plus posted settlements.',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'INV-03',
    path: '/portfolio/:id',
    title: 'Investment detail',
    purpose: 'View shipment progress and posted return information for this holding.',
    group: ScreenGroup.investor,
  ),
  AppScreen(
    id: 'WAL-01',
    path: '/wallet',
    title: 'Wallet',
    purpose: 'View your available balance, holds and transaction history.',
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
    id: 'WAL-04',
    path: '/profile/bank-accounts',
    title: 'Bank accounts',
    purpose: 'Add and manage the bank accounts you can be paid to.',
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
  AppScreen(
    id: 'PROF-02',
    path: '/profile/notifications',
    title: 'Notifications',
    purpose: 'View your notifications and mark them as read.',
    group: ScreenGroup.investor,
  ),
];

/// Two extra routes, shown only when equity access is on.
const equityScreens = <AppScreen>[
  AppScreen(
    id: 'EQ-01',
    path: '/profile/equity',
    title: 'Equity',
    purpose: 'View the equity information available to your account.',
    group: ScreenGroup.equity,
  ),
  AppScreen(
    id: 'EQ-04',
    path: '/profile/equity/capital',
    title: 'Equity capital',
    purpose: 'View the capital balance and history recorded for your account.',
    group: ScreenGroup.equity,
  ),
  AppScreen(
    id: 'EQ-07',
    path: '/profile/equity/treasury',
    title: 'Treasury profit',
    purpose: 'View the Treasury distributions posted to your account.',
    group: ScreenGroup.equity,
  ),
];

AppScreen screenById(String id) {
  return [
    ...investorScreens,
    ...equityScreens,
  ].firstWhere((screen) => screen.id == id);
}
