import 'dart:async';

import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';

import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_investor/features/portfolio/domain/listing_group.dart';
import 'package:shehnat_investor/features/participation/domain/investment_projection.dart';
import 'package:shehnat_investor/screens/auth_pages.dart';
import 'package:shehnat_investor/screens/investor_pages.dart';
import 'package:shehnat_investor/screens/shell.dart';
import 'package:shehnat_investor/session/session.dart';

final class InvestorRouter {
  InvestorRouter(
    AuthBloc auth, {
    AccessState Function()? access,
    String entryLocation = '/welcome',
  }) {
    _subscription = auth.stream.listen((_) => _refresh.value++);
    router = createInvestorRouter(
      refresh: _refresh,
      session: () => sessionFromAuth(auth.state),
      access: access,
      entryLocation: entryLocation,
    );
  }

  final _refresh = ValueNotifier<int>(0);
  late final StreamSubscription<AuthState> _subscription;
  late final GoRouter router;

  void refreshAccess() => _refresh.value++;

  void dispose() {
    unawaited(_subscription.cancel());
    router.dispose();
    _refresh.dispose();
  }
}

GoRouter createInvestorRouter({
  required Listenable refresh,
  required Session Function() session,
  AccessState Function()? access,
  String entryLocation = '/welcome',
}) => GoRouter(
  initialLocation: entryLocation,
  refreshListenable: refresh,
  redirect: (context, state) =>
      redirectFor(
        session(),
        state.matchedLocation,
        serverAccess: access != null,
        entryLocation: entryLocation,
      ) ??
      accessRedirect(access?.call(), state.matchedLocation),
  routes: [
    GoRoute(path: '/welcome', builder: (context, state) => const WelcomePage()),
    GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterPage(),
    ),
    GoRoute(
      path: '/kyc',
      builder: (context, state) => const KycPage(),
      routes: [
        GoRoute(
          path: 'status',
          builder: (context, state) => const KycStatusPage(),
        ),
      ],
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return AppShell(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/home',
              builder: (context, state) => const HomePage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/shipments',
              builder: (context, state) => const OpportunitiesPage(),
              routes: [
                GoRoute(
                  path: ':id',
                  redirect: (context, state) {
                    final id = state.pathParameters['id']!;
                    return state.uri.path == '/shipments/$id'
                        ? '/opportunities/$id'
                        : null;
                  },
                  routes: [
                    GoRoute(
                      path: 'invest',
                      builder: (context, state) {
                        final id = state.pathParameters['id']!;
                        return DetailReadLease(
                          listingId: id,
                          child: InvestPage(
                            listingId: id,
                            calculatorDraft: state.extra is InvestmentCalculatorDraft
                                ? state.extra as InvestmentCalculatorDraft : null,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
            GoRoute(
              path: '/opportunities/:id',
              builder: (context, state) {
                final id = state.pathParameters['id']!;
                return DetailReadLease(
                  listingId: id,
                  child: OpportunityDetailPage(listingId: id),
                );
              },
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/portfolio',
              builder: (context, state) => PortfolioPage(
                initialGroup: ListingGroup.fromQuery(
                  state.uri.queryParameters['group'],
                ),
                showPostedStatement:
                    state.uri.queryParameters['statement'] == 'posted',
              ),
              routes: [
                GoRoute(
                  path: ':id',
                  builder: (context, state) {
                    final id = state.pathParameters['id']!;
                    return DetailReadLease(
                      listingId: id,
                      child: InvestmentDetailPage(
                        listingId: id,
                        versionId: state.uri.queryParameters['versionId'],
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/wallet',
              builder: (context, state) => const WalletPage(),
              routes: [
                GoRoute(
                  path: 'add',
                  builder: (context, state) => const AddFundsPage(),
                ),
                GoRoute(
                  path: 'withdraw',
                  builder: (context, state) => const WithdrawPage(),
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/profile',
              builder: (context, state) => const ProfilePage(),
              routes: [
                GoRoute(
                  path: 'details',
                  builder: (context, state) => const PersonalDetailsPage(),
                ),
                GoRoute(
                  path: 'bank-accounts',
                  builder: (context, state) => const BankAccountsPage(),
                ),
                GoRoute(
                  path: 'documents',
                  builder: (context, state) => const DocumentInventoryPage(),
                ),
                GoRoute(
                  path: 'activity',
                  builder: (context, state) => const ActivityPage(),
                ),
                GoRoute(
                  path: 'settings',
                  builder: (context, state) => const SettingsPage(),
                ),
                GoRoute(
                  path: 'notifications',
                  builder: (context, state) => const NotificationsPage(),
                ),
                GoRoute(
                  path: 'account-statement',
                  builder: (context, state) => const AccountStatementPage(),
                ),
                GoRoute(
                  path: 'my-trades',
                  builder: (context, state) => MyTradesPage(
                    initialGroup: ListingGroup.fromQuery(
                      state.uri.queryParameters['group'],
                    ),
                  ),
                ),
                GoRoute(
                  path: 'gains-and-losses',
                  builder: (context, state) => const GainsAndLossesPage(),
                ),
                GoRoute(
                  path: 'profit-and-loss',
                  builder: (context, state) =>
                      const ProfitAndLossStatementPage(),
                ),
                GoRoute(
                  path: 'equity',
                  builder: (context, state) => const EquityPage(),
                  routes: [
                    GoRoute(
                      path: 'capital',
                      builder: (context, state) => const EquityCapitalPage(),
                    ),
                    GoRoute(
                      path: 'treasury',
                      builder: (context, state) => const TreasuryProfitPage(),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);

String? redirectFor(
  Session session,
  String location, {
  bool serverAccess = false,
  String entryLocation = '/welcome',
}) {
  final auth =
      location == '/welcome' || location == '/login' || location == '/register';
  if (session.registrationRequired) {
    return location == '/register' ? null : '/register';
  }
  if (session.restoring) return auth ? null : entryLocation;
  if (!session.signedIn && !auth) return entryLocation;
  if (session.signedIn && auth) return '/home';
  if (location.startsWith('/profile/equity') && !serverAccess) {
    return '/profile';
  }
  return null;
}

String? accessRedirect(AccessState? access, String location) {
  // Keep review and recovery reachable for pending investors; do not allow
  // financial command screens to bypass verification via a deep link.
  if (location.startsWith('/profile/equity') &&
      access?.canAccessEquity != true) {
    return '/profile';
  }
  if (location == '/profile/bank-accounts' &&
      access?.canOpenWalletCommands != true) {
    return '/profile';
  }
  if (access == null) return null;
  if (location == '/wallet/add' || location == '/wallet/withdraw') {
    if (!access.canOpenWalletCommands) return '/kyc/status';
  }
  return null;
}
