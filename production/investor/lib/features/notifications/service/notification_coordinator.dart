import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../api/api_client.dart';
import '../../../l10n/investor_strings.dart';
import '../../../participation/data.dart';
import '../../../models/records.dart';
import '../data/inbox.dart';
import '../data/notification_message.dart';
import 'local_notification_service.dart';
import 'push_service.dart';

/// Ties push, local notifications and reminders to the signed-in investor.
/// Demo Mode never reaches this class: it gets no session here.
class NotificationCoordinator extends ChangeNotifier {
  NotificationCoordinator({
    required this.prefs,
    this.push,
    this.local,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final SharedPreferences prefs;
  final PushService? push;
  final LocalNotificationService? local;
  final DateTime Function() _now;

  static const _askedKey = 'investor.push.asked';
  static const _shownKey = 'investor.push.shown';
  static String _groupKey(NoticeGroup group) =>
      'investor.push.group.${group.name}';
  static String _seenKey(String account) => 'investor.push.seen.$account';

  final _subscriptions = <StreamSubscription<Object?>>[];
  Future<void>? _started;
  void Function(String path)? _navigate;
  String? _pending;
  String? _account;
  InvestorApi? _api;
  String? _token;
  bool _paused = false;
  bool _promptNeeded = false;
  String? _unreadCount;

  bool get supported => push != null || local != null;
  bool get promptNeeded => _promptNeeded && !_paused;
  String? get unreadCount => _unreadCount;
  bool enabled(NoticeGroup group) => prefs.getBool(_groupKey(group)) ?? true;

  /// Where taps go. Set again whenever the app's router is rebuilt.
  void attach(void Function(String path) navigate) {
    _navigate = navigate;
    _openPending();
  }

  Future<void> start() => _started ??= _guard(() async {
    final localLaunch = await local?.start(_open);
    final service = push;
    NotificationMessage? pushLaunch;
    if (service != null) {
      _subscriptions
        ..add(service.foreground.listen((message) => _show(message)))
        ..add(service.opened.listen(_open))
        ..add(
          service.tokenRefresh.listen((token) => unawaited(_register(token))),
        );
      pushLaunch = await service.initialMessage();
    }
    final launch = pushLaunch ?? localLaunch;
    if (launch != null) _open(launch);
  });

  void _open(NotificationMessage message) {
    _pending = message.destination;
    _openPending();
  }

  // A tap made while signed out waits here until the investor signs in.
  void _openPending() {
    final path = _pending, navigate = _navigate;
    if (path == null || navigate == null || _account == null || _paused) return;
    _pending = null;
    navigate(path);
  }

  Future<void> sessionStarted(String account, InvestorApi api) async {
    _account = account;
    _api = api;
    _paused = false;
    await start();
    if (!_isCurrent(api)) return;
    _openPending();
    await _guard(_loadPreferences);
    await refresh();
    await checkInbox(show: false);
  }

  bool _isCurrent(InvestorApi api) => identical(_api, api) && !_paused;

  /// Demo Mode is on: nothing real is shown or registered until it ends.
  void pause() {
    _paused = true;
    notifyListeners();
  }

  /// Run before the credential is dropped, while the server still accepts it.
  Future<void> beforeSignOut() async {
    final api = _api, token = _token;
    if (api == null || token == null) return;
    await _guard(() => api.removePushDevice(token));
  }

  Future<void> sessionEnded() async {
    if (_account == null) return;
    _account = null;
    _api = null;
    _pending = null;
    _token = null;
    _promptNeeded = false;
    _unreadCount = null;
    notifyListeners();
    await _guard(() async => local?.cancelAll());
    // Also stops delivery if the server could not be told.
    await _guard(() async => push?.deleteToken());
  }

  /// On sign-in and on return to the app: the permission may have changed.
  Future<void> refresh() async {
    final api = _api;
    if (api == null || _paused || !supported) return;
    await _guard(() async {
      if (await _permitted()) {
        _promptNeeded = false;
        // On iOS the token can be late; reminders must not wait for it.
        await _guard(() async => _register(await push?.token()));
        await _scheduleReminders(api);
      } else {
        _promptNeeded = !(prefs.getBool(_askedKey) ?? false);
      }
    });
    notifyListeners();
  }

  Future<bool> _permitted() async =>
      await (push?.permitted() ?? local!.permitted());

  Future<void> allow() async {
    await dismissPrompt();
    await _guard(() async {
      // Android 13+ is asked by the local plugin, iOS and web by either.
      await local?.requestPermission();
      await push?.requestPermission();
    });
    await refresh();
  }

  Future<void> dismissPrompt() async {
    _promptNeeded = false;
    notifyListeners();
    await prefs.setBool(_askedKey, true);
  }

  Future<void> _register(String? token) async {
    final api = _api, service = push;
    if (token == null || api == null || service == null || _paused) return;
    await _guard(() async {
      await api.registerPushDevice(token, service.platform);
      if (_isCurrent(api)) _token = token;
    });
  }

  Future<void> _loadPreferences() async {
    final json = await _api!.notificationPreferences();
    for (final group in NoticeGroup.values) {
      final value = json[group.name];
      if (value is bool) await prefs.setBool(_groupKey(group), value);
    }
    notifyListeners();
  }

  Future<void> setEnabled(NoticeGroup group, bool value) async {
    await prefs.setBool(_groupKey(group), value);
    notifyListeners();
    final api = _api;
    if (api == null) return;
    await _guard(
      () => api.setNotificationPreferences({
        for (final item in NoticeGroup.values) item.name: enabled(item),
      }),
    );
    await refresh();
  }

  /// Raises a local notification for inbox items that appeared while the app is
  /// open. With [show] false they are only marked as already seen.
  Future<void> checkInbox({bool show = true}) async {
    final api = _api, account = _account;
    if (api == null || account == null || _paused) return;
    await _guard(() async {
      final page = InboxPage.fromJson(await api.notifications(unread: true));
      if (!_isCurrent(api)) return;
      _unreadCount = page.unreadCount;
      notifyListeners();
      final seen = prefs.getString(_seenKey(account));
      final fresh = [
        for (final item in page.items)
          if (seen != null && item.id.toLowerCase().compareTo(seen) > 0) item,
      ];
      // Ids are time-ordered; an empty baseline sorts before every id.
      final newest = page.items.isEmpty
          ? (seen ?? '')
          : page.items.first.id.toLowerCase();
      await prefs.setString(_seenKey(account), newest);
      if (!show) return;
      for (final item in fresh.reversed.take(5)) {
        await _show(
          NotificationMessage(
            notice: item.notice,
            recordId: item.recordId,
            id: item.id,
          ),
        );
      }
    });
  }

  Future<void> _show(NotificationMessage message) async {
    final service = local, id = message.id?.toLowerCase();
    if (service == null || _account == null || _paused) return;
    if (!enabled(message.group)) return;
    final shown = prefs.getStringList(_shownKey) ?? const [];
    if (id != null && shown.contains(id)) return;
    if (id != null) {
      await prefs.setStringList(_shownKey, [
        ...shown.skip(shown.length > 199 ? shown.length - 199 : 0),
        id,
      ]);
    }
    await _guard(
      () => service.show(
        message,
        noticeLabels[message.notice] ?? noticeLabels['account_notice']!,
        badge: int.tryParse(_unreadCount ?? ''),
      ),
    );
  }

  /// Reminders are rebuilt from what the server says now.
  Future<void> _scheduleReminders(InvestorApi api) async {
    final service = local;
    if (service == null) return;
    await service.cancelScheduled();
    const copy = InvestorStrings();
    var id = 1;
    Future<void> remind(
      NotificationMessage message,
      String body,
      DateTime day,
      int daysBefore,
    ) async {
      // 10:00 on the device's clock.
      final at = DateTime(day.year, day.month, day.day - daysBefore, 10);
      if (!at.isAfter(_now()) || !_isCurrent(api)) return;
      await service.schedule(id++, message, body, at);
    }

    if (enabled(NoticeGroup.identity)) {
      await _guard(() async {
        final profile = await api.kycProfile();
        final expiry = DateTime.tryParse('${profile['idExpiryDate']}');
        if (expiry == null) return;
        const message = NotificationMessage(
          notice: NotificationMessage.idExpiry,
        );
        await remind(message, copy.reminderIdExpiresInMonth, expiry, 30);
        await remind(message, copy.reminderIdExpiresInWeek, expiry, 7);
      });
    }
    if (enabled(NoticeGroup.investments)) {
      await _guard(() async {
        final held = {
          for (final holding in PortfolioData.fromJson(
            await api.portfolio(),
          ).items)
            holding.id,
        };
        if (held.isEmpty) return;
        for (final listing in ListingSummary.listFromJson(
          await api.listings(),
        )) {
          final eta = listing.tradeStart;
          if (eta == null || !held.contains(listing.id)) continue;
          await remind(
            NotificationMessage(
              notice: NotificationMessage.funding,
              recordId: listing.id,
            ),
            copy.reminderFundingDateNear,
            eta,
            2,
          );
        }
      });
    }
  }

  // Notifications are never a reason to fail sign-in or a screen.
  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (error) {
      debugPrint('notifications: ${error.runtimeType}');
    }
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    super.dispose();
  }
}
