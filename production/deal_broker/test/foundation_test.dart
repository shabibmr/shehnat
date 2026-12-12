import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_deal_broker/app.dart';
import 'package:shehnat_deal_broker/core/config.dart';
import 'package:shehnat_deal_broker/core/data/api_client.dart';
import 'package:shehnat_deal_broker/core/domain/session_repository.dart';
import 'package:shehnat_deal_broker/features/access/domain/access_repository.dart';
import 'package:shehnat_deal_broker/features/access/data/broker_access_repository.dart';
import 'package:shehnat_deal_broker/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_deal_broker/features/access/presentation/bloc/access_event.dart';
import 'package:shehnat_deal_broker/features/access/presentation/bloc/access_state.dart';

class TestSession implements SessionRepository {
  @override
  bool isCurrent = true;
  @override
  Future<String> credential() async => 'synthetic';
}
class DeferredAccess implements AccessRepository {
  final result = Completer<BrokerAccess>();
  @override
  Future<BrokerAccess> currentAccess() => result.future;
}

class ApprovedAccess implements AccessRepository {
  const ApprovedAccess();
  @override
  Future<BrokerAccess> currentAccess() async => BrokerAccess.approved;
}

void main() {
  test('manager access requires a verified customer identity', () async {
    for (final response in [
      '{"accountType":"staff","id":"a","partyId":"p"}',
      '{"accountType":"customer","id":"a","partyId":null}',
      '{"accountType":"customer","id":"","partyId":"p"}',
    ]) {
      final api = BrokerApiClient('https://example.test', TestSession(),
        MockClient((request) async {
          expect(request.url.path, '/api/v1/me');
          return http.Response(response, 200);
        }));
      expect(await BrokerAccessRepository(api).currentAccess(),
        BrokerAccess.locked);
      api.invalidate();
    }
  });

  test('verified customer still requires an active manager profile', () async {
    for (final profile in [
      '{"role":"active","profile":null}',
      '{"role":"suspended","profile":{}}',
      '{"role":"active","profile":{}}',
    ]) {
      final paths = <String>[];
      final api = BrokerApiClient('https://example.test', TestSession(),
        MockClient((request) async {
          paths.add(request.url.path);
          return http.Response(switch(request.url.path){
            '/api/v1/me'=>'{"accountType":"customer","id":"a","partyId":"p","permissions":["listing.create"]}',
            '/api/v1/me/party'=>'{"id":"p","status":"active","kyc_status":"approved"}',
            _=>profile,
          }, 200);
        }));
      expect(await BrokerAccessRepository(api).currentAccess(),
        profile == '{"role":"active","profile":{}}'
          ? BrokerAccess.approved : BrokerAccess.locked);
      expect(paths, ['/api/v1/me', '/api/v1/me/party', '/api/v1/me/manager-profile']);
      api.invalidate();
    }
  });

  test('approved profile read rejects a revoked role before rendering', () async {
    var profileReads=0;
    final api=BrokerApiClient('https://example.test',TestSession(),MockClient((request) async {
      expect(request.method,'GET');
      return http.Response(switch(request.url.path){
        '/api/v1/me'=>'{"accountType":"customer","id":"a","partyId":"p","permissions":["listing.create"]}',
        '/api/v1/me/party'=>'{"id":"p","status":"active","kyc_status":"approved"}',
        '/api/v1/me/manager-profile'=>++profileReads==3
          ? '{"role":"revoked","profile":{"trading_name":"Synthetic"}}'
          : '{"role":"active","profile":{"trading_name":"Synthetic","exposure_limit":"100"}}',
        _=>throw StateError('Unexpected path'),
      },200);
    }));
    addTearDown(api.invalidate);
    await expectLater(BrokerAccessRepository(api).approvedProfile(),throwsStateError);
    expect(profileReads,3);
  });
  testWidgets('profile deep link is locked without approval', (tester) async {
    await tester.pumpWidget(const DealBrokerApp(initialLocation: '/profile'));
    await tester.pumpAndSettle();
    expect(find.text('Deal Broker access unavailable'), findsOneWidget);
    expect(find.text('Broker profile'), findsNothing);
  });
  for(final suffix in ['plan','saved-revision','edit-plan','review','funding','shipments/22222222-2222-2222-2222-222222222222','shipments/22222222-2222-2222-2222-222222222222/expenses','shipments/22222222-2222-2222-2222-222222222222/sales','completion']){
    testWidgets('listing $suffix deep link denies unapproved access',(tester)async{
      await tester.pumpWidget(DealBrokerApp(initialLocation:'/listings/11111111-1111-1111-1111-111111111111/$suffix'));
      await tester.pumpAndSettle();
      expect(find.text('Deal Broker access unavailable'),findsOneWidget);
      expect(find.text('Save complete plan'),findsNothing);
    });
  }
  testWidgets('financial history deep link denies unapproved access',(tester)async{
    await tester.pumpWidget(const DealBrokerApp(initialLocation:'/financial-history'));
    await tester.pumpAndSettle();
    expect(find.text('Deal Broker access unavailable'),findsOneWidget);
    expect(find.text('Listing financial history'),findsNothing);
  });
  testWidgets('protected initial link is denied without approval', (tester) async {
    await tester.pumpWidget(const DealBrokerApp(initialLocation: '/wallet'));
    await tester.pumpAndSettle();
    expect(find.text('Deal Broker access unavailable'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(NavigationRail), findsNothing);
  });
  testWidgets('repository replacement locks old workspace even after retry', (tester) async {
    await tester.pumpWidget(const DealBrokerApp(repository: ApprovedAccess()));
    await tester.pumpAndSettle();
    expect(find.text('Features pending integration'), findsOneWidget);
    await tester.pumpWidget(const DealBrokerApp());
    await tester.pumpAndSettle();
    expect(find.text('Deal Broker access unavailable'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Deal Broker access unavailable'), findsOneWidget);
    expect(find.text('Features pending integration'), findsNothing);
  });
  test('revoked lease cannot return a delayed credential', () async {
    final pending = Completer<String>();
    final lease = SessionLease(() => pending.future);
    final credential = lease.credential();
    lease.revoke();
    pending.complete('synthetic');
    await expectLater(credential, throwsStateError);
    expect(lease.isCurrent, isFalse);
    await expectLater(lease.credential(), throwsStateError);
  });
  testWidgets('approved workspace adapts to width and navigates', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const DealBrokerApp(repository: ApprovedAccess()));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    await tester.tap(find.text('Listings'));
    await tester.pumpAndSettle();
    expect(find.text('Listings'), findsWidgets);
    tester.view.physicalSize = const Size(1200, 800);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });
  test('rejects non HTTPS and origins with credentials', () {
    for (final value in ['http://example.test', 'https://user@example.test', 'https://example.test/path']) {
      expect(() => AppConfig.parseOrigin(value), throwsFormatException);
    }
  });
  test('rejects unsafe API paths before sending credentials', () async {
    final api = BrokerApiClient('https://example.test', TestSession(),
      MockClient((request) async => throw StateError('unexpected request')));
    for (final path in ['https://foreign.test/api/v1/me', '//foreign.test/api/v1/me',
        '/api/v1/../../private', '/api/v1/%2e%2e/private']) {
      await expectLater(api.get(path), throwsFormatException);
    }
    api.invalidate();
  });
  test('rejects stale session results', () async {
    final session = TestSession();
    final api = BrokerApiClient('https://example.test', session, MockClient((request) async {
      session.isCurrent = false;
      return http.Response('{}', 200);
    }));
    await expectLater(api.get('/api/v1/me'), throwsA(isA<ApiFailure>()));
    api.invalidate();
  });
  test('late approval cannot undo invalidation', () async {
    final repository = DeferredAccess();
    final bloc = AccessBloc(repository);
    bloc.add(const AccessRequested());
    await bloc.stream.firstWhere((state) => state is AccessLoading);
    bloc.add(const AccessInvalidated());
    await bloc.stream.firstWhere((state) => state is AccessLocked);
    repository.result.complete(BrokerAccess.approved);
    await bloc.close();
    expect(bloc.state, isA<AccessLocked>());
  });
  testWidgets('default application remains locked and supports RTL', (tester) async {
    await tester.pumpWidget(const DealBrokerApp());
    await tester.pumpAndSettle();
    expect(find.text('Deal Broker access unavailable'), findsOneWidget);
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();
    expect(Directionality.of(tester.element(find.text('الوصول إلى وسيط الصفقات غير متاح'))), TextDirection.rtl);
  });
}
