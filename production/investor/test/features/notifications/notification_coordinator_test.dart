import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/notifications/data/notification_message.dart';
import 'package:shehnat_investor/features/notifications/service/local_notification_service.dart';
import 'package:shehnat_investor/features/notifications/service/notification_coordinator.dart';
import 'package:shehnat_investor/features/notifications/service/push_service.dart';

String uuid(int n) =>
    '01900000-0000-7000-8000-${n.toString().padLeft(12, '0')}';

class FakeLocal implements LocalNotificationService {
  bool allowed = true;
  void Function(NotificationMessage)? tap;
  final shown = <NotificationMessage>[];
  final scheduled = <NotificationMessage>[];
  var cleared = 0;

  @override
  Future<NotificationMessage?> start(
    void Function(NotificationMessage) onTap,
  ) async {
    tap = onTap;
    return null;
  }

  @override
  Future<bool> permitted() async => allowed;
  @override
  Future<bool> requestPermission() async => allowed = true;
  @override
  Future<void> show(
    NotificationMessage message,
    String body, {
    int? badge,
  }) async => shown.add(message);
  @override
  Future<void> schedule(
    int id,
    NotificationMessage message,
    String body,
    DateTime at,
  ) async => scheduled.add(message);
  @override
  Future<void> cancelScheduled() async => scheduled.clear();
  @override
  Future<void> cancelAll() async => cleared++;
}

class FakePush implements PushService {
  final incoming = StreamController<NotificationMessage>.broadcast();
  var deleted = 0;

  @override
  String get platform => 'android';
  @override
  Future<bool> permitted() async => true;
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<String?> token() async => 'device-token-000000000000';
  @override
  Future<void> deleteToken() async => deleted++;
  @override
  Stream<String> get tokenRefresh => const Stream.empty();
  @override
  Stream<NotificationMessage> get foreground => incoming.stream;
  @override
  Stream<NotificationMessage> get opened => const Stream.empty();
  @override
  Future<NotificationMessage?> initialMessage() async => null;
}

void main() {
  late FakeLocal local;
  late FakePush push;
  late NotificationCoordinator coordinator;
  late List<String> calls;
  late List<Map<String, dynamic>> inbox;
  late InvestorApi api;

  Map<String, dynamic> item(int n, String notice) => {
    'id': uuid(n),
    'created_at': '2026-12-29T00:00:00Z',
    'delivered_at': '2026-12-29T00:00:00Z',
    'read_at': null,
    'notice': notice,
  };

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    local = FakeLocal();
    push = FakePush();
    calls = [];
    inbox = [item(1, 'kyc.approved')];
    api = InvestorApi(
      ApiClient(
        baseUrl: 'https://api.example',
        token: 'token',
        httpClient: MockClient((request) async {
          calls.add('${request.method} ${request.url.path}');
          final body = switch (request.url.path) {
            '/api/v1/me/notifications' => {
              'items': inbox,
              'nextCursor': null,
              'unreadCount': '${inbox.length}',
            },
            '/api/v1/me/kyc/profile' => {'idExpiryDate': '2027-06-30'},
            _ => <String, dynamic>{},
          };
          return http.Response(jsonEncode(body), 200);
        }),
      ),
    );
    coordinator = NotificationCoordinator(
      prefs: await SharedPreferences.getInstance(),
      push: push,
      local: local,
      now: () => DateTime(2026, 12, 29),
    );
  });

  test('sign-in registers the device and schedules ID reminders', () async {
    await coordinator.sessionStarted('a', api);
    expect(calls, contains('PUT /api/v1/me/push-devices'));
    expect(local.scheduled, hasLength(2));
    expect(local.shown, isEmpty, reason: 'what was already there is not news');
  });

  test('a new notice is shown once, by inbox or by push', () async {
    await coordinator.sessionStarted('a', api);
    inbox = [item(2, 'withdrawal.paid'), ...inbox];
    await coordinator.checkInbox();
    push.incoming.add(
      NotificationMessage(notice: 'withdrawal.paid', id: uuid(2)),
    );
    await pumpEventQueue();
    await coordinator.checkInbox();
    expect(local.shown.map((m) => m.id), [uuid(2)]);
  });

  test('a switched-off group stays quiet', () async {
    await coordinator.sessionStarted('a', api);
    await coordinator.setEnabled(NoticeGroup.money, false);
    push.incoming.add(const NotificationMessage(notice: 'withdrawal.paid'));
    await pumpEventQueue();
    expect(local.shown, isEmpty);
    expect(calls, contains('PUT /api/v1/me/notification-preferences'));
  });

  test('a tap waits for sign-in, then opens its screen', () async {
    final opened = <String>[];
    coordinator.attach(opened.add);
    await coordinator.start();
    local.tap!(const NotificationMessage(notice: 'kyc.returned'));
    expect(opened, isEmpty);
    await coordinator.sessionStarted('a', api);
    expect(opened, ['/kyc/status']);
  });

  test('sign-out removes the device and clears the tray', () async {
    await coordinator.sessionStarted('a', api);
    await coordinator.beforeSignOut();
    await coordinator.sessionEnded();
    expect(calls, contains('POST /api/v1/me/push-devices/remove'));
    expect(local.cleared, 1);
    expect(push.deleted, 1);
  });

  test('Demo Mode registers and shows nothing', () async {
    coordinator.pause();
    push.incoming.add(const NotificationMessage(notice: 'kyc.approved'));
    await coordinator.refresh();
    await coordinator.checkInbox();
    expect(calls, isEmpty);
    expect(local.shown, isEmpty);
  });
}
