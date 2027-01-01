import 'participation_fixtures.dart' show shown;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/notifications/presentation/notifications_page.dart';


import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/notifications/data/inbox.dart';
import 'package:shehnat_investor/features/notifications/presentation/inbox_cubit.dart';

const id = '00000000-0000-0000-0000-000000000001';
Map<String, dynamic> row({String? readAt, String notice = 'account_notice'}) =>
    {
      'id': id,
      'created_at': '2026-12-10T00:00:00Z',
      'delivered_at': '2026-12-10T00:01:00Z',
      'read_at': readAt,
      'notice': notice,
    };
void main() {
  testWidgets('a notice about a shipment is titled with its name', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RecordedNoticeCard(
            item: InboxItem.fromJson({
              ...row(notice: 'listing.approved'),
              'subject': 'Basmati rice to Kenya',
            }),
          ),
        ),
      ),
    );
    expect(find.text('Basmati rice to Kenya'), findsOneWidget);
    expect(find.text('Listing approved'), findsOneWidget);
  });

  testWidgets('notice card renders only recorded delivery and read state', (
    tester,
  ) async {
    var taps = 0;
    Future<void> show(String? readAt) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RecordedNoticeCard(
            item: InboxItem.fromJson(row(readAt: readAt)),
            onMarkRead: () => taps++,
          ),
        ),
      ),
    );
    await show(null);
    expect(find.text('Account notice'), findsOneWidget);
    expect(find.text(shown(tester, '2026-12-10T00:01:00Z')), findsOneWidget);
    expect(find.byIcon(Icons.circle), findsOneWidget);
    await tester.tap(find.text('Mark as read'));
    expect(taps, 1);
    await show('2026-12-10T01:00:00Z');
    expect(find.byIcon(Icons.circle), findsNothing);
    expect(find.text('Mark as read'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('invalid notification timestamps rejected', () {
    for (final field in ['created_at', 'delivered_at', 'read_at']) {
      expect(
        () => InboxItem.fromJson({...row(), field: 'not a timestamp'}),
        throwsFormatException,
      );
      expect(
        () => InboxItem.fromJson({...row(), field: '2026-12-10T00:00:00'}),
        throwsFormatException,
      );
    }
  });
  test('duplicate and non-descending page identities rejected', () {
    const newer = '00000000-0000-0000-0000-000000000003';
    for (final items in [
      [row(), row()],
      [
        row(),
        {...row(), 'id': newer},
      ],
    ]) {
      expect(
        () => InboxPage.fromJson({
          'items': items,
          'nextCursor': null,
          'unreadCount': '2',
        }),
        throwsFormatException,
      );
    }
  });
  test('unread count unavailable before retrieval and after uncertain acknowledgement', () async {
    final client = ApiClient(
      baseUrl: 'https://test.invalid',
      token: 'token',
      httpClient: MockClient((request) async {
        if (request.method == 'POST') {
          return http.Response('{"error":"unavailable"}', 503);
        }
        return http.Response(
          jsonEncode({
            'items': [row()],
            'nextCursor': null,
            'unreadCount': '1',
          }),
          200,
        );
      }),
    );
    final cubit = InboxCubit(InvestorApi(client), current: () => true);
    addTearDown(client.close);
    addTearDown(cubit.close);
    expect(cubit.state.unreadCount, isNull);
    await cubit.refresh();
    expect(cubit.state.unreadCount, '1');
    await cubit.markRead(id);
    expect(cubit.state.unreadCount, isNull);
    expect(cubit.state.items.single.readAt, isNull);
    expect(cubit.state.error, isNotNull);
  });
  test('invalid cursor rejected', () {
    expect(
      () => InboxPage.fromJson({
        'items': [row()],
        'nextCursor': 'bad',
        'unreadCount': '1',
      }),
      throwsFormatException,
    );
  });
  test(
    'authenticated inbox and idempotent read acknowledgement refresh',
    () async {
      var marked = false;
      final client = ApiClient(
        baseUrl: 'https://test.invalid',
        token: 'token',
        httpClient: MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer token');
          if (request.method == 'POST') {
            expect(request.url.path, '/api/v1/me/notifications/$id/read');
            marked = true;
            return http.Response(
              jsonEncode({'id': id, 'readAt': '2026-12-10T01:00:00Z'}),
              200,
            );
          }
          expect(request.url.path, '/api/v1/me/notifications');
          expect(request.url.queryParameters['unread'], 'false');
          return http.Response(
            jsonEncode({
              'items': [row(readAt: marked ? '2026-12-10T01:00:00Z' : null)],
              'nextCursor': null,
              'unreadCount': marked ? '0' : '1',
            }),
            200,
          );
        }),
      );
      final cubit = InboxCubit(InvestorApi(client), current: () => true);
      addTearDown(client.close);
      addTearDown(cubit.close);
      await cubit.refresh();
      expect(cubit.state.unreadCount, '1');
      await cubit.markRead(id);
      expect(cubit.state.unreadCount, '0');
      expect(cubit.state.items.single.readAt, isNotNull);
    },
  );

  test(
    'read acknowledgement retains previously loaded pages and server count',
    () async {
      const newer = '00000000-0000-0000-0000-000000000003';
      const older = '00000000-0000-0000-0000-000000000002';
      var marked = false;
      Map<String, dynamic> notice(String key, {String? readAt}) => {
        ...row(readAt: readAt),
        'id': key,
      };
      final client = ApiClient(
        baseUrl: 'https://test.invalid',
        token: 'token',
        httpClient: MockClient((request) async {
          if (request.method == 'POST') {
            marked = true;
            return http.Response(
              jsonEncode({'id': newer, 'readAt': '2026-12-10T01:00:00Z'}),
              200,
            );
          }
          final before = request.url.queryParameters['before'];
          return http.Response(
            jsonEncode({
              'items': before == null
                  ? [
                      notice(
                        newer,
                        readAt: marked ? '2026-12-10T01:00:00Z' : null,
                      ),
                    ]
                  : [notice(older)],
              'nextCursor': before == null ? newer : null,
              'unreadCount': marked ? '1' : '2',
            }),
            200,
          );
        }),
      );
      final cubit = InboxCubit(InvestorApi(client), current: () => true);
      addTearDown(client.close);
      addTearDown(cubit.close);
      await cubit.refresh();
      await cubit.more();
      expect(cubit.state.items.map((item) => item.id), [newer, older]);
      await cubit.markRead(newer);
      expect(cubit.state.items.map((item) => item.id), [newer, older]);
      expect(cubit.state.items.first.readAt, isNotNull);
      expect(cubit.state.unreadCount, '1');
      expect(cubit.state.cursor, isNull);
    },
  );

  test(
    'refresh rebuilds loaded pages and reflects remote older read markers',
    () async {
      const newer = '00000000-0000-0000-0000-000000000003';
      const older = '00000000-0000-0000-0000-000000000002';
      var remoteRead = false;
      final calls = <String?>[];
      Map<String, dynamic> notice(String key, {String? readAt}) => {
        ...row(readAt: readAt),
        'id': key,
      };
      final client = ApiClient(
        baseUrl: 'https://test.invalid',
        token: 'token',
        httpClient: MockClient((request) async {
          final before = request.url.queryParameters['before'];
          calls.add(before);
          return http.Response(
            jsonEncode({
              'items': before == null
                  ? [notice(newer)]
                  : [
                      notice(
                        older,
                        readAt: remoteRead ? '2026-12-10T02:00:00Z' : null,
                      ),
                    ],
              'nextCursor': before == null ? newer : null,
              'unreadCount': remoteRead ? '1' : '2',
            }),
            200,
          );
        }),
      );
      final cubit = InboxCubit(InvestorApi(client), current: () => true);
      addTearDown(client.close);
      addTearDown(cubit.close);
      await cubit.refresh();
      await cubit.more();
      expect(cubit.state.items.last.readAt, isNull);
      remoteRead = true;
      calls.clear();
      await cubit.refresh();
      expect(calls, [null, newer]);
      expect(cubit.state.items.map((item) => item.id), [newer, older]);
      expect(cubit.state.items.last.readAt, isNotNull);
      expect(cubit.state.unreadCount, '1');
      expect(cubit.state.cursor, isNull);
      calls.clear();
      await cubit.refresh(unread: true);
      expect(calls, [null]);
      expect(cubit.state.unreadOnly, isTrue);
    },
  );
  test(
    'refresh discards partially fetched pages on subsequent page failure',
    () async {
      const newer = '00000000-0000-0000-0000-000000000003';
      var fail = false;
      final client = ApiClient(
        baseUrl: 'https://test.invalid',
        token: 'token',
        httpClient: MockClient((request) async {
          final before = request.url.queryParameters['before'];
          if (fail && before != null) {
            return http.Response('{"error":"forbidden"}', 403);
          }
          return http.Response(
            jsonEncode({
              'items': before == null
                  ? [
                      {...row(), 'id': newer},
                    ]
                  : [row()],
              'nextCursor': before == null ? newer : null,
              'unreadCount': '2',
            }),
            200,
          );
        }),
      );
      final cubit = InboxCubit(InvestorApi(client), current: () => true);
      addTearDown(client.close);
      addTearDown(cubit.close);
      await cubit.refresh();
      await cubit.more();
      expect(cubit.state.items.length, 2);
      fail = true;
      await cubit.refresh();
      expect(cubit.state.items, isEmpty);
      expect(cubit.state.cursor, isNull);
      expect(cubit.state.unreadCount, isNull);
      expect(cubit.state.error, isNotNull);
    },
  );
  test('known notice label is used and an unknown code is rejected', () {
    expect(
      InboxItem.fromJson(row(notice: 'kyc.approved')).label,
      'Identity check approved',
    );
    expect(
      InboxItem.fromJson(row(notice: 'withdrawal.paid')).label,
      'Withdrawal recorded as paid',
    );
    expect(
      () => InboxItem.fromJson(row(notice: 'synthetic')),
      throwsFormatException,
    );
    expect(
      () => InboxItem.fromJson({...row()}..remove('notice')),
      throwsFormatException,
    );
  });
  test(
    'mark read adopts an older page that the server has already read',
    () async {
      const newer = '00000000-0000-0000-0000-000000000003';
      const older = '00000000-0000-0000-0000-000000000002';
      var marked = false;
      Map<String, dynamic> notice(String key, {String? readAt}) => {
        ...row(readAt: readAt),
        'id': key,
      };
      final client = ApiClient(
        baseUrl: 'https://test.invalid',
        token: 'token',
        httpClient: MockClient((request) async {
          if (request.method == 'POST') {
            marked = true;
            return http.Response(
              jsonEncode({'id': newer, 'readAt': '2026-12-10T01:00:00Z'}),
              200,
            );
          }
          final before = request.url.queryParameters['before'];
          return http.Response(
            jsonEncode({
              'items': before == null
                  ? [
                      notice(
                        newer,
                        readAt: marked ? '2026-12-10T01:00:00Z' : null,
                      ),
                    ]
                  : [
                      notice(
                        older,
                        readAt: marked ? '2026-12-10T02:00:00Z' : null,
                      ),
                    ],
              'nextCursor': before == null ? newer : null,
              'unreadCount': marked ? '0' : '2',
            }),
            200,
          );
        }),
      );
      final cubit = InboxCubit(InvestorApi(client), current: () => true);
      addTearDown(client.close);
      addTearDown(cubit.close);
      await cubit.refresh();
      await cubit.more();
      expect(cubit.state.items.last.readAt, isNull);
      await cubit.markRead(newer);
      expect(cubit.state.items.map((item) => item.id), [newer, older]);
      expect(cubit.state.items.first.readAt, '2026-12-10T01:00:00Z');
      expect(cubit.state.items.last.readAt, '2026-12-10T02:00:00Z');
      expect(cubit.state.unreadCount, '0');
      expect(cubit.state.cursor, isNull);
    },
  );
  test(
    'markAllRead marks only loaded unread notices and reloads state',
    () async {
      const newest = '00000000-0000-0000-0000-000000000003';
      const middle = '00000000-0000-0000-0000-000000000002';
      const oldest = '00000000-0000-0000-0000-000000000001';
      final readIds = <String>{middle};
      final posted = <String>[];
      Map<String, dynamic> notice(String key) => {
        ...row(readAt: readIds.contains(key) ? '2026-12-10T01:00:00Z' : null),
        'id': key,
      };
      final client = ApiClient(
        baseUrl: 'https://test.invalid',
        token: 'token',
        httpClient: MockClient((request) async {
          if (request.method == 'POST') {
            final match = RegExp(
              r'/api/v1/me/notifications/([^/]+)/read',
            ).firstMatch(request.url.path);
            final target = match!.group(1)!;
            posted.add(target);
            readIds.add(target);
            return http.Response(
              jsonEncode({'id': target, 'readAt': '2026-12-10T01:00:00Z'}),
              200,
            );
          }
          final unread = [newest, middle, oldest]
              .where((key) => !readIds.contains(key))
              .length;
          return http.Response(
            jsonEncode({
              'items': [notice(newest), notice(middle), notice(oldest)],
              'nextCursor': null,
              'unreadCount': '$unread',
            }),
            200,
          );
        }),
      );
      final cubit = InboxCubit(InvestorApi(client), current: () => true);
      addTearDown(client.close);
      addTearDown(cubit.close);
      await cubit.refresh();
      expect(cubit.state.unreadCount, '2');
      await cubit.markAllRead();
      expect(posted, [newest, oldest]);
      expect(cubit.state.unreadCount, '0');
      expect(cubit.state.items.every((item) => item.readAt != null), isTrue);
      expect(cubit.state.error, isNull);
    },
  );
  test(
    'markAllRead ignores 404 for removed notice and reports non-404 failure',
    () async {
      const newer = '00000000-0000-0000-0000-000000000003';
      const older = '00000000-0000-0000-0000-000000000002';
      var failOlder = false;
      final readIds = <String>{};
      final removed = <String>{};
      Map<String, dynamic> notice(String key) => {
        ...row(readAt: readIds.contains(key) ? '2026-12-10T01:00:00Z' : null),
        'id': key,
      };
      final client = ApiClient(
        baseUrl: 'https://test.invalid',
        token: 'token',
        httpClient: MockClient((request) async {
          if (request.method == 'POST') {
            if (request.url.path.endsWith('/$newer/read')) {
              removed.add(newer);
              return http.Response('{"error":"not_found"}', 404);
            }
            if (failOlder) {
              return http.Response('{"error":"unavailable"}', 503);
            }
            readIds.add(older);
            return http.Response(
              jsonEncode({'id': older, 'readAt': '2026-12-10T01:00:00Z'}),
              200,
            );
          }
          final items = [newer, older]
              .where((key) => !removed.contains(key))
              .map(notice)
              .toList();
          final unread = items.where((item) => item['read_at'] == null).length;
          return http.Response(
            jsonEncode({
              'items': items,
              'nextCursor': null,
              'unreadCount': '$unread',
            }),
            200,
          );
        }),
      );
      final cubit = InboxCubit(InvestorApi(client), current: () => true);
      addTearDown(client.close);
      addTearDown(cubit.close);
      await cubit.refresh();
      await cubit.markAllRead();
      expect(cubit.state.items.map((item) => item.id), [older]);
      expect(cubit.state.items.single.readAt, isNotNull);
      expect(cubit.state.unreadCount, '0');
      expect(cubit.state.error, isNull);

      removed.clear();
      readIds.clear();
      await cubit.refresh();
      failOlder = true;
      await cubit.markAllRead();
      expect(cubit.state.unreadCount, isNull);
      expect(cubit.state.error, isNotNull);
    },
  );
}
