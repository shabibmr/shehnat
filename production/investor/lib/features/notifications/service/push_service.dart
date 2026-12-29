// The token calls are deprecated in favour of installation-id registration,
// which the server's FCM `token` sends do not use yet.
// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../data/notification_message.dart';

abstract interface class PushService {
  /// 'android', 'ios' or 'web', as the server records it.
  String get platform;
  Future<bool> permitted();
  Future<bool> requestPermission();
  Future<String?> token();
  Future<void> deleteToken();
  Stream<String> get tokenRefresh;

  /// Pushes that arrive while the app is open.
  Stream<NotificationMessage> get foreground;

  /// Taps on a push while the app was in the background.
  Stream<NotificationMessage> get opened;

  /// The tapped push that started the app, if any.
  Future<NotificationMessage?> initialMessage();
}

/// Needs the default Firebase app to be initialised first.
class FirebasePushService implements PushService {
  static const _vapidKey = String.fromEnvironment('FIREBASE_VAPID_KEY');

  /// Null where this build cannot receive push.
  static FirebasePushService? forThisBuild() {
    final supported = kIsWeb
        ? _vapidKey.isNotEmpty
        : defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS;
    return supported ? FirebasePushService() : null;
  }

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  @override
  String get platform =>
      kIsWeb ? 'web' : defaultTargetPlatform.name.toLowerCase();

  static bool _granted(NotificationSettings settings) =>
      settings.authorizationStatus == AuthorizationStatus.authorized ||
      settings.authorizationStatus == AuthorizationStatus.provisional;

  @override
  Future<bool> permitted() async =>
      _granted(await _messaging.getNotificationSettings());

  @override
  Future<bool> requestPermission() async =>
      _granted(await _messaging.requestPermission());

  @override
  Future<String?> token() => _messaging.getToken(
    vapidKey: kIsWeb ? _vapidKey : null,
    // Relative, so it is found under the app's base path (/investor/).
    serviceWorkerScriptPath: kIsWeb ? 'firebase-messaging-sw.js' : null,
  );

  @override
  Future<void> deleteToken() => _messaging.deleteToken();

  @override
  Stream<String> get tokenRefresh => _messaging.onTokenRefresh;

  static Stream<NotificationMessage> _messages(Stream<RemoteMessage> source) =>
      source
          .map((message) => NotificationMessage.fromData(message.data))
          .where((message) => message != null)
          .cast<NotificationMessage>();

  @override
  Stream<NotificationMessage> get foreground =>
      _messages(FirebaseMessaging.onMessage);

  @override
  Stream<NotificationMessage> get opened =>
      _messages(FirebaseMessaging.onMessageOpenedApp);

  @override
  Future<NotificationMessage?> initialMessage() async {
    final message = await _messaging.getInitialMessage();
    return message == null ? null : NotificationMessage.fromData(message.data);
  }
}
