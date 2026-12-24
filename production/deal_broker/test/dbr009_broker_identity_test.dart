import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/access/data/broker_identity.dart';
import 'package:shehnat_deal_broker/features/access/domain/account_session.dart';
import 'package:shehnat_deal_broker/features/access/domain/auth_gateway.dart';
import 'support/fake_identity.dart';

void main() {
  late FakeGateway gateway;
  late MemoryMarkers markers;
  late AccountServer server;
  late BrokerIdentity identity;

  Future<void> boot({String? uid}) async {
    identity = BrokerIdentity(gateway, 'https://example.test', markers: markers, httpClient: server.client);
    addTearDown(identity.dispose);
    await identity.start();
    gateway.emit(uid);
    await pumpEventQueue();
  }

  setUp(() {
    gateway = FakeGateway();
    markers = MemoryMarkers();
    server = AccountServer();
  });

  test('cancelled Google sign-in stays signed out without any API call', () async {
    await boot();
    expect(identity.state, BrokerIdentityState.signedOut);
    gateway.signInError = const GoogleSignInCancelled();
    expect(await identity.signInWithGoogle(), SignInOutcome.cancelled);
    expect(identity.state, BrokerIdentityState.signedOut);
    expect(identity.failure, IdentityFailure.cancelled);
    expect(server.requests, isEmpty);
  });

  test('Google sign-in of an approved broker opens the workspace with a fresh token', () async {
    await boot();
    expect(await identity.signInWithGoogle(), SignInOutcome.signedIn);
    expect(identity.state, BrokerIdentityState.approved);
    expect(identity.api, isNotNull);
    // Young cached tokens are reused; no forced refresh on every request.
    expect(gateway.forcedReads, everyElement(isFalse));
  });

  test('stale provider token is refreshed before the request is sent', () async {
    gateway.issuedAt = DateTime.now().subtract(const Duration(minutes: 20));
    await boot(uid: 'uid-a');
    expect(identity.state, BrokerIdentityState.approved);
    expect(gateway.forcedReads, contains(isTrue));
  });

  test('account switch revokes the previous lease and client permanently', () async {
    await boot(uid: 'uid-a');
    final oldApi = identity.api!, oldGeneration = identity.generation;
    gateway.emit('uid-b');
    await pumpEventQueue();
    expect(oldApi.session.isCurrent, isFalse);
    expect(identity.generation, greaterThan(oldGeneration));
    expect(identical(identity.api, oldApi), isFalse);
    // Returning to the original account (A-B-A) never reactivates the old lease.
    gateway.emit('uid-a');
    await pumpEventQueue();
    expect(oldApi.session.isCurrent, isFalse);
  });

  test('sign-out revokes the session and clears the durable marker', () async {
    await boot(uid: 'uid-a');
    final api = identity.api!;
    await identity.signOut();
    expect(identity.state, BrokerIdentityState.signedOut);
    expect(api.session.isCurrent, isFalse);
    expect(markers.marker, isFalse);
    expect(gateway.uid, isNull);
  });

  test('failed provider sign-out keeps the marker and stays locked', () async {
    await boot(uid: 'uid-a');
    gateway.failSignOut = true;
    await expectLater(identity.signOut(), throwsStateError);
    expect(identity.state, BrokerIdentityState.locked);
    expect(markers.marker, isTrue);
    expect(identity.api, isNull);
  });

  test('pending logout marker is completed on restart before binding', () async {
    markers.marker = true;
    gateway.uid = 'uid-a';
    await boot();
    expect(markers.marker, isFalse);
    expect(identity.state, BrokerIdentityState.signedOut);
  });

  test('server token rejection locks access and reports a revoked session', () async {
    await boot(uid: 'uid-a');
    server.statusOverride = 401;
    server.codeOverride = 'invalid_token';
    await identity.refresh();
    expect(identity.state, BrokerIdentityState.locked);
    expect(identity.failure, IdentityFailure.sessionRevoked);
  });

  test('unverified Google email is reported, not registered', () async {
    server.registered = false;
    server.statusOverride = 403;
    server.codeOverride = 'verified_email_required';
    server.overridePath = '/api/v1/auth/registration-eligibility';
    await boot(uid: 'uid-a');
    expect(identity.state, BrokerIdentityState.locked);
    expect(identity.failure, IdentityFailure.verifiedEmailRequired);
  });

  test('key service outage is reported as temporarily unavailable', () async {
    server.statusOverride = 503;
    server.codeOverride = 'authentication_unavailable';
    await boot(uid: 'uid-a');
    expect(identity.state, BrokerIdentityState.locked);
    expect(identity.failure, IdentityFailure.authenticationUnavailable);
  });
}
