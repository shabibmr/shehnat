import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/endpoints.dart';
import 'package:shehnat_investor/router/app_router.dart';
import 'package:shehnat_investor/router/screens.dart';
import 'package:shehnat_investor/session/session.dart';
import 'package:shehnat_investor/participation/pages.dart';
import 'package:shehnat_investor/api/api_client.dart';

void main() {
  test('holding URL preserves exact version identifier',(){
    final uri=Uri.parse(holdingLocation('listing',versionId:'revision-1'));
    expect(uri.path,'/portfolio/listing');
    expect(uri.queryParameters['versionId'],'revision-1');
  });
  test('support reference is sanitized',(){
    expect(safeSupportReference(ApiException(503,'failed',requestId:'safe-123')),' Support reference: safe-123.');
    expect(safeSupportReference(ApiException(503,'failed',requestId:'unsafe\nvalue')),'');
  });
  test('catalog is 15 investor screens plus 2 equity screens', () {
    expect(investorScreens, hasLength(15));
    expect(equityScreens, hasLength(2));
    final ids = [
      ...investorScreens,
      ...equityScreens,
    ].map((screen) => screen.id);
    expect(ids.toSet(), hasLength(17));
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
    expect(redirectFor(equity, '/profile/equity'), isNull);
    expect(redirectFor(signedIn, '/wallet'), isNull);
  });

  test('endpoint list marks the live production routes', () {
    final live = investorEndpoints.where(
      (endpoint) => endpoint.status == EndpointStatus.live,
    );
    expect(live, hasLength(32));
    expect(
      live.map((endpoint) => '${endpoint.method} ${endpoint.path}'),
      contains('POST /api/v1/listings/:id/contributions'),
    );
    expect(
      investorEndpoints.where(
        (endpoint) => endpoint.status == EndpointStatus.proposed,
      ),
      hasLength(5),
    );
  });
}
