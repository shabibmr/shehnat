import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/endpoints.dart';
import 'package:shehnat_investor/router/app_router.dart';
import 'package:shehnat_investor/router/screens.dart';
import 'package:shehnat_investor/session/session.dart';

void main() {
  test('catalog is 17 investor screens plus 3 equity screens', () {
    expect(investorScreens, hasLength(17));
    expect(equityScreens, hasLength(3));
    final ids = [
      ...investorScreens,
      ...equityScreens,
    ].map((screen) => screen.id);
    expect(ids.toSet(), hasLength(20));
    expect(
      equityScreens.every((screen) => screen.group == ScreenGroup.equity),
      isTrue,
    );
  });

  test('redirect keeps signed-out users on the auth screens', () {
    const signedOut = Session.signedOut();
    const restoring = Session.signedOut(restoring: true);
    const signedIn = Session.signedIn('token');
    const equity = Session.signedIn('token', equityPreview: true);

    expect(redirectFor(restoring, '/home'), '/welcome');
    expect(redirectFor(restoring, '/wallet'), '/welcome');
    expect(redirectFor(restoring, '/welcome'), isNull);
    expect(redirectFor(signedOut, '/home'), '/welcome');
    expect(redirectFor(signedOut, '/login'), isNull);
    expect(redirectFor(signedIn, '/login'), '/home');
    expect(redirectFor(signedIn, '/profile/equity'), '/profile');
    expect(redirectFor(equity, '/profile/equity'), '/profile');
    expect(redirectFor(equity, '/profile/equity', serverAccess: true), isNull);
    expect(accessRedirect(null, '/profile/equity/treasury'), '/profile');
    expect(accessRedirect(null, '/profile/bank-accounts'), '/profile');
    expect(redirectFor(signedOut, '/profile/bank-accounts'), '/welcome');
    expect(redirectFor(signedOut, '/profile/documents'), '/welcome');
    expect(redirectFor(restoring, '/profile/documents'), '/welcome');
    expect(redirectFor(signedIn, '/profile/documents'), isNull);
    expect(redirectFor(signedIn, '/wallet'), isNull);
    // The provider-entry target changes only where unauthenticated users land.
    expect(redirectFor(restoring, '/wallet', entryLocation: '/login'), '/login');
    expect(redirectFor(signedOut, '/home', entryLocation: '/login'), '/login');
    expect(redirectFor(signedOut, '/welcome', entryLocation: '/login'), isNull);
    expect(redirectFor(signedOut, '/login', entryLocation: '/login'), isNull);
    expect(redirectFor(signedIn, '/login', entryLocation: '/login'), '/home');
    expect(redirectFor(const Session.signedOut(registrationRequired: true),
      '/wallet', entryLocation: '/login'), '/register');
  });

  test('endpoint list marks the live production routes', () {
    final live = investorEndpoints.where(
      (endpoint) => endpoint.status == EndpointStatus.live,
    );
    expect(
      live.map((endpoint) => '${endpoint.method} ${endpoint.path}'),
      containsAll([
        'POST /api/v1/listings/:id/contributions',
        'GET /api/v1/listings/:id/progress',
        'GET /api/v1/listings/:id/quantities',
        'POST /api/v1/listings/quantities',
        'GET /api/v1/me/returns',
        'GET /api/v1/me/returns/summary',
        'GET /api/v1/me/withdrawals',
        'POST /api/v1/me/withdrawals/reviewed',
        'POST /api/v1/me/wallet/top-ups',
        'POST /api/v1/me/wallet/top-ups/{id}/proof',
      ]),
    );
    expect(
      investorEndpoints.where(
        (endpoint) => endpoint.status == EndpointStatus.proposed,
      ),
      hasLength(0),
    );
  });
}
