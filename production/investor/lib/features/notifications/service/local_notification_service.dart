import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../data/notification_message.dart';

/// Notifications this device raises itself, in the system notification centre.
abstract interface class LocalNotificationService {
  /// Returns the tapped notification that started the app, if any.
  Future<NotificationMessage?> start(
    void Function(NotificationMessage message) onTap,
  );
  Future<bool> permitted();
  Future<bool> requestPermission();
  Future<void> show(NotificationMessage message, String body, {int? badge});
  Future<void> schedule(
    int id,
    NotificationMessage message,
    String body,
    DateTime at,
  );
  Future<void> cancelScheduled();
  Future<void> cancelAll();
}

/// Android and iOS. Web notifications come from its service worker.
class DeviceLocalNotificationService implements LocalNotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();

  static const _title = 'SHEHNAT';

  // Channel ids match the server's android.notification.channel_id.
  static const _channels = {
    NoticeGroup.identity: 'Identity',
    NoticeGroup.investments: 'Investments',
    NoticeGroup.shipments: 'Shipments',
    NoticeGroup.money: 'Money',
  };

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  @override
  Future<NotificationMessage?> start(
    void Function(NotificationMessage message) onTap,
  ) async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        // Permission is asked later, with a reason.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        final message = NotificationMessage.fromPayload(response.payload);
        if (message != null) onTap(message);
      },
    );
    for (final MapEntry(key: group, value: name) in _channels.entries) {
      await _android?.createNotificationChannel(
        AndroidNotificationChannel(
          group.name,
          name,
          importance: Importance.high,
        ),
      );
    }
    final launch = await _plugin.getNotificationAppLaunchDetails();
    return launch?.didNotificationLaunchApp ?? false
        ? NotificationMessage.fromPayload(launch!.notificationResponse?.payload)
        : null;
  }

  @override
  Future<bool> permitted() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await _android?.areNotificationsEnabled() ?? false;
    }
    return (await _ios?.checkPermissions())?.isEnabled ?? false;
  }

  @override
  Future<bool> requestPermission() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await _android?.requestNotificationsPermission() ?? false;
    }
    return await _ios?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        ) ??
        false;
  }

  NotificationDetails _details(NotificationMessage message, {int? badge}) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          message.group.name,
          _channels[message.group]!,
          importance: Importance.high,
          priority: Priority.high,
          // Same tag as the server push, so one notice is one entry.
          tag: message.id,
        ),
        iOS: DarwinNotificationDetails(badgeNumber: badge),
      );

  /// Stable across launches, unlike String.hashCode.
  static int _idFor(NotificationMessage message) {
    var hash = 0x811c9dc5;
    for (final unit in (message.id ?? message.toPayload()).codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }

  @override
  Future<void> show(
    NotificationMessage message,
    String body, {
    int? badge,
  }) => _plugin.show(
    // The server push uses id 0 with the notification id as its tag.
    id: defaultTargetPlatform == TargetPlatform.android && message.id != null
        ? 0
        : _idFor(message),
    title: _title,
    body: body,
    notificationDetails: _details(message, badge: badge),
    payload: message.toPayload(),
  );

  @override
  Future<void> schedule(
    int id,
    NotificationMessage message,
    String body,
    DateTime at,
  ) => _plugin.zonedSchedule(
    id: id,
    title: _title,
    body: body,
    scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC),
    notificationDetails: _details(message),
    // Inexact: a reminder needs no exact-alarm permission.
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    payload: message.toPayload(),
  );

  @override
  Future<void> cancelScheduled() => _plugin.cancelAllPendingNotifications();

  @override
  Future<void> cancelAll() => _plugin.cancelAll();
}
