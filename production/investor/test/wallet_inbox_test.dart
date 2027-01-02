import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/notifications/presentation/notifications_page.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/notifications/data/inbox.dart';
import 'package:shehnat_investor/features/notifications/presentation/inbox_cubit.dart';
import 'package:shehnat_investor/features/top_up/data/top_up_history.dart';
import 'package:shehnat_investor/features/top_up/presentation/top_up_cubit.dart';
import 'package:shehnat_investor/features/withdrawal/data/withdrawal_data.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start, reveal;

const _first = '00000000-0000-4000-8000-000000000011';
const _second = '00000000-0000-4000-8000-000000000012';
const _reference = 'SN0123456789ABCDEF';

InvestorApi _api(MockClientHandler handler) {
  final client = ApiClient(
    baseUrl: 'https://wallet.test.invalid',
    token: 'synthetic',
    httpClient: MockClient(handler),
  );
  addTearDown(client.close);
  return InvestorApi(client);
}

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

Map<String, dynamic> _request(String id, String status, [String cents = '2500']) =>
    {
      'id': id,
      'amount_cents': cents,
      'currency_code': 'USD',
      'status': status,
      'created_at': '2026-12-10T00:00:00Z',
      'expires_at': null,
      'payment_reference': _reference,
    };

TopUpHistory _history([List<Map<String, dynamic>> items = const []]) =>
    TopUpHistory.fromJson({
      'items': items,
      'hasMore': false,
      'initiationEnabled': true,
      'currency': 'USD',
      'unavailableReason': 'manual_bank_awaiting_staff_verification',
    });

Map<String, dynamic> _receipt(String id) => {
  'id': id,
  'status': 'awaiting_proof',
  'amountCents': '2500',
  'paymentReference': _reference,
  'replayed': false,
};

Map<String, dynamic> _notice(String id, String notice, String delivered) => {
  'id': id,
  'created_at': delivered,
  'delivered_at': delivered,
  'read_at': null,
  'notice': notice,
};

void main() {
  group('deposit', () {
    test('a second deposit starts once the first is closed', () async {
      final keys = <String>[];
      final cubit = TopUpCubit(
        _api((request) async {
          keys.add(request.headers['Idempotency-Key']!);
          return _json(_receipt(keys.length == 1 ? _first : _second));
        }),
      );
      addTearDown(cubit.close);
      cubit.reconcile(_history());
      await cubit.requestReference('25.00');
      cubit.reconcile(_history([_request(_first, 'pending')]));
      expect(cubit.state.receipt?.id, _first);
      cubit.reconcile(_history([_request(_first, 'review')]));
      expect(cubit.state.receipt?.id, _first);
      cubit.reconcile(_history([_request(_first, 'credited')]));
      expect(cubit.state.receipt, isNull);
      expect(cubit.state.message, isNull);
      await cubit.requestReference('25.00');
      expect(cubit.state.receipt?.id, _second);
      expect(keys.toSet(), hasLength(2));
    });

    test('a lost request that is not listed keeps its key', () async {
      final keys = <String>[];
      final cubit = TopUpCubit(
        _api((request) async {
          keys.add(request.headers['Idempotency-Key']!);
          if (keys.length == 1) throw TimeoutException('lost');
          return _json(_receipt(_first));
        }),
      );
      addTearDown(cubit.close);
      cubit.reconcile(_history([_request(_second, 'credited')]));
      await cubit.requestReference('25.00');
      expect(cubit.state.submissionUnconfirmed, isTrue);
      // An older request for the same amount is not the lost one.
      cubit.reconcile(_history([_request(_second, 'credited')]));
      expect(cubit.state.submissionUnconfirmed, isFalse);
      await cubit.requestReference('25.00');
      expect(keys.toSet(), hasLength(1));
    });

    test('a lost request that was recorded and closed releases its key',
        () async {
      final keys = <String>[];
      final cubit = TopUpCubit(
        _api((request) async {
          keys.add(request.headers['Idempotency-Key']!);
          if (keys.length == 1) throw TimeoutException('lost');
          return _json(_receipt(_second));
        }),
      );
      addTearDown(cubit.close);
      cubit.reconcile(_history());
      await cubit.requestReference('25.00');
      cubit.reconcile(_history([_request(_first, 'expired')]));
      await cubit.requestReference('25.00');
      expect(keys.toSet(), hasLength(2));
    });

    test('a double tap sends one request', () async {
      var posts = 0;
      final answer = Completer<http.Response>();
      final cubit = TopUpCubit(
        _api((request) {
          posts++;
          return answer.future;
        }),
      );
      addTearDown(cubit.close);
      final one = cubit.requestReference('25.00');
      final two = cubit.requestReference('25.00');
      answer.complete(_json(_receipt(_first)));
      await Future.wait([one, two]);
      expect(posts, 1);
    });

    test('an interrupted proof upload can be retried after history', () async {
      var uploads = 0;
      final cubit = TopUpCubit(
        _api((request) async {
          if (++uploads == 1) throw TimeoutException('lost');
          return _json({
            'id': _first,
            'status': 'awaiting_review',
            'replayed': false,
          });
        }),
      );
      addTearDown(cubit.close);
      Future<void> upload() => cubit.uploadProof(
        requestId: _first,
        filename: 'advice.pdf',
        mimeType: 'application/pdf',
        bytes: [1],
      );
      await upload();
      expect(cubit.state.submissionUnconfirmed, isTrue);
      await upload();
      expect(uploads, 1);
      cubit.reconcile(_history([_request(_first, 'pending')]));
      await upload();
      expect(uploads, 2);
      cubit.reconcile(_history([_request(_first, 'credited')]));
      expect(cubit.state.message, isNull);
    });

    test('a restricted account gets its reason', () async {
      final cubit = TopUpCubit(
        _api((_) async => _json({'code': 'party_restricted'}, 422)),
      );
      addTearDown(cubit.close);
      await cubit.requestReference('25.00');
      expect(cubit.state.message, contains('cannot request a transfer'));
    });

    test('credited without a journal keeps its caveat', () {
      final bare = TopUpRequest.fromJson(_request(_first, 'credited'));
      final posted = TopUpRequest.fromJson({
        ..._request(_first, 'credited'),
        'credit_journal_id': _second,
      });
      expect(bare.statusExplanation, contains('Check your wallet balance'));
      expect(posted.statusExplanation, 'Added to your wallet.');
    });
  });

  test('held approval and paid without receipt remain distinct', () {
    String say(String status, String hold) => WithdrawalRecord.fromJson({
      'id': _first,
      'amount_cents': '2500',
      'status': status,
      'hold_status': hold,
      'created_at': '2026-12-10T00:00:00Z',
    }).statusExplanation;
    expect(say('approved', 'held'), 'Approved. Payment is pending.');
    expect(say('paid', 'consumed'), 'Paid.');
    expect(say('approved', 'consumed'), contains('unclear'));
  });

  testWidgets('history still loading does not say payments are off', (
    tester,
  ) async {
    final held = Completer<void>();
    final fixture = InvestorFixture()
      ..intercept = (request) async {
        if (request.url.path == '/api/v1/me/wallet/top-ups') await held.future;
        return null;
      };
    final router = await start(tester, fixture);
    router.go('/wallet/add');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Payments not available'), findsNothing);
    held.complete();
    await tester.pumpAndSettle();
    expect(find.text('Payments not available'), findsOneWidget);
  });

  testWidgets('wallet with nothing held shows no hold note', (
    tester,
  ) async {
    final router = await start(tester, InvestorFixture());
    router.go('/wallet');
    await tester.pumpAndSettle();
    await reveal(tester, find.text('History'));
    // Nothing is held, so there is nothing to say about holds.
    expect(
      find.text('Money on hold is not part of your available balance.'),
      findsNothing,
    );
    expect(find.text('View wallet statement'), findsNothing);
  });

  testWidgets('without a verified bank only the bank setup is offered', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final router = await start(tester, InvestorFixture());
    router.go('/wallet/withdraw');
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Manage bank accounts'));
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Review request'), findsNothing);
    expect(find.text('Select verified bank'), findsNothing);
  });

  group('inbox', () {
    test('only listed notices open a page', () {
      String? target(String notice) => InboxItem.fromJson(
        _notice(_first, notice, '2026-12-10T00:00:00Z'),
      ).target;
      expect(target('kyc.returned'), '/kyc/status');
      expect(target('withdrawal.paid'), '/wallet/withdraw');
      expect(target('wallet.topup_credited'), '/wallet/add');
      expect(target('contribution.refunded'), '/wallet');
      expect(target('listing.funded'), '/portfolio');
      expect(target('listing.staff_funded'), '/portfolio');
      expect(target('shipment.start'), '/portfolio');
      expect(target('listing.approved'), isNull);
      expect(target('account_notice'), isNull);
    });

    test('a switched account shows nothing from the previous one', () async {
      var current = true;
      final held = Completer<http.Response>();
      var reads = 0;
      final cubit = InboxCubit(
        _api((_) async {
          if (reads++ == 0) {
            return _json({
              'items': [
                _notice(_first, 'account_notice', '2026-12-10T00:00:00Z'),
              ],
              'nextCursor': null,
              'unreadCount': '1',
            });
          }
          return held.future;
        }),
        current: () => current,
      );
      addTearDown(cubit.close);
      await cubit.refresh();
      final late = cubit.refresh();
      expect(cubit.state.items, isEmpty);
      current = false;
      held.complete(
        _json({
          'items': [_notice(_first, 'account_notice', '2026-12-10T00:00:00Z')],
          'nextCursor': null,
          'unreadCount': '1',
        }),
      );
      await late;
      expect(cubit.state.items, isEmpty);
      expect(cubit.state.unreadCount, isNull);
    });

    test('empty, expired session and invalid items', () async {
      var answer = _json({
        'items': <Object>[],
        'nextCursor': null,
        'unreadCount': '0',
      });
      final cubit = InboxCubit(_api((_) async => answer), current: () => true);
      addTearDown(cubit.close);
      await cubit.refresh();
      expect(cubit.state.items, isEmpty);
      expect(cubit.state.error, isNull);
      answer = _json({'code': 'unauthorized'}, 401);
      await cubit.refresh();
      expect(cubit.state.error, isNotNull);
      answer = _json({
        'items': [_notice(_first, 'unknown', '2026-12-10T00:00:00Z')],
        'nextCursor': null,
        'unreadCount': '1',
      });
      await cubit.refresh();
      expect(cubit.state.items, isEmpty);
      expect(cubit.state.error, isNotNull);
    });

    test('mark read names the exact notice and waits for the server', () async {
      final answer = Completer<http.Response>();
      String? marked;
      var deleted = false;
      final cubit = InboxCubit(
        _api((request) async {
          if (request.method == 'POST') {
            marked = request.url.path;
            return answer.future;
          }
          return _json({
            'items': deleted
                ? <Object>[]
                : [_notice(_first, 'account_notice', '2026-12-10T00:00:00Z')],
            'nextCursor': null,
            'unreadCount': deleted ? '0' : '1',
          });
        }),
        current: () => true,
      );
      addTearDown(cubit.close);
      await cubit.refresh();
      final pending = cubit.markRead(_first);
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.items.single.readAt, isNull);
      expect(marked, '/api/v1/me/notifications/$_first/read');
      // The notice was deleted elsewhere: a 404 reloads the list.
      deleted = true;
      answer.complete(_json({'code': 'not_found'}, 404));
      await pending;
      expect(cubit.state.items, isEmpty);
      expect(cubit.state.unreadCount, '0');
      expect(cubit.state.error, isNull);
    });
  });

  testWidgets('the inbox groups by day and opens the mapped page', (
    tester,
  ) async {
    final fixture = InvestorFixture()
      ..intercept = (request) async =>
          request.url.path == '/api/v1/me/notifications'
          ? _json({
              'items': [
                _notice(_second, 'listing.funded', '2026-12-10T10:00:00Z'),
                _notice(_first, 'listing.approved', '2026-12-08T10:00:00Z'),
              ],
              'nextCursor': null,
              'unreadCount': '2',
            })
          : null;
    final router = await start(tester, fixture);
    router.go('/profile/notifications');
    await tester.pumpAndSettle();
    await reveal(tester, find.text('10-12-2026'));
    await reveal(tester, find.text('Open'));
    expect(find.text('Open'), findsOneWidget);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/portfolio');
  });

  testWidgets('mark all as read button marks loaded unread notices', (
    tester,
  ) async {
    final readIds = <String>{};
    final posted = <String>[];
    final fixture = InvestorFixture()
      ..intercept = (request) async {
        if (request.url.path == '/api/v1/me/notifications') {
          Map<String, dynamic> item(String id, String notice, String at) => {
            'id': id,
            'created_at': at,
            'delivered_at': at,
            'read_at': readIds.contains(id) ? '2026-12-10T12:00:00Z' : null,
            'notice': notice,
          };
          final items = [
            item(_second, 'listing.funded', '2026-12-10T10:00:00Z'),
            item(_first, 'listing.approved', '2026-12-08T10:00:00Z'),
          ];
          final unread = items.where((i) => i['read_at'] == null).length;
          return _json({
            'items': [
              for (final i in items)
                if (request.url.queryParameters['unread'] != 'true' ||
                    i['read_at'] == null)
                  i,
            ],
            'nextCursor': null,
            'unreadCount': '$unread',
          });
        }
        final match = RegExp(
          r'^/api/v1/me/notifications/([^/]+)/read$',
        ).firstMatch(request.url.path);
        if (request.method == 'POST' && match != null) {
          final id = match.group(1)!;
          posted.add(id);
          readIds.add(id);
          return _json({'id': id, 'readAt': '2026-12-10T12:00:00Z'});
        }
        return null;
      };
    final router = await start(tester, fixture);
    router.go('/profile/notifications');
    await tester.pumpAndSettle();
    final button = find.text('Mark all as read');
    await reveal(tester, button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(posted, [_second, _first]);
    expect(find.text('Mark all as read'), findsNothing);
    expect(find.text('Unread: 0'), findsOneWidget);
    // Read notices leave the list.
    expect(find.byType(RecordedNoticeCard), findsNothing);
  });

  testWidgets('an activity row opens its own record page', (tester) async {
    final fixture = InvestorFixture()
      ..accountEvents = [
        {
          'id': _first,
          'kind': 'withdrawal_request',
          'occurred_at': '2026-12-10T10:00:00Z',
          'amount_cents': '123',
        },
      ];
    FlutterSecureStorage.setMockInitialValues({});
    final router = await start(tester, fixture);
    router.go('/profile/activity');
    await tester.pumpAndSettle();
    final row = find.byKey(const ValueKey('activity-withdrawalRequest-$_first'));
    await reveal(tester, row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      '/wallet/withdraw',
    );
  });
}
